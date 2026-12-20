import AppKit
import NookKit
import SwiftUI
import ScreenCaptureKit

/// ⌃⌥S: type a few letters of an app or window title and press Return to go
/// there. Titles are read only while it's open, to match against, and never kept.
@MainActor
final class SearchPanel: ObservableObject {
    static let shared = SearchPanel()

    struct Item: Identifiable {
        var id: CGWindowID
        var pid: pid_t
        var element: AXUIElement
        var app: String
        var icon: NSImage
        var title: String
        var minimized: Bool
        var hidden: Bool
    }

    static let maxRows = 8

    @Published private(set) var query = ""
    @Published private(set) var results: [Item] = []
    @Published var selected = 0

    @Published private(set) var scope: Item?
    private var horizontal = false
    private var all: [Item] = []
    private var panel: KeyPanel?

    var isOpen: Bool { panel?.isVisible ?? false }

    func toggle() {
        if isOpen { close() } else { open() }
    }

    func browse(by direction: Int) {
        if !isOpen {
            open(strip: true)
        } else if !horizontal {
            show(strip: true)
        } else {
            step(direction)
        }
    }

    private func open(strip: Bool = false) {
        TabView.shared.close()
        gather()
        query = ""
        filter()
        // Start on the window used before this one, so Return alone goes back.
        selected = results.count > 1 ? 1 : 0
        show(strip: strip)
    }

    private func show(strip: Bool) {
        horizontal = strip
        let p = panel ?? KeyPanel()
        panel = p
        let f = (Engine.shared.currentDisplay?.screen ?? NSScreen.main ?? NSScreen.screens[0]).frame
        let width = strip ? min(f.width * 0.9, max(560, CGFloat(all.count) * 338 + 64)) : 580
        let size = p.setMaterialContent(SearchContent(model: self, strip: strip, width: width), material: .hudWindow, radius: 16)
        p.setFrame(NSRect(x: f.midX - size.width / 2, y: f.minY + f.height * 0.62 - size.height / 2,
                          width: size.width, height: size.height), display: true)
        p.onKey = { [weak self] e in self?.key(e) ?? false }
        p.onResign = { [weak self] in self?.close() }
        p.makeKeyAndOrderFront(nil)
        p.orderFrontRegardless()
    }

    /// Every standard window: on screen, minimized, or in a hidden app. Most recently used first.
    private func gather() {
        let onScreen = WindowServer.onScreen().map(\.id)
        let visible = Set(onScreen)
        var list: [Item] = []
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular && app.processIdentifier != getpid() {
            for e in AXUIElementCreateApplication(app.processIdentifier).windows {
                guard e.subrole == kAXStandardWindowSubrole, let id = e.windowID else { continue }
                let minimized = e.isMinimized
                guard visible.contains(id) || minimized || app.isHidden else { continue }
                list.append(Item(id: id, pid: app.processIdentifier, element: e, app: app.localizedName ?? "App",
                                 icon: app.icon ?? NSImage(), title: e.title ?? "", minimized: minimized, hidden: app.isHidden))
            }
        }
        let ids = Set(list.map(\.id))
        let recent = Engine.shared.recent.filter(ids.contains)
        let rest = onScreen.filter { ids.contains($0) && !recent.contains($0) }
        let order = recent + rest
        list.sort { (order.firstIndex(of: $0.id) ?? Int.max) < (order.firstIndex(of: $1.id) ?? Int.max) }
        all = list
    }

    private func filter() {
        let candidates = scope.map { app in all.filter { $0.pid == app.pid } } ?? all
        results = WindowSearch.rank(query, items: candidates) { [$0.app, $0.title] }
        selected = 0
    }

    private func key(_ e: NSEvent) -> Bool {
        switch Int(e.keyCode) {
        case 53: close() // esc
        case 36, 76: commit() // return
        case 123, 124:
            if !horizontal { show(strip: true) }
            else { step(e.keyCode == 123 ? -1 : 1) }
        case 125 where horizontal: if scope == nil { setAppScope(true) }
        case 126 where horizontal: setAppScope(false)
        case 125: step(1) // down
        case 126: step(-1) // up
        case 48: step(e.modifierFlags.contains(.shift) ? -1 : 1) // tab
        case 51: // delete
            guard !query.isEmpty else { return true }
            if e.modifierFlags.contains(.option) || e.modifierFlags.contains(.command) { query = "" } else { query.removeLast() }
            filter()
        default:
            // Plain typing only: shortcuts with ⌘ or ⌃ aren't letters.
            guard e.modifierFlags.intersection([.command, .control]).isEmpty,
                  let s = e.characters, !s.isEmpty, s.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) else { return false }
            query += s
            filter()
        }
        return true
    }

    func setAppScope(_ enabled: Bool) {
        let current = results.indices.contains(selected) ? results[selected] : nil
        scope = enabled ? current : nil
        filter()
        selected = results.firstIndex { $0.id == current?.id } ?? 0
    }

    func step(_ by: Int, wrap: Bool = true) {
        let n = results.count
        guard n > 0 else { return }
        let animate = horizontal && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let next = wrap ? ((selected + by) % n + n) % n : min(n - 1, max(0, selected + by))
        withAnimation(animate && abs(next - selected) == 1 ? .snappy(duration: 0.32) : nil) {
            selected = next
        }
    }

    func commit(_ index: Int? = nil) {
        let i = index ?? selected
        let target = results.indices.contains(i) ? results[i] : nil
        close()
        guard let item = target else { return }
        if item.hidden { NSRunningApplication(processIdentifier: item.pid)?.unhide() }
        if item.minimized { item.element.set(kAXMinimizedAttribute, kCFBooleanFalse) }
        let engine = Engine.shared
        if let w = engine.windows[item.id] {
            engine.focus(w, keyboard: true)
        } else {
            AX.focus(item.element, pid: item.pid, wid: item.id)
        }
    }

    func close() {
        panel?.onResign = nil
        panel?.orderOut(nil)
        panel?.contentView = nil
        scope = nil
        all = []
        results = []
    }
}

private struct SearchContent: View {
    @ObservedObject var model: SearchPanel

    let strip: Bool
    let width: CGFloat
    @State private var needsPermission = false
    private let rowHeight: CGFloat = 40

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                if let scope = model.scope {
                    Button { model.setAppScope(false) } label: {
                        Label(scope.app, systemImage: "xmark.circle.fill")
                    }
                }
                Image(systemName: "magnifyingglass").font(.title3).foregroundStyle(.secondary)
                HStack(spacing: 1) {
                    if model.query.isEmpty {
                        Text("Search windows").foregroundStyle(.tertiary)
                    } else {
                        Text(model.query).lineLimit(1).truncationMode(.head)
                        RoundedRectangle(cornerRadius: 1).fill(Color.accentColor).frame(width: 2, height: 20)
                    }
                }
                .font(.title3)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(model.query.isEmpty ? "Search windows" : "Search: \(model.query)")
                Spacer(minLength: 0)
                if needsPermission {
                    Button("Enable live previews") {
                        model.close()
                        if !CGRequestScreenCaptureAccess(),
                           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .help("Allow Screen Recording in System Settings, then reopen the browser.")
                }
            }
            .onAppear { needsPermission = strip && !CGPreflightScreenCaptureAccess() }
            .padding(.horizontal, 16)
            .frame(height: 50)

            Divider().opacity(0.5)

            if strip {
                WindowStrip(model: model, width: width)
            } else {
                let range = WindowSearch.visibleRange(count: model.results.count, selected: model.selected, capacity: SearchPanel.maxRows)
                VStack(spacing: 2) {
                    if range.isEmpty { Text("No windows match").foregroundStyle(.secondary) }
                    ForEach(Array(zip(range, model.results[range])), id: \.1.id) { i, item in
                        row(item, index: i)
                    }
                    Spacer(minLength: 0)
                }
                .padding(6)
                .frame(width: width, height: (rowHeight + 2) * CGFloat(SearchPanel.maxRows) + 12)
                .onScrollWheel(threshold: 64) { delta in model.step(delta > 0 ? -1 : 1, wrap: false) }
            }

            HStack(spacing: 14) {
                Text("↩ Go").fixedSize()
                Text(strip ? "←→ Choose" : "↑↓ Choose   → Browse").fixedSize()
                if strip {
                    Button(model.scope == nil ? "↓ This app" : "↑ All apps") {
                        model.setAppScope(model.scope == nil)
                    }
                    .disabled(model.scope == nil && model.results.isEmpty)
                }
                Text("esc Close").fixedSize()
                Spacer()
                Text(count).fixedSize()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .frame(width: width)
        .environment(\.colorScheme, .dark)
        .fixedSize()
    }

    private var count: String {
        let n = model.results.count
        if n > 1 { return "\(model.selected + 1) of \(n)" }
        return n == 1 ? "1 window" : "\(n) windows"
    }

    private func row(_ item: SearchPanel.Item, index i: Int) -> some View {
        let on = model.selected == i
        let note = item.minimized ? "Minimized" : item.hidden ? "Hidden" : nil
        return HStack(spacing: 10) {
            Image(nsImage: item.icon).resizable().frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title.isEmpty ? item.app : item.title).lineLimit(1).truncationMode(.middle)
                if !item.title.isEmpty {
                    Text(item.app).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let note {
                Text(note).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: rowHeight)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(on ? Color.accentColor.opacity(0.35) : .clear))
        .contentShape(Rectangle())
        .onTapGesture { model.commit(i) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }
}

private struct WindowStrip: View {
    @ObservedObject var model: SearchPanel
    let width: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var windows: [CGWindowID: SCWindow] = [:]
    @State private var appeared = false

    private var position: Binding<CGWindowID?> {
        Binding {
            model.results.indices.contains(model.selected) ? model.results[model.selected].id : nil
        } set: { id in
            if let i = model.results.firstIndex(where: { $0.id == id }), model.selected != i {
                model.selected = i
            }
        }
    }

    var body: some View {
        let cardWidth = min(360, max(240, width * 0.29))
        ScrollView(.horizontal) {
            LazyHStack(spacing: 12) {
                ForEach(Array(model.results.enumerated()), id: \.element.id) { index, item in
                    card(item, index: index)
                        .frame(width: cardWidth, height: cardWidth * 0.6 + 72)
                        .modifier(CardSlide(target: CGFloat(model.selected), position: CGFloat(model.selected), stride: cardWidth + 12))
                        .scrollTransition(.interactive, axis: .horizontal) { [reduceMotion] view, phase in
                            view.scaleEffect(reduceMotion || phase.isIdentity ? 1 : 0.93)
                                .opacity(phase.isIdentity ? 1 : 0.78)
                        }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, (width - cardWidth) / 2, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: position, anchor: .center)
        .coordinateSpace(name: "windowStrip")
        .frame(width: width, height: cardWidth * 0.6 + 110)
        .overlay {
            if model.results.isEmpty { Text("No windows match").foregroundStyle(.secondary) }
        }
        .scaleEffect(appeared || reduceMotion ? 1 : 0.92)
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(reduceMotion ? nil : .spring(duration: 0.32, bounce: 0.12)) { appeared = true }
        }
        .task {
            guard CGPreflightScreenCaptureAccess(),
                  let content = try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true),
                  !Task.isCancelled else { return }
            windows = Dictionary(uniqueKeysWithValues: content.windows.map { ($0.windowID, $0) })
        }
    }

    private func card(_ item: SearchPanel.Item, index: Int) -> some View {
        let active = model.selected == index
        let window = windows[item.id]
        let eligible = !item.minimized && !item.hidden && window?.owningApplication?.processID == item.pid
        return Button { model.commit(index) } label: {
            VStack(spacing: 10) {
                WindowPreview(window: eligible ? window : nil, icon: item.icon, viewportWidth: width)
                HStack(spacing: 8) {
                    Image(nsImage: item.icon).resizable().frame(width: 32, height: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title.isEmpty ? item.app : item.title).font(.headline).truncationMode(.middle)
                        Text(item.minimized ? "\(item.app) · Minimized" : item.hidden ? "\(item.app) · Hidden" : item.app)
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(active ? Color.accentColor.opacity(0.23) : Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(active ? Color.accentColor : .white.opacity(0.12), lineWidth: active ? 2 : 1))
            .scaleEffect(active || reduceMotion ? 1 : 0.955)
            .animation(reduceMotion ? nil : .snappy(duration: 0.22), value: active)
        }
        .buttonStyle(.plain)
        .help(item.title)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}


// macOS jumps the scroll origin on keyboard selection. Animate the content back
// from its previous position, leaving native trackpad scrolling untouched.
private struct CardSlide: ViewModifier, Animatable {
    let target: CGFloat
    var position: CGFloat
    let stride: CGFloat

    var animatableData: CGFloat {
        get { position }
        set { position = newValue }
    }

    func body(content: Content) -> some View {
        content.offset(x: (target - position) * stride)
    }
}
