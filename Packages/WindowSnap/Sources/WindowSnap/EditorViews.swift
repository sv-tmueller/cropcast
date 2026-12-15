#if canImport(AppKit)
import AppKit

/// A small button that runs a closure. It never takes keyboard focus, so
/// Return and Esc always reach the editor and never press a button.
final class ClosureButton: NSButton {
    var onPress: (() -> Void)?

    init(title: String) {
        super.init(frame: .zero)
        self.title = title
        bezelStyle = .rounded
        controlSize = .small
        font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        target = self
        action = #selector(ClosureButton.pressed)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var acceptsFirstResponder: Bool { false }

    @objc private func pressed() { onPress?() }
}

/// The target of a menu item: runs a closure. Menu items do not retain their
/// target, so the owner keeps these.
final class ClosureTarget: NSObject {
    private let run: () -> Void

    init(_ run: @escaping () -> Void) {
        self.run = run
        super.init()
    }

    @objc func fire() { run() }
}

/// A rounded translucent bar holding a row or column of controls. Clicks on
/// its background are swallowed, so they never select the zone below it.
class EditorBarView: NSVisualEffectView {
    private let stack = NSStackView()

    init(orientation: NSUserInterfaceLayoutOrientation, views: [NSView]) {
        super.init(frame: .zero)
        material = .hudWindow
        blendingMode = .withinWindow
        state = .active
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.masksToBounds = true
        stack.orientation = orientation
        stack.spacing = 6
        stack.edgeInsets = NSEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        for view in views { stack.addArrangedSubview(view) }
        addSubview(stack)
        fit()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Sizes the bar to its controls; call again after the controls change.
    func fit() {
        let size = stack.fittingSize
        stack.frame = NSRect(origin: .zero, size: size)
        setFrameSize(size)
    }

    override func mouseDown(with event: NSEvent) {}
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// The small bar beside the selected zone: Split across, Split down, Merge.
final class ZoneActionBar: EditorBarView {
    let acrossButton: ClosureButton
    let downButton: ClosureButton
    let mergeButton: ClosureButton

    init() {
        let across = ClosureButton(title: "Split across")
        let down = ClosureButton(title: "Split down")
        let merge = ClosureButton(title: "Merge")
        acrossButton = across
        downButton = down
        mergeButton = merge
        super.init(orientation: .vertical, views: [across, down, merge])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func apply(_ actions: EditorActions) {
        acrossButton.isEnabled = actions.splitAcross
        downButton.isEnabled = actions.splitDown
        mergeButton.isEnabled = actions.merge
    }
}

/// The one toolbar: "Start from…", Cancel, Done.
final class EditorToolbarView: EditorBarView {
    let templateButton: NSPopUpButton
    let cancelButton: ClosureButton
    let doneButton: ClosureButton
    var onTemplate: ((SnapTemplate) -> Void)?
    private var targets: [ClosureTarget] = []

    init() {
        let templates = NSPopUpButton(frame: .zero, pullsDown: true)
        templates.controlSize = .small
        templates.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        let cancel = ClosureButton(title: "Cancel")
        let done = ClosureButton(title: "Done")
        templateButton = templates
        cancelButton = cancel
        doneButton = done
        super.init(orientation: .horizontal, views: [templates, cancel, done])

        // The first item of a pull-down menu is its title.
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Start from…", action: nil, keyEquivalent: ""))
        for template in SnapTemplate.allCases {
            let target = ClosureTarget { [weak self] in self?.onTemplate?(template) }
            targets.append(target)
            let item = NSMenuItem(title: template.menuTitle, action: #selector(ClosureTarget.fire), keyEquivalent: "")
            item.target = target
            menu.addItem(item)
        }
        templates.menu = menu
        fit()
    }

    required init?(coder: NSCoder) { fatalError("not used") }
}

extension SnapTemplate {
    fileprivate var menuTitle: String {
        switch self {
        case .halves: "Halves"
        case .thirds: "Thirds"
        case .oneTwoOne: "1 + 2 + 1"
        case .clear: "Clear"
        }
    }
}

/// One screen's editor surface: draws the zones, lines and handles of that
/// screen's layout over a dimmed screen, and forwards clicks, drags and keys
/// to the editor. Its own coordinates are top-left origin and cover exactly
/// the screen, so a point here is a point in the screen's frame minus its
/// origin.
final class EditorCanvasView: NSView {
    weak var editor: LayoutEditor?

    private var screenKey = ""
    private var showsToolbar = false
    private var state: LayoutEditorState?
    private var draggedLine: NodePath?
    private let zoneBar = ZoneActionBar()
    private let toolbar = EditorToolbarView()

    /// Size of a handle (the grabbable pill in the middle of a line), along
    /// and across its line; the hit area is a few points larger.
    private static let handleLength: CGFloat = 40
    private static let handleThickness: CGFloat = 12
    private static let handleSlop: CGFloat = 6

    init() {
        super.init(frame: .zero)
        addSubview(zoneBar)
        addSubview(toolbar)
        zoneBar.isHidden = true
        toolbar.isHidden = true
        zoneBar.acrossButton.onPress = { [weak self] in self?.editor?.splitSelected(.across) }
        zoneBar.downButton.onPress = { [weak self] in self?.editor?.splitSelected(.down) }
        zoneBar.mergeButton.onPress = { [weak self] in self?.editor?.mergeSelected() }
        toolbar.onTemplate = { [weak self] template in self?.editor?.applyTemplate(template) }
        toolbar.cancelButton.onPress = { [weak self] in self?.editor?.cancelFromUI() }
        toolbar.doneButton.onPress = { [weak self] in self?.editor?.doneFromUI() }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Shows `state` for the screen with `screenKey`. The window must already
    /// have the screen's frame.
    func update(state: LayoutEditorState, screenKey: String, showsToolbar: Bool) {
        self.state = state
        self.screenKey = screenKey
        self.showsToolbar = showsToolbar
        layoutBars()
        needsDisplay = true
    }

    // MARK: - Geometry

    private var screen: EditorScreen? {
        state?.screens.first { $0.key == screenKey }
    }

    private var origin: CGPoint { screen?.frame.origin ?? .zero }

    private func local(_ rect: CGRect) -> CGRect {
        rect.offsetBy(dx: -origin.x, dy: -origin.y)
    }

    private func local(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x - origin.x, y: point.y - origin.y)
    }

    /// A point of this view in the editor's shared (AX) space.
    private func shared(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x + origin.x, y: point.y + origin.y)
    }

    private func handleRect(for line: SplitLine) -> CGRect {
        let middle = local(line.midpoint)
        let size = line.axis == .down
            ? CGSize(width: Self.handleThickness, height: Self.handleLength)
            : CGSize(width: Self.handleLength, height: Self.handleThickness)
        return CGRect(x: middle.x - size.width / 2, y: middle.y - size.height / 2, width: size.width, height: size.height)
    }

    private func layoutBars() {
        guard let state, let screen else {
            zoneBar.isHidden = true
            toolbar.isHidden = true
            return
        }
        if let selection = state.selection, selection.screenKey == screenKey,
           let zone = state.zones(for: screenKey).first(where: { $0.path == selection.path }) {
            zoneBar.apply(state.actions)
            let rect = local(zone.rect)
            let size = zoneBar.frame.size
            zoneBar.setFrameOrigin(CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2))
            zoneBar.isHidden = false
        } else {
            zoneBar.isHidden = true
        }
        toolbar.isHidden = !showsToolbar
        if showsToolbar {
            let belowMenuBar = screen.visibleFrame.origin.y - screen.frame.origin.y
            toolbar.setFrameOrigin(CGPoint(x: (bounds.width - toolbar.frame.width) / 2, y: belowMenuBar + 12))
        }
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let state else { return }
        NSColor.black.withAlphaComponent(0.3).setFill()
        NSBezierPath.fill(bounds)

        for zone in state.zones(for: screenKey) {
            let selected = state.selection == EditorSelection(screenKey: screenKey, path: zone.path)
            let shown = local(SnapFrame.frame(in: zone.rect) ?? zone.rect)
            let path = NSBezierPath(roundedRect: shown, xRadius: 8, yRadius: 8)
            let tint = selected ? NSColor.controlAccentColor : NSColor.white
            tint.withAlphaComponent(selected ? 0.45 : 0.22).setFill()
            path.fill()
            tint.withAlphaComponent(selected ? 0.95 : 0.8).setStroke()
            path.lineWidth = 2
            path.stroke()
        }

        let lines = state.lines(for: screenKey)
        for line in lines {
            let path = NSBezierPath()
            path.move(to: local(line.start))
            path.line(to: local(line.end))
            path.lineWidth = 3
            NSColor.white.withAlphaComponent(0.9).setStroke()
            path.stroke()
        }
        for line in lines {
            let pill = NSBezierPath(roundedRect: handleRect(for: line), xRadius: 6, yRadius: 6)
            NSColor.white.setFill()
            pill.fill()
            NSColor.black.withAlphaComponent(0.35).setStroke()
            pill.lineWidth = 1
            pill.stroke()
        }
    }

    // MARK: - Mouse and keys

    override func mouseDown(with event: NSEvent) {
        guard let state else { return }
        let point = convert(event.locationInWindow, from: nil)
        let grabbed = state.lines(for: screenKey).first { line in
            handleRect(for: line).insetBy(dx: -Self.handleSlop, dy: -Self.handleSlop).contains(point)
        }
        if let grabbed {
            draggedLine = grabbed.path
            return
        }
        draggedLine = nil
        editor?.select(onScreen: screenKey, at: shared(point))
    }

    override func mouseDragged(with event: NSEvent) {
        guard let draggedLine else { return }
        let point = convert(event.locationInWindow, from: nil)
        editor?.moveLine(onScreen: screenKey, at: draggedLine, toPointer: shared(point))
    }

    override func mouseUp(with event: NSEvent) {
        draggedLine = nil
    }

    /// Return saves, Esc discards, every other key is ignored: no beep, and
    /// it never reaches another responder.
    override func keyDown(with event: NSEvent) {
        editor?.handle(EditorKey(keyCode: event.keyCode))
    }
}

/// The editor's window on one screen: borderless, covering the whole screen
/// (menu bar included) above normal windows, and able to become key even
/// though CropCast is an accessory app, so it receives Return and Esc.
final class EditorWindow: NSWindow {
    let canvas = EditorCanvasView()

    init() {
        // `defer: false` gives a valid windowNumber right away.
        super.init(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        contentView = canvas
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        collectionBehavior = [.canJoinAllSpaces, .ignoresCycle, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        isMovable = false
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// The window covers a whole screen including the menu bar; never let AppKit move it.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}
#endif
