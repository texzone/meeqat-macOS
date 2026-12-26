import AppKit
import MeeqatCore
import SwiftUI

struct WallpaperEditorView: View {
    @EnvironmentObject var store: MeeqatStore

    @State private var draft: WallpaperStyle = WallpaperStyle()
    @State private var loaded = false
    @State private var showingGallery = false
    @State private var showingPositionEditor = false
    @State private var previewImage: NSImage?
    @State private var statusError: String?

    var body: some View {
        let sched = store.currentSchedule
        let label = WallpaperCountdown(schedule: sched).label(language: store.languageCode)
        let sky = draft.sky(at: sched.prayerSlot)
        let photo = draft.background == .photo

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) {
                // Live Wallpaper Preview
                Button {
                    if draft.showText {
                        showingPositionEditor = true
                    }
                } label: {
                    ZStack {
                        if let previewImage {
                            Image(nsImage: previewImage)
                                .resizable()
                                .aspectRatio(16.0 / 10.0, contentMode: .fit)
                        } else {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(MeeqatColors.obsidianCard)
                                .aspectRatio(16.0 / 10.0, contentMode: .fit)
                        }
                    }
                    .frame(width: 240)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(MeeqatColors.champagneGold.opacity(0.4), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .disabled(!draft.showText)

                // Background Choices
                VStack(spacing: 8) {
                    ForEach([WallpaperBackground.night, .lake, .arches, .photo]) { bg in
                        let selected = draft.background == bg
                        Button {
                            statusError = nil
                            if bg == .photo {
                                if let path = store.importWallpaperPhotoInteractive() {
                                    draft.background = .photo
                                    draft.customPhotoPath = path
                                    draft.crop = 50
                                    draft.fitPhoto = true
                                    draft.skies = []
                                    draft.photoRevision += 1
                                    renderPreview(sched: sched, label: label)
                                }
                            } else {
                                draft.background = bg
                                draft.crop = 50
                                draft.skies = []
                                renderPreview(sched: sched, label: label)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                                    .foregroundStyle(selected ? MeeqatColors.champagneGold : MeeqatColors.mutedIvory)
                                Text(store.t(bg.labelKey))
                                    .font(MeeqatFonts.bodyMedium())
                                    .foregroundStyle(selected ? MeeqatColors.champagneGold : MeeqatColors.ivoryText)
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .meeqatCard(elevated: selected, highlighted: selected, radius: 12)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Night Skies Gallery Entry
            Button {
                showingGallery = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(MeeqatColors.champagneGold)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.t("wall_skies"))
                            .font(MeeqatFonts.titleMedium())
                            .foregroundStyle(MeeqatColors.ivoryText)
                        let desc: String = {
                            guard let sky else { return store.t("sky_browse") }
                            if draft.skies.count == 1 { return store.t(sky.labelKey) }
                            return "\(store.t(sky.labelKey)) · \(store.tf("sky_selected", draft.skies.count))"
                        }()
                        Text(desc)
                            .font(MeeqatFonts.labelSmall())
                            .foregroundStyle(MeeqatColors.mutedIvory)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
                .padding(12)
                .meeqatCard(highlighted: draft.background == .skies, radius: 14)
            }
            .buttonStyle(.plain)

            // Position & Style Controls
            VStack(alignment: .leading, spacing: 10) {
                if photo {
                    Toggle(store.t("wall_fit"), isOn: $draft.fitPhoto)
                        .toggleStyle(.switch)
                        .tint(MeeqatColors.champagneGold)
                        .foregroundStyle(MeeqatColors.ivoryText)
                    if !draft.fitPhoto {
                        HStack {
                            Text(store.t("wall_crop")).foregroundStyle(MeeqatColors.ivoryText)
                            Slider(value: Binding(get: { Double(draft.crop) }, set: { draft.crop = Int($0.rounded()) }), in: 0...100)
                                .tint(MeeqatColors.champagneGold)
                        }
                    }
                }

                Toggle(store.t("wall_show_text"), isOn: $draft.showText.animation(.easeInOut(duration: 0.18)))
                    .toggleStyle(.switch)
                    .tint(MeeqatColors.champagneGold)
                    .foregroundStyle(MeeqatColors.ivoryText)

                if draft.showText {
                    Button {
                        showingPositionEditor = true
                    } label: {
                        Label(store.t("wall_position"), systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(MeeqatSecondaryButtonStyle(accent: true))

                    HStack {
                        Text(store.t("wall_size")).foregroundStyle(MeeqatColors.ivoryText)
                        Slider(value: Binding(get: { Double(draft.size) }, set: { draft.size = Int($0.rounded()) }), in: 14...30)
                            .tint(MeeqatColors.champagneGold)
                        Text("\(draft.size)").font(MeeqatFonts.tabularTime(13)).foregroundStyle(MeeqatColors.champagneGold).frame(width: 28)
                    }

                    HStack(spacing: 20) {
                        Toggle(store.t("wall_serif"), isOn: $draft.serif)
                            .toggleStyle(.switch).tint(MeeqatColors.champagneGold).foregroundStyle(MeeqatColors.ivoryText)
                        Toggle(store.t("wall_gold"), isOn: $draft.gold)
                            .toggleStyle(.switch).tint(MeeqatColors.champagneGold).foregroundStyle(MeeqatColors.ivoryText)
                    }
                }

                HStack(spacing: 12) {
                    Toggle(
                        draft.showText
                            ? "Auto-update Desktop Wallpaper at each prayer & minute"
                            : "Auto-update Desktop Wallpaper at each prayer",
                        isOn: Binding(
                            get: { store.settings.liveDesktopWallpaperEnabled },
                            set: { on in
                                store.updateSettings { $0.liveDesktopWallpaperEnabled = on }
                                if on { store.refreshDesktopWallpaperNow() }
                            }
                        )
                    )
                    .toggleStyle(.switch)
                    .tint(MeeqatColors.champagneGold)
                    .foregroundStyle(MeeqatColors.ivoryText)

                    if draft.background == .skies && draft.skies.count >= 2 {
                        Spacer(minLength: 8)
                        Button {
                            draft = draft.shuffledSkies(at: sched.prayerSlot)
                        } label: {
                            Label(store.t("sky_randomize"), systemImage: "shuffle")
                        }
                        .buttonStyle(MeeqatSecondaryButtonStyle(compact: true, accent: true))
                    }
                }
            }
            .padding(14)
            .meeqatCard(radius: 16)

            if store.isDownloadingWallpapers {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Downloading 4K Mac Night Skies…")
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.champagneGold)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .meeqatCard(elevated: true, radius: 12)
            }

            if let statusError {
                Text(statusError)
                    .font(MeeqatFonts.labelSmall())
                    .foregroundStyle(MeeqatColors.coralAlert)
            }

            Button {
                store.saveAndApplyDesktopWallpaper(draft, enableAutoRefresh: true)
            } label: {
                Text(store.t("wall_apply"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(MeeqatPrimaryButtonStyle(compact: false))

            Text(store.t("wall_help"))
                .font(MeeqatFonts.labelSmall())
                .foregroundStyle(MeeqatColors.mutedIvory)
        }
        .onAppear {
            if !loaded {
                draft = store.wallpaperStyle
                loaded = true
            }
            renderPreview(sched: sched, label: label)
        }
        .onChange(of: draft) { _, _ in
            renderPreview(sched: store.currentSchedule, label: WallpaperCountdown(schedule: store.currentSchedule).label(language: store.languageCode))
        }
        .onChange(of: store.isDownloadingWallpapers) { _, _ in
            renderPreview(sched: store.currentSchedule, label: WallpaperCountdown(schedule: store.currentSchedule).label(language: store.languageCode))
        }
        .sheet(isPresented: $showingPositionEditor) {
            WallpaperPositionEditorSheet(initial: draft, schedule: sched, label: label) { updated in
                draft = updated
                showingPositionEditor = false
            } onDismiss: {
                showingPositionEditor = false
            }
            .environmentObject(store)
        }
        .sheet(isPresented: $showingGallery) {
            NightSkyGallerySheet(initialSelection: draft.skies, allowRotation: true) { skies in
                let same = (draft.skies == skies)
                draft.background = .skies
                draft.skies = skies
                draft.crop = 50
                if !same { draft.firstSlot = sched.prayerSlot }
                showingGallery = false
            } onClose: {
                showingGallery = false
            }
            .environmentObject(store)
        }
    }

    private func renderPreview(sched: PrayerSchedule, label: WallpaperLabel) {
        let effectiveLabel: WallpaperLabel? = draft.showText ? label : nil
        let sky = draft.sky(at: sched.prayerSlot)
        let bg = WallpaperRenderer.loadWallpaperImage(style: draft, period: sched.scenePeriod, sky: sky, nightSkyStore: store.nightSkyStore)
        if let rendered = WallpaperRenderer.render(style: draft, image: bg, label: effectiveLabel, width: 960, height: 600) {
            previewImage = NSImage(cgImage: rendered.image, size: NSSize(width: 480, height: 300))
        }
        if draft.background == .skies, let sky, bg == nil {
            let currentDraft = draft
            let skyStore = store.nightSkyStore
            Task {
                if let thumb = try? await skyStore.preview(for: sky),
                   let rendered = WallpaperRenderer.render(style: currentDraft, image: thumb, label: effectiveLabel, width: 960, height: 600) {
                    await MainActor.run {
                        previewImage = NSImage(cgImage: rendered.image, size: NSSize(width: 480, height: 300))
                    }
                }
            }
            store.ensureSelectedSkiesDownloaded(refreshDesktopAfter: store.settings.liveDesktopWallpaperEnabled)
        }
    }
}

struct WallpaperPositionEditorSheet: View {
    @EnvironmentObject var store: MeeqatStore
    let initial: WallpaperStyle
    let schedule: PrayerSchedule
    let label: WallpaperLabel
    let onDone: (WallpaperStyle) -> Void
    let onDismiss: () -> Void

    @State private var style: WallpaperStyle
    @State private var renderedImage: NSImage?
    @State private var labelBounds: CGRect = .zero
    @State private var cleanPreview: Bool = false
    @State private var exactX: String = ""
    @State private var exactY: String = ""
    @State private var showExactFields: Bool = false

    private let canvasW = 720
    private let canvasH = 450

    init(initial: WallpaperStyle, schedule: PrayerSchedule, label: WallpaperLabel, onDone: @escaping (WallpaperStyle) -> Void, onDismiss: @escaping () -> Void) {
        self.initial = initial
        self.schedule = schedule
        self.label = label
        self.onDone = onDone
        self.onDismiss = onDismiss
        _style = State(initialValue: initial)
    }

    var body: some View {
        let measured = WallpaperRenderer.measureLabel(style: style, label: label, w: CGFloat(canvasW), h: CGFloat(canvasH))
        let frame = measured.placement

        VStack(spacing: 12) {
            HStack {
                Text(store.t("wall_position"))
                    .font(MeeqatFonts.headlineSerif(24))
                    .foregroundStyle(MeeqatColors.ivoryText)
                Spacer()
                Text("X \(Int(labelBounds.minX.rounded()))  Y \(Int(labelBounds.minY.rounded())) px")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(MeeqatColors.champagneGold)
                Button(cleanPreview ? "Show Controls" : "Clean Preview") {
                    cleanPreview.toggle()
                }
                .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
                Button(store.t("cancel"), action: onDismiss).buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
                Button(store.t("done")) { onDone(style) }
                    .buttonStyle(MeeqatPrimaryButtonStyle(compact: true))
            }

            // Interactive Canvas
            ZStack(alignment: .topLeading) {
                if let renderedImage {
                    Image(nsImage: renderedImage)
                        .resizable()
                        .frame(width: CGFloat(canvasW), height: CGFloat(canvasH))
                }
                if !cleanPreview {
                    RoundedRectangle(cornerRadius: 5)
                        .strokeBorder(MeeqatColors.champagneGold, lineWidth: 1.5)
                        .frame(width: labelBounds.width + 8, height: labelBounds.height + 8)
                        .offset(x: labelBounds.minX - 4, y: labelBounds.minY - 4)
                }
            }
            .frame(width: CGFloat(canvasW), height: CGFloat(canvasH))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(MeeqatColors.subtleBorder, lineWidth: 1))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { val in
                        style = frame.place(style: style, centerX: val.location.x, centerY: val.location.y)
                        rerender()
                    }
            )

            if !cleanPreview {
                HStack(spacing: 16) {
                    // 1px & 5px Nudge Controls
                    ForEach([1, 5], id: \.self) { step in
                        HStack(spacing: 4) {
                            Text("\(step)px")
                                .font(MeeqatFonts.labelSmall())
                                .foregroundStyle(step == 1 ? MeeqatColors.ivoryText : MeeqatColors.champagneGold)
                                .frame(width: 28)
                            nudgeBtn("arrow.left") { style = frame.move(style: style, dx: -CGFloat(step), dy: 0); rerender() }
                            nudgeBtn("arrow.up") { style = frame.move(style: style, dx: 0, dy: -CGFloat(step)); rerender() }
                            nudgeBtn("arrow.down") { style = frame.move(style: style, dx: 0, dy: CGFloat(step)); rerender() }
                            nudgeBtn("arrow.right") { style = frame.move(style: style, dx: CGFloat(step), dy: 0); rerender() }
                        }
                    }

                    Spacer()

                    Button {
                        style.x = 0.5
                        rerender()
                    } label: {
                        Label(store.t("wall_center"), systemImage: "align.horizontal.center")
                    }
                    .buttonStyle(MeeqatSecondaryButtonStyle(compact: true, accent: true))

                    Button("X/Y px") {
                        exactX = String(Int(labelBounds.minX.rounded()))
                        exactY = String(Int(labelBounds.minY.rounded()))
                        showExactFields.toggle()
                    }
                    .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
                }

                if showExactFields {
                    HStack {
                        Text("X:").foregroundStyle(MeeqatColors.mutedIvory)
                        TextField("X", text: $exactX).frame(width: 70).textFieldStyle(.roundedBorder)
                        Text("Y:").foregroundStyle(MeeqatColors.mutedIvory)
                        TextField("Y", text: $exactY).frame(width: 70).textFieldStyle(.roundedBorder)
                        Button(store.t("apply")) {
                            if let ix = Double(exactX), let iy = Double(exactY) {
                                style = frame.place(style: style, centerX: CGFloat(ix) + labelBounds.width / 2, centerY: CGFloat(iy) + labelBounds.height / 2)
                                rerender()
                            }
                        }
                        .buttonStyle(MeeqatPrimaryButtonStyle(compact: true))
                        Spacer()
                    }
                }
            }
        }
        .padding(18)
        .background(MeeqatColors.obsidianDeep)
        .onAppear { rerender() }
    }

    private func nudgeBtn(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .frame(width: 18, height: 18)
        }
        .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
    }

    private func rerender() {
        let sky = style.sky(at: schedule.prayerSlot)
        let bg = WallpaperRenderer.loadWallpaperImage(style: style, period: schedule.scenePeriod, sky: sky, nightSkyStore: store.nightSkyStore)
        let renderScale = 2
        if let res = WallpaperRenderer.render(style: style, image: bg, label: label, width: canvasW * renderScale, height: canvasH * renderScale) {
            renderedImage = NSImage(cgImage: res.image, size: NSSize(width: canvasW, height: canvasH))
            let s = CGFloat(renderScale)
            labelBounds = CGRect(
                x: res.labelBounds.minX / s,
                y: res.labelBounds.minY / s,
                width: res.labelBounds.width / s,
                height: res.labelBounds.height / s
            )
        }
    }
}

// MARK: - Night Skies 60-Wallpaper Gallery

struct NightSkyGallerySheet: View {
    @EnvironmentObject var store: MeeqatStore
    let initialSelection: [NightSky]
    let allowRotation: Bool
    let onChoose: ([NightSky]) -> Void
    let onClose: () -> Void

    @State private var rotating: Bool
    @State private var choices: [NightSky]
    @State private var selectedAlbum: SkyAlbum? = nil
    @State private var localOnly: Bool = false
    @State private var installed: Set<NightSky> = []
    @State private var previews: [NightSky: NSImage] = [:]
    @State private var downloadingProgress: Float?
    @State private var failedError: Bool = false

    init(initialSelection: [NightSky], allowRotation: Bool, onChoose: @escaping ([NightSky]) -> Void, onClose: @escaping () -> Void) {
        self.initialSelection = initialSelection
        self.allowRotation = allowRotation
        self.onChoose = onChoose
        self.onClose = onClose
        _rotating = State(initialValue: allowRotation && initialSelection.count > 1)
        _choices = State(initialValue: initialSelection)
    }

    var body: some View {
        let selected = rotating ? choices : Array(choices.prefix(1))
        let visible: [NightSky] = localOnly
            ? NightSky.allCases.filter { installed.contains($0) }
            : (selectedAlbum?.skies ?? NightSky.allCases)
        let missingBytes = selected.filter { !installed.contains($0) }.reduce(Int64(0)) { $0 + $1.asset.bytes }
        let valid = rotating ? selected.count >= 2 : !selected.isEmpty
        let allChecked = !visible.isEmpty && visible.allSatisfy { selected.contains($0) }
        let inUse = Set(initialSelection + store.wallpaperStyle.skies + [NightSky.fromAssetName(store.settings.alarmSky)].compactMap { $0 })

        VStack(spacing: 12) {
            HStack {
                Text(store.t("wall_skies"))
                    .font(MeeqatFonts.headlineSerif(26))
                    .foregroundStyle(MeeqatColors.ivoryText)
                Spacer()
                Button(store.t("close"), action: onClose).buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
            }

            if allowRotation {
                Toggle(isOn: $rotating) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.t("sky_rotation")).font(MeeqatFonts.titleMedium()).foregroundStyle(MeeqatColors.ivoryText)
                        Text(store.t(rotating ? "sky_choose_many" : "sky_choose_one")).font(MeeqatFonts.labelSmall()).foregroundStyle(MeeqatColors.mutedIvory)
                    }
                }
                .toggleStyle(.switch)
                .tint(MeeqatColors.champagneGold)
                .padding(12)
                .meeqatCard(radius: 14)
            } else {
                Text(store.t("sky_choose_one"))
                    .font(MeeqatFonts.labelSmall())
                    .foregroundStyle(MeeqatColors.mutedIvory)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Album Filter Bar
            HStack {
                Menu {
                    Button("\(store.t("sky_all")) · \(NightSky.allCases.count)") {
                        selectedAlbum = nil; localOnly = false
                    }
                    Button("\(store.t("sky_local")) · \(installed.count)") {
                        selectedAlbum = nil; localOnly = true
                    }
                    .disabled(installed.isEmpty)
                    Divider()
                    ForEach(SkyAlbum.allCases) { album in
                        Button(store.t(album.labelKey)) {
                            selectedAlbum = album; localOnly = false
                        }
                    }
                } label: {
                    let title = localOnly ? store.t("sky_local") : (selectedAlbum.map { store.t($0.labelKey) } ?? store.t("sky_all"))
                    Label("\(title) · \(visible.count)", systemImage: "photo.on.rectangle.angled")
                }

                Spacer()

                if rotating && choices.count >= 2 {
                    Button {
                        var next = choices.shuffled()
                        if next == choices {
                            next.swapAt(0, 1)
                        }
                        choices = next
                    } label: {
                        Label(store.t("sky_randomize"), systemImage: "shuffle")
                    }
                    .buttonStyle(MeeqatSecondaryButtonStyle(compact: true, accent: true))
                    .disabled(downloadingProgress != nil)
                }

                if rotating && !visible.isEmpty {
                    Button(store.t(allChecked ? "sky_clear" : "sky_select_all")) {
                        if allChecked {
                            choices.removeAll { visible.contains($0) }
                        } else {
                            for s in visible where !choices.contains(s) { choices.append(s) }
                        }
                    }
                    .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
                    .disabled(downloadingProgress != nil)
                }
            }

            if failedError {
                HStack {
                    Text(store.t("download_error"))
                        .font(MeeqatFonts.labelSmall())
                        .foregroundStyle(MeeqatColors.coralAlert)
                    Spacer()
                    Button(store.t("sky_retry")) {
                        failedError = false
                        loadPreviews(for: visible)
                    }
                    .buttonStyle(MeeqatSecondaryButtonStyle(compact: true))
                }
            }

            ScrollView {
                if visible.isEmpty {
                    Text(store.t("sky_empty"))
                        .foregroundStyle(MeeqatColors.mutedIvory)
                        .padding(40)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 195), spacing: 12)], spacing: 12) {
                        ForEach(visible) { sky in
                            let isLocal = installed.contains(sky)
                            let idx = selected.firstIndex(of: sky)
                            let removable = isLocal && !inUse.contains(sky) && idx == nil
                            skyCard(sky: sky, isLocal: isLocal, selectionIndex: idx, removable: removable)
                        }
                    }
                }
            }

            if let prog = downloadingProgress {
                ProgressView(value: prog)
                    .tint(MeeqatColors.champagneGold)
            }

            let actionTitle: String = {
                if let prog = downloadingProgress {
                    return "\(store.t("downloading")) \(Int(prog * 100))%"
                }
                let base = rotating ? store.tf("sky_use_selected", selected.count) : store.t("sky_use")
                if missingBytes > 0 {
                    let sizeStr = ByteCountFormatter.string(fromByteCount: missingBytes, countStyle: .file)
                    return "\(base) · \(sizeStr)"
                }
                return base
            }()

            Button {
                confirmSelection(selected)
            } label: {
                Text(actionTitle)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(MeeqatPrimaryButtonStyle(compact: false))
            .opacity((!valid || downloadingProgress != nil) ? 0.45 : 1.0)
            .disabled(!valid || downloadingProgress != nil)
        }
        .padding(20)
        .frame(width: 720, height: 640)
        .background(MeeqatColors.obsidianDeep)
        .onAppear {
            installed = Set(store.nightSkyStore.installed())
            loadPreviews(for: visible)
        }
        .onChange(of: selectedAlbum) { _, _ in
            loadPreviews(for: selectedAlbum?.skies ?? NightSky.allCases)
        }
    }

    private func skyCard(sky: NightSky, isLocal: Bool, selectionIndex: Int?, removable: Bool) -> some View {
        let isSelected = selectionIndex != nil
        return ZStack(alignment: .bottomLeading) {
            if let img = previews[sky] {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 132)
                    .clipped()
            } else {
                Rectangle()
                    .fill(MeeqatColors.obsidianCard)
                    .frame(height: 132)
                    .overlay(Image(systemName: "sparkles").foregroundStyle(MeeqatColors.champagneGold.opacity(0.4)))
            }

            LinearGradient(colors: [.clear, .black.opacity(0.92)], startPoint: .center, endPoint: .bottom)

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    if let selectionIndex {
                        Text(rotating ? "\(selectionIndex + 1)" : "✓")
                            .font(MeeqatFonts.labelSmall(11))
                            .fontWeight(.bold)
                            .foregroundStyle(MeeqatColors.obsidianDeep)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(MeeqatColors.champagneGold))
                    }
                    Spacer()
                    if removable {
                        Button {
                            try? store.nightSkyStore.remove(sky: sky)
                            installed.remove(sky)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 11))
                                .foregroundStyle(.white)
                                .padding(6)
                                .background(Circle().fill(MeeqatColors.obsidianDeep.opacity(0.8)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                Spacer()
                Text(store.t(sky.labelKey))
                    .font(MeeqatFonts.labelLarge(12.5))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                let sizeStr = isLocal ? store.t("sky_local") : ByteCountFormatter.string(fromByteCount: sky.asset.bytes, countStyle: .file)
                Label(sizeStr, systemImage: isLocal ? "checkmark.circle.fill" : "arrow.down.circle")
                    .font(MeeqatFonts.labelSmall(10.5))
                    .foregroundStyle(MeeqatColors.champagneGold)
            }
            .padding(10)
        }
        .frame(height: 132)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isSelected ? MeeqatColors.champagneGold : MeeqatColors.subtleBorder, lineWidth: isSelected ? 2.2 : 1)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            guard downloadingProgress == nil else { return }
            if !rotating {
                choices = [sky]
            } else if let idx = choices.firstIndex(of: sky) {
                choices.remove(at: idx)
            } else {
                choices.append(sky)
            }
        }
    }

    private func loadPreviews(for skies: [NightSky]) {
        let albums = Set(skies.map(\.album))
        for album in albums {
            for sky in album.skies where previews[sky] == nil {
                Task {
                    if let cg = try? await store.nightSkyStore.preview(for: sky) {
                        previews[sky] = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
                    }
                }
            }
        }
    }

    private func confirmSelection(_ selected: [NightSky]) {
        let missing = selected.filter { !installed.contains($0) }
        if missing.isEmpty {
            onChoose(selected)
            return
        }
        failedError = false
        downloadingProgress = 0
        let total = missing.reduce(Int64(0)) { $0 + $1.asset.bytes }
        Task {
            var completed: Int64 = 0
            do {
                for sky in missing {
                    _ = try await store.nightSkyStore.download(sky: sky) { frac in
                        Task { @MainActor in
                            downloadingProgress = Float(Double(completed) + Double(frac) * Double(sky.asset.bytes)) / Float(max(1, total))
                        }
                    }
                    completed += sky.asset.bytes
                    installed.insert(sky)
                }
                downloadingProgress = nil
                onChoose(selected)
            } catch {
                downloadingProgress = nil
                failedError = true
            }
        }
    }
}
