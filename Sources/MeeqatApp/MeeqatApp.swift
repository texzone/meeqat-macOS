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
                .frame(minWidth: 860, minHeight: 620)
                .background(MacWindowConfigurator())
                .onAppear {
                    wireControllers()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1180, height: 760)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Meeqat") {
                    store.selectedTab = .settings
                }
            }
            CommandMenu("View") {
                Section("Layout Style") {
                    Toggle("Living Canvas", isOn: layoutBinding(.livingCanvas))
                        .keyboardShortcut("1", modifiers: [.command, .option])
                    Toggle("Editorial Split", isOn: layoutBinding(.editorialSplit))
                        .keyboardShortcut("2", modifiers: [.command, .option])
                    Toggle("Minimal Sanctuary", isOn: layoutBinding(.minimalSanctuary))
                        .keyboardShortcut("3", modifiers: [.command, .option])
                }

                Divider()

                Button(store.zenModeEnabled ? "Exit Zen Mode" : "Zen Mode") {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                        if store.settings.desktopLayoutStyle != .minimalSanctuary {
                            store.updateSettings { $0.desktopLayoutStyle = .minimalSanctuary }
                            store.selectedTab = .today
                            store.zenModeEnabled = true
                        } else {
                            store.selectedTab = .today
                            store.zenModeEnabled.toggle()
                        }
                    }
                }
                .keyboardShortcut("\\", modifiers: [.command])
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

    private func layoutBinding(_ style: DesktopLayoutStyle) -> Binding<Bool> {
        Binding(
            get: { store.settings.desktopLayoutStyle == style },
            set: { isOn in
                if isOn { selectLayout(style) }
            }
        )
    }

    private func selectLayout(_ style: DesktopLayoutStyle) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            store.updateSettings { $0.desktopLayoutStyle = style }
            if style != .minimalSanctuary {
                store.zenModeEnabled = false
            }
        }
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

// MARK: - Main Adaptive App Shell (Supports Living Canvas, Editorial Split, Minimal Sanctuary)

struct MainContentView: View {
    @EnvironmentObject var store: MeeqatStore
    @Namespace private var navAnim
    @State private var showHijriSheet = false

    var body: some View {
        let layout = store.settings.desktopLayoutStyle

        ZStack(alignment: .bottom) {
            Group {
                switch layout {
                case .livingCanvas:
                    livingCanvasShell
                case .editorialSplit:
                    editorialSplitShell
                case .minimalSanctuary:
                    minimalSanctuaryShell
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Toast Notification Pill
            if let toast = store.statusToast {
                Text(toast)
                    .font(MeeqatFonts.labelLarge(13))
                    .foregroundStyle(MeeqatColors.obsidianDeep)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(MeeqatColors.champagneGold))
                    .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
                    .padding(.bottom, 22)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.statusToast)
        .background(MeeqatColors.obsidianDeep)
        .ignoresSafeArea(.container, edges: .top)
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
        .sheet(isPresented: $showHijriSheet) {
            let today = CalendarDate.today(in: store.settings.location.timeZone, now: store.now)
            HijriSheetView(referenceDate: today) {
                showHijriSheet = false
            }
            .environmentObject(store)
        }
    }

    // MARK: - Direction A: Living Canvas Shell

    private var livingCanvasShell: some View {
        let sched = store.currentSchedule
        let visualPeriod = store.settings.dynamicSkyTheme ? sched.scenePeriod : .isha
        let isToday = store.selectedTab == .today
        let today = CalendarDate.today(in: store.settings.location.timeZone, now: store.now)
        let hijri = HijriCalendarEngine.formatHijri(gregorianDate: today, config: store.settings.hijri, locale: store.locale)
        let greg = HijriCalendarEngine.formatShortGregorian(date: today, locale: store.locale)

        return ZStack(alignment: .top) {
            // Full-bleed 4K widescreen scene backdrop across the entire window
            GeometryReader { geo in
                if let img = SceneImageCache.image(theme: store.settings.todayTheme, prayer: visualPeriod) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                } else {
                    MeeqatColors.obsidianDeep
                }
            }
            .ignoresSafeArea()

            // Atmospheric legibility scrim (silky GPU material blur on non-Today screens)
            if isToday {
                LinearGradient(
                    stops: [
                        .init(color: Color(hex: 0x060914, opacity: 0.54), location: 0.0),
                        .init(color: Color(hex: 0x060914, opacity: 0.14), location: 0.28),
                        .init(color: Color(hex: 0x060914, opacity: 0.18), location: 0.56),
                        .init(color: Color(hex: 0x060914, opacity: 0.80), location: 1.0),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            } else {
                ZStack {
                    Rectangle().fill(.ultraThinMaterial)
                    Color(hex: 0x070A14, opacity: 0.74)
                }
                .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                // Floating Frosted Top Bar (safely clears traffic lights on leading edge)
                HStack(spacing: 12) {
                    Button {
                        store.showingLocationSheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "location.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(MeeqatColors.champagneGold)
                            Text(store.locationLabel(store.settings.location))
                                .font(MeeqatFonts.labelMedium(12.5))
                                .foregroundStyle(MeeqatColors.ivoryText)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .meeqatGlass(opacity: 0.42, radius: 99)
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 8)

                    // Floating Frosted Pill Navigation
                    HStack(spacing: 2) {
                        canvasNavPill(.today, title: store.t("tab_today"))
                        canvasNavPill(.alarms, title: store.t("tab_alarms"), badge: store.settings.suggestTravelerMode)
                        canvasNavPill(.qibla, title: store.t("tab_qibla"))
                        canvasNavPill(.timetable, title: store.t("timetable_title"))
                        canvasNavPill(.settings, title: store.t("settings"))
                    }
                    .padding(4)
                    .meeqatGlass(opacity: 0.54, radius: 99)

                    Spacer(minLength: 8)

                    HStack(spacing: 8) {
                        if store.isAthanPlaying {
                            Button {
                                store.stopPlayingAthan()
                            } label: {
                                Label(store.t("stop_audio"), systemImage: "stop.circle.fill")
                                    .font(MeeqatFonts.labelSmall(11.5))
                                    .foregroundStyle(MeeqatColors.coralAlert)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .meeqatGlass(opacity: 0.55, radius: 99)
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            showHijriSheet = true
                        } label: {
                            HStack(spacing: 6) {
                                Text(hijri)
                                Text("·").foregroundStyle(MeeqatColors.faintIvory)
                                Text(greg)
                            }
                            .font(MeeqatFonts.labelSmall(11.5))
                            .foregroundStyle(MeeqatColors.ivoryText.opacity(0.9))
                            .lineLimit(1)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .meeqatGlass(opacity: 0.42, radius: 99)
                        }
                        .buttonStyle(.plain)

                        DesktopLayoutMenuButton(compact: true)
                    }
                }
                .padding(.leading, 82)
                .padding(.trailing, 18)
                .padding(.top, 12)
                .padding(.bottom, 8)

                activeTabContent
                    .environment(\.meeqatGlassBackdrop, true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func canvasNavPill(_ tab: AppTab, title: String, badge: Bool = false) -> some View {
        let active = store.selectedTab == tab
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                store.selectedTab = tab
            }
        } label: {
            HStack(spacing: 5) {
                Text(title)
                    .font(MeeqatFonts.labelMedium(12.5))
                    .fontWeight(active ? .semibold : .medium)
                    .lineLimit(1)
                if badge {
                    Circle()
                        .fill(active ? MeeqatColors.obsidianDeep : MeeqatColors.champagneGold)
                        .frame(width: 6, height: 6)
                }
            }
            .foregroundStyle(active ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText.opacity(0.86))
            .padding(.horizontal, 13)
            .padding(.vertical, 6)
            .background {
                if active {
                    Capsule()
                        .fill(MeeqatColors.champagneGold)
                        .matchedGeometryEffect(id: "canvasNavActive", in: navAnim)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Direction B: Editorial Split Shell

    private var editorialSplitShell: some View {
        let sched = store.currentSchedule
        let tz = store.settings.location.timeZone
        let night = store.now < sched.today.fajr ? sched.yesterday : sched.today
        let active = PrayerCalculationEngine.displayWindow(active: sched.active, night: night, now: store.now)
        let remSec = max(0, Int(active.nextPrayerStart.timeIntervalSince(store.now)))

        return HStack(spacing: 0) {
            // Native Translucent macOS Vibrancy Sidebar
            VStack(alignment: .leading, spacing: 6) {
                // Brand & Location (safely below macOS traffic lights)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(store.t("app_name"))
                            .font(MeeqatFonts.headlineSerif(22))
                            .foregroundStyle(MeeqatColors.ivoryText)
                        Text("ميقات")
                            .font(MeeqatFonts.arabicCalligraphy(17))
                            .foregroundStyle(MeeqatColors.champagneGold)
                    }
                    Button {
                        store.showingLocationSheet = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "location.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(MeeqatColors.champagneGold)
                            Text(store.locationLabel(store.settings.location))
                                .font(MeeqatFonts.labelSmall(11.5))
                                .foregroundStyle(MeeqatColors.mutedIvory)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.top, 38)
                .padding(.bottom, 14)

                editorialNavButton(.today, title: store.t("tab_today"), icon: "sun.horizon", shortcut: "⌘1")
                editorialNavButton(.alarms, title: store.t("tab_alarms"), icon: "alarm", shortcut: "⌘2", badge: store.settings.suggestTravelerMode)
                editorialNavButton(.qibla, title: store.t("tab_qibla"), icon: "safari", shortcut: "⌘3")
                editorialNavButton(.timetable, title: store.t("timetable_title"), icon: "calendar", shortcut: "⌘4")
                editorialNavButton(.settings, title: store.t("settings"), icon: "gearshape", shortcut: "⌘,")

                Spacer()

                if store.isAthanPlaying {
                    Button {
                        store.stopPlayingAthan()
                    } label: {
                        Label(store.t("stop_audio"), systemImage: "stop.circle.fill")
                            .font(MeeqatFonts.labelSmall(11.5))
                            .foregroundStyle(MeeqatColors.coralAlert)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(RoundedRectangle(cornerRadius: 10).fill(MeeqatColors.coralAlert.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                }

                // Quick Layout Switcher in Sidebar
                HStack {
                    Text("Layout")
                        .font(MeeqatFonts.labelSmall(11))
                        .foregroundStyle(MeeqatColors.faintIvory)
                    Spacer()
                    DesktopLayoutMenuButton(compact: false)
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 4)

                // Live Next-Prayer Mini Status Card
                Button {
                    store.selectedTab = .today
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Next · \(store.prayerName(active.nextPrayer))")
                                .font(MeeqatFonts.labelSmall(11))
                                .foregroundStyle(MeeqatColors.mutedIvory)
                            Spacer()
                            Text(FormattingHelpers.formatTime(active.nextPrayerStart, timeZone: tz, locale: store.locale))
                                .font(MeeqatFonts.tabularTime(11.5))
                                .foregroundStyle(MeeqatColors.mutedIvory)
                        }
                        Text(FormattingHelpers.formatCountdown(remSec))
                            .font(MeeqatFonts.tabularHero(20))
                            .foregroundStyle(MeeqatColors.champagneGold)
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white.opacity(0.10))
                                Capsule()
                                    .fill(MeeqatColors.champagneGold)
                                    .frame(width: max(4, g.size.width * CGFloat(min(max(0, active.progress), 1))))
                            }
                        }
                        .frame(height: 3.5)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.045)))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(MeeqatColors.subtleBorder, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .padding(.bottom, 14)
            }
            .padding(.horizontal, 12)
            .frame(width: 210)
            .background {
                ZStack {
                    VisualEffectBackdrop(material: .sidebar, blendingMode: .withinWindow)
                    Color(hex: 0x0A0F1C, opacity: 0.72)
                }
            }

            Rectangle()
                .fill(MeeqatColors.hairline)
                .frame(width: 1)

            activeTabContent
                .environment(\.meeqatGlassBackdrop, false)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func editorialNavButton(_ tab: AppTab, title: String, icon: String, shortcut: String, badge: Bool = false) -> some View {
        let active = store.selectedTab == tab
        return Button {
            store.selectedTab = tab
        } label: {
            HStack(spacing: 9) {
                Image(systemName: active ? "\(icon).fill" : icon)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(active ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                    .frame(width: 18)
                Text(title)
                    .font(MeeqatFonts.labelLarge(13))
                    .foregroundStyle(active ? MeeqatColors.champagneGold : MeeqatColors.ivoryText.opacity(0.88))
                    .lineLimit(1)
                Spacer()
                if badge {
                    Circle().fill(MeeqatColors.champagneGold).frame(width: 6, height: 6)
                } else {
                    Text(shortcut)
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(MeeqatColors.faintIvory)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .meeqatHoverRow(selected: active, radius: 10)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Direction C: Minimal Sanctuary Shell

    private var minimalSanctuaryShell: some View {
        let isZenToday = store.zenModeEnabled && store.selectedTab == .today

        return ZStack(alignment: .top) {
            activeTabContent
                .environment(\.meeqatGlassBackdrop, false)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.top, isZenToday ? 0 : 49)

            VStack(spacing: 0) {
                sanctuaryTopBar(floating: isZenToday)
                if !isZenToday {
                    Rectangle()
                        .fill(MeeqatColors.hairline)
                        .frame(height: 1)
                }
            }
        }
    }

    private func sanctuaryTopBar(floating: Bool) -> some View {
        HStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(store.t("app_name"))
                    .font(MeeqatFonts.headlineSerif(19))
                    .foregroundStyle(MeeqatColors.ivoryText)
                Text("ميقات")
                    .font(MeeqatFonts.arabicCalligraphy(15))
                    .foregroundStyle(MeeqatColors.champagneGold.opacity(0.9))
            }

            Spacer(minLength: 10)

            HStack(spacing: 22) {
                sanctuaryTab(.today, title: store.t("tab_today"))
                sanctuaryTab(.alarms, title: store.t("tab_alarms"), badge: store.settings.suggestTravelerMode)
                sanctuaryTab(.qibla, title: store.t("tab_qibla"))
                sanctuaryTab(.timetable, title: store.t("timetable_title"))
                sanctuaryTab(.settings, title: store.t("settings"))
            }

            Spacer(minLength: 10)

            HStack(spacing: 10) {
                if store.isAthanPlaying {
                    Button {
                        store.stopPlayingAthan()
                    } label: {
                        Image(systemName: "stop.circle.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(MeeqatColors.coralAlert)
                    }
                    .buttonStyle(.plain)
                    .help(store.t("stop_audio"))
                }

                Button {
                    store.showingLocationSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "location.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(MeeqatColors.champagneGold)
                        Text(store.locationLabel(store.settings.location))
                            .font(MeeqatFonts.labelSmall(11.5))
                            .foregroundStyle(MeeqatColors.mutedIvory)
                            .lineLimit(1)
                    }
                }
                .buttonStyle(.plain)

                if store.selectedTab == .today {
                    Button {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                            store.zenModeEnabled.toggle()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: store.zenModeEnabled ? "sidebar.right" : "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text(store.zenModeEnabled ? "Exit Zen" : "Zen")
                                .font(MeeqatFonts.labelSmall(11.5))
                        }
                        .foregroundStyle(store.zenModeEnabled ? MeeqatColors.obsidianDeep : MeeqatColors.ivoryText.opacity(0.88))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(store.zenModeEnabled ? MeeqatColors.champagneGold : Color.white.opacity(0.08)))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                    .help("Toggle Zen Mode (⌘\\)")
                }

                DesktopLayoutMenuButton(compact: true)
            }
        }
        .padding(.leading, 82)
        .padding(.trailing, 18)
        .frame(height: 48)
        .background {
            if floating {
                LinearGradient(
                    colors: [Color(hex: 0x060914, opacity: 0.65), Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else {
                MeeqatColors.obsidianSurface
            }
        }
    }

    private func sanctuaryTab(_ tab: AppTab, title: String, badge: Bool = false) -> some View {
        let active = store.selectedTab == tab
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                store.selectedTab = tab
                if tab != .today { store.zenModeEnabled = false }
            }
        } label: {
            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    Text(title)
                        .font(MeeqatFonts.labelMedium(13))
                        .fontWeight(active ? .semibold : .regular)
                        .foregroundStyle(active ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                    if badge {
                        Circle().fill(MeeqatColors.champagneGold).frame(width: 5, height: 5)
                    }
                }
                Rectangle()
                    .fill(active ? MeeqatColors.champagneGold : Color.clear)
                    .frame(height: 2)
                    .clipShape(Capsule())
            }
            .padding(.top, 4)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var activeTabContent: some View {
        switch store.selectedTab {
        case .today: TodayView()
        case .alarms: AlarmsView()
        case .qibla: QiblaView()
        case .timetable: CalendarView()
        case .settings: SettingsView()
        }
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
