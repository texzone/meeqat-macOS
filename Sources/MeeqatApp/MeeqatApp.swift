import AppKit
import MeeqatCore
import SwiftUI

@main
struct MeeqatMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var store = MeeqatStore()

    init() {
        MeeqatFonts.registerBundledFonts()
    }

    var body: some Scene {
        WindowGroup("Meeqat", id: "main") {
            MainContentView()
                .environmentObject(store)
                .environment(\.layoutDirection, store.isRTL ? .rightToLeft : .leftToRight)
                .preferredColorScheme(.dark)
                .frame(minWidth: 820, minHeight: 620)
                .onAppear {
                    wireControllers()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1120, height: 760)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Meeqat") {
                    store.selectedTab = .settings
                }
            }
            CommandMenu("Prayer") {
                Button("Today") { store.selectedTab = .today }.keyboardShortcut("1")
                Button("Alarms") { store.selectedTab = .alarms }.keyboardShortcut("2")
                Button("Qibla Astrolabe") { store.selectedTab = .qibla }.keyboardShortcut("3")
                Button("13-Month Timetable") { store.selectedTab = .timetable }.keyboardShortcut("4")
                Button("Settings") { store.selectedTab = .settings }.keyboardShortcut(",")
                Divider()
                Button("Test Alarm (5s)") { store.scheduleTestAlarm5s() }
                Button("Test Athan (5s)") { store.scheduleTestAthan5s() }
                if store.isAthanPlaying {
                    Button("Stop Playing Audio") { store.stopPlayingAthan() }
                }
            }
        }

        MenuBarExtra {
            MenuBarPopoverView(
                onOpenMainWindow: {
                    NSApp.activate(ignoringOtherApps: true)
                    if let win = NSApp.windows.first(where: { $0.identifier?.rawValue.contains("main") == true || $0.title == "Meeqat" }) {
                        win.makeKeyAndOrderFront(nil)
                    } else {
                        NSApp.windows.first?.makeKeyAndOrderFront(nil)
                    }
                },
                onQuit: {
                    NSApp.terminate(nil)
                }
            )
            .environmentObject(store)
            .environment(\.layoutDirection, store.isRTL ? .rightToLeft : .leftToRight)
            .preferredColorScheme(.dark)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "moon.stars.fill")
                if store.settings.showMenuBarCountdown {
                    Text(store.menuBarCountdownLabel)
                        .monospacedDigit()
                }
            }
        }
        .menuBarExtraStyle(.window)
    }

    private func wireControllers() {
        appDelegate.store = store
        store.onShowAlarmWindow = { [weak appDelegate] payload in
            appDelegate?.showAlarmOverlay(payload: payload)
        }
        store.onCloseAlarmWindow = { [weak appDelegate] in
            appDelegate?.closeAlarmOverlay()
        }
        store.onUpdateFloatingWidget = { [weak appDelegate] style in
            appDelegate?.updateFloatingWidget(style: style)
        }
        if let widgetStyle = store.settings.floatingWidgetStyle {
            appDelegate.updateFloatingWidget(style: widgetStyle)
        }
    }
}

struct MainContentView: View {
    @EnvironmentObject var store: MeeqatStore

    var body: some View {
        ZStack(alignment: .bottom) {
            HStack(spacing: 0) {
                // Celestial Navigation Sidebar Rail
                VStack(spacing: 8) {
                    VStack(spacing: 2) {
                        Text("ميقات")
                            .font(MeeqatFonts.arabicCalligraphy(22))
                            .foregroundStyle(MeeqatColors.champagneGold)
                        Text(store.t("app_name"))
                            .font(MeeqatFonts.headlineSerif(18))
                            .foregroundStyle(MeeqatColors.ivoryText)
                    }
                    .padding(.top, 26)
                    .padding(.bottom, 12)

                    navButton(tab: .today, title: store.t("tab_today"), icon: "sun.horizon.fill")
                    navButton(tab: .alarms, title: store.t("tab_alarms"), icon: "alarm.fill", badge: store.settings.suggestTravelerMode)
                    navButton(tab: .qibla, title: store.t("tab_qibla"), icon: "safari.fill")
                    navButton(tab: .timetable, title: store.t("timetable_title"), icon: "calendar")

                    Spacer()

                    if store.isAthanPlaying {
                        Button {
                            store.stopPlayingAthan()
                        } label: {
                            Label(store.t("stop_audio"), systemImage: "stop.circle.fill")
                                .font(MeeqatFonts.labelSmall())
                                .foregroundStyle(MeeqatColors.coralAlert)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    }

                    navButton(tab: .settings, title: store.t("settings"), icon: "gearshape.fill")
                        .padding(.bottom, 14)
                }
                .padding(.horizontal, 10)
                .frame(width: 170)
                .background(MeeqatColors.obsidianCard)

                Divider().overlay(MeeqatColors.subtleBorder)

                // Active Tab Content
                Group {
                    switch store.selectedTab {
                    case .today: TodayView()
                    case .alarms: AlarmsView()
                    case .qibla: QiblaView()
                    case .timetable: CalendarView()
                    case .settings: SettingsView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Toast Notification Pill
            if let toast = store.statusToast {
                Text(toast)
                    .font(MeeqatFonts.labelLarge(13))
                    .foregroundStyle(MeeqatColors.obsidianDeep)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(MeeqatColors.champagneGold))
                    .shadow(color: .black.opacity(0.45), radius: 12, y: 4)
                    .padding(.bottom, 22)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.statusToast)
        .background(MeeqatColors.obsidianDeep)
        .sheet(isPresented: $store.showingLocationSheet) {
            LocationPickerSheet(homePicker: false, isSetup: store.settings.needsLocationSetup) {
                store.dismissLocationSetup()
            }
            .environmentObject(store)
        }
        .sheet(isPresented: $store.showingHomePicker) {
            LocationPickerSheet(homePicker: true, isSetup: false) {
                store.showingHomePicker = false
            }
            .environmentObject(store)
        }
    }

    private func navButton(tab: AppTab, title: String, icon: String, badge: Bool = false) -> some View {
        let active = store.selectedTab == tab
        return Button {
            store.selectedTab = tab
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 20)
                Text(title)
                    .font(MeeqatFonts.labelLarge(13.5))
                    .lineLimit(1)
                Spacer()
                if badge {
                    Circle()
                        .fill(MeeqatColors.champagneGold)
                        .frame(width: 7, height: 7)
                }
            }
            .foregroundStyle(active ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(active ? MeeqatColors.champagneGold : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var store: MeeqatStore?
    private var alarmPanel: NSPanel?
    private var widgetPanel: NSPanel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep running in the menu bar so scheduled prayer alarms and Athan notifications keep firing!
        return false
    }

    func showAlarmOverlay(payload: ActiveAlarmPayload) {
        closeAlarmOverlay()
        guard let store else { return }

        let screen = NSScreen.main ?? NSScreen.screens.first
        let rect = screen?.frame ?? NSRect(x: 0, y: 0, width: 800, height: 600)

        let panel = NSPanel(
            contentRect: rect,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isOpaque = true
        panel.backgroundColor = .black
        panel.hasShadow = true

        let view = AlarmRingingView(
            payload: payload,
            onDismiss: { [weak store] in store?.dismissActiveAlarm() },
            onSnooze: { [weak store] kind in store?.snoozeActiveAlarm(kind: kind) }
        )
        .environmentObject(store)
        .preferredColorScheme(.dark)

        panel.contentView = NSHostingView(rootView: view)
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        alarmPanel = panel
    }

    func closeAlarmOverlay() {
        alarmPanel?.close()
        alarmPanel = nil
    }

    func updateFloatingWidget(style: DesktopWidgetStyle?) {
        widgetPanel?.close()
        widgetPanel = nil
        guard let style, let store else { return }

        let size: NSSize = {
            switch style {
            case .smallNextPrayer: return NSSize(width: 210, height: 190)
            case .mediumDailySchedule: return NSSize(width: 390, height: 190)
            case .stripCountdowns: return NSSize(width: 520, height: 102)
            }
        }()

        let screen = NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let origin = NSPoint(x: visible.maxX - size.width - 28, y: visible.maxY - size.height - 28)

        let panel = NSPanel(
            contentRect: NSRect(origin: origin, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.isMovableByWindowBackground = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true

        let view = DesktopWidgetCardView(style: style) {
            NSApp.activate(ignoringOtherApps: true)
            NSApp.windows.first(where: { $0.title == "Meeqat" })?.makeKeyAndOrderFront(nil)
        }
        .environmentObject(store)
        .preferredColorScheme(.dark)

        panel.contentView = NSHostingView(rootView: view)
        panel.orderFront(nil)
        widgetPanel = panel
    }
}
