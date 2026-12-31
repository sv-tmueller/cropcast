#if canImport(AppKit)
import AppKit

/// The colours of the mockup (EditorOnScreen).
@MainActor
enum EditorPalette {
    static let selectedBorder = NSColor(srgbRed: 143.0 / 255, green: 184.0 / 255, blue: 255.0 / 255, alpha: 1)
    static let selectedFill = NSColor(srgbRed: 64.0 / 255, green: 132.0 / 255, blue: 255.0 / 255, alpha: 0.30)
    static let zoneBarBackground = NSColor(srgbRed: 30.0 / 255, green: 30.0 / 255, blue: 32.0 / 255, alpha: 0.92)
    static let zoneBarButton = NSColor(srgbRed: 58.0 / 255, green: 58.0 / 255, blue: 60.0 / 255, alpha: 1)
    static let toolbarBackground = NSColor(srgbRed: 245.0 / 255, green: 245.0 / 255, blue: 247.0 / 255, alpha: 0.96)
    static let toolbarText = NSColor(srgbRed: 0.11, green: 0.11, blue: 0.12, alpha: 1)
    static let toolbarBorder = NSColor(srgbRed: 0.72, green: 0.72, blue: 0.74, alpha: 1)
    static let done = NSColor(srgbRed: 47.0 / 255, green: 111.0 / 255, blue: 214.0 / 255, alpha: 1)
}

/// How a `ClosureButton` looks.
enum EditorButtonStyle {
    /// In the zone bar: white on dark grey.
    case bar
    /// Toolbar Cancel: white with a grey border.
    case cancel
    /// Toolbar Done: filled blue, bold white.
    case done
}

/// A small flat button that runs a closure. It never takes keyboard focus, so
/// Return and Esc always reach the editor and never press a button, and it
/// accepts the click that makes its window key.
final class ClosureButton: NSButton {
    var onPress: (() -> Void)?

    init(title: String, style: EditorButtonStyle) {
        super.init(frame: .zero)
        self.title = title
        isBordered = false
        wantsLayer = true
        target = self
        action = #selector(ClosureButton.pressed)

        let textColor: NSColor
        switch style {
        case .bar:
            layer?.backgroundColor = EditorPalette.zoneBarButton.cgColor
            layer?.cornerRadius = 6
            textColor = .white
        case .cancel:
            layer?.backgroundColor = NSColor.white.cgColor
            layer?.cornerRadius = 7
            layer?.borderWidth = 1
            layer?.borderColor = EditorPalette.toolbarBorder.cgColor
            textColor = EditorPalette.toolbarText
        case .done:
            layer?.backgroundColor = EditorPalette.done.cgColor
            layer?.cornerRadius = 7
            textColor = .white
        }
        let font = NSFont.systemFont(ofSize: 12, weight: style == .done ? .bold : .regular)
        attributedTitle = NSAttributedString(string: title, attributes: [.foregroundColor: textColor, .font: font])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var acceptsFirstResponder: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override var isEnabled: Bool {
        didSet { alphaValue = isEnabled ? 1 : 0.4 }
    }

    override var intrinsicContentSize: NSSize {
        let size = super.intrinsicContentSize
        return NSSize(width: size.width + 20, height: max(size.height + 8, 24))
    }

    @objc private func pressed() { onPress?() }
}

/// The "Start from…" pull-down. Accepts the click that makes its window key.
final class TemplatePopUpButton: NSPopUpButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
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

/// A rounded panel with a shadow holding a row or column of controls. Clicks
/// on its background are swallowed, so they never select the zone below it.
class EditorBarView: NSView {
    private let stack = NSStackView()
    private let minHeight: CGFloat

    init(
        orientation: NSUserInterfaceLayoutOrientation, views: [NSView],
        background: NSColor, cornerRadius: CGFloat, insets: NSEdgeInsets, spacing: CGFloat, minHeight: CGFloat = 0
    ) {
        self.minHeight = minHeight
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = background.cgColor
        layer?.cornerRadius = cornerRadius
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.35
        layer?.shadowRadius = 8
        layer?.shadowOffset = CGSize(width: 0, height: -2)
        stack.orientation = orientation
        stack.alignment = orientation == .vertical ? .width : .centerY
        stack.spacing = spacing
        stack.edgeInsets = insets
        for view in views { stack.addArrangedSubview(view) }
        addSubview(stack)
        fit()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Sizes the bar to its controls; call again after the controls change.
    func fit() {
        let fitting = stack.fittingSize
        let size = NSSize(width: fitting.width, height: max(fitting.height, minHeight))
        stack.frame = NSRect(origin: .zero, size: size)
        setFrameSize(size)
    }

    override func mouseDown(with event: NSEvent) {}
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// The small bar inside the selected zone: Split across, Split down, Merge.
final class ZoneActionBar: EditorBarView {
    let acrossButton: ClosureButton
    let downButton: ClosureButton
    let mergeButton: ClosureButton

    init() {
        let across = ClosureButton(title: "Split across", style: .bar)
        let down = ClosureButton(title: "Split down", style: .bar)
        let merge = ClosureButton(title: "Merge", style: .bar)
        acrossButton = across
        downButton = down
        mergeButton = merge
        super.init(
            orientation: .vertical, views: [across, down, merge],
            background: EditorPalette.zoneBarBackground, cornerRadius: 9,
            insets: NSEdgeInsets(top: 6, left: 6, bottom: 6, right: 6), spacing: 6
        )
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func apply(_ actions: EditorActions) {
        acrossButton.isEnabled = actions.splitAcross
        downButton.isEnabled = actions.splitDown
        mergeButton.isEnabled = actions.merge
    }
}

/// The one toolbar: "Editing: <screen>", "Start from…", Cancel, Done.
final class EditorToolbarView: EditorBarView {
    let titleLabel: NSTextField
    let templateButton: TemplatePopUpButton
    let cancelButton: ClosureButton
    let doneButton: ClosureButton
    var onTemplate: ((SnapTemplate) -> Void)?
    private var targets: [ClosureTarget] = []

    init() {
        let title = NSTextField(labelWithString: "Editing")
        title.font = NSFont.boldSystemFont(ofSize: 13)
        title.textColor = EditorPalette.toolbarText
        let templates = TemplatePopUpButton(frame: .zero, pullsDown: true)
        templates.controlSize = .small
        templates.font = NSFont.systemFont(ofSize: 12)
        let cancel = ClosureButton(title: "Cancel", style: .cancel)
        let done = ClosureButton(title: "Done", style: .done)
        titleLabel = title
        templateButton = templates
        cancelButton = cancel
        doneButton = done
        super.init(
            orientation: .horizontal, views: [title, templates, cancel, done],
            background: EditorPalette.toolbarBackground, cornerRadius: 12,
            insets: NSEdgeInsets(top: 8, left: 16, bottom: 8, right: 10), spacing: 10, minHeight: 44
        )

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

    func setScreenName(_ name: String) {
        titleLabel.stringValue = "Editing: \(name)"
        fit()
    }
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
    private let hint = NSTextField(labelWithString: "Click a zone to select it. Drag a line's handle to move it. Esc cancels.")

    /// Size of a handle (the grabbable pill in the middle of a line), along
    /// and across its line; the hit area is a few points larger.
    private static let handleLength: CGFloat = 40
    private static let handleThickness: CGFloat = 14
    private static let handleSlop: CGFloat = 6

    init() {
        super.init(frame: .zero)
        addSubview(zoneBar)
        addSubview(toolbar)
        addSubview(hint)
        hint.font = NSFont.systemFont(ofSize: 13)
        hint.textColor = NSColor.white.withAlphaComponent(0.75)
        hint.sizeToFit()
        zoneBar.isHidden = true
        toolbar.isHidden = true
        hint.isHidden = true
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
    func update(state: LayoutEditorState, screenKey: String, screenName: String, showsToolbar: Bool) {
        self.state = state
        self.screenKey = screenKey
        self.showsToolbar = showsToolbar
        if showsToolbar { toolbar.setScreenName(screenName) }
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
            hint.isHidden = true
            return
        }
        // The toolbar goes first: the zone bar's place depends on where it is.
        toolbar.isHidden = !showsToolbar
        hint.isHidden = !showsToolbar
        if showsToolbar {
            let belowMenuBar = screen.visibleFrame.origin.y - screen.frame.origin.y
            toolbar.setFrameOrigin(CGPoint(x: (bounds.width - toolbar.frame.width) / 2, y: belowMenuBar + 12))
            let aboveDock = screen.visibleFrame.origin.y + screen.visibleFrame.height - screen.frame.origin.y
            hint.setFrameOrigin(CGPoint(x: bounds.width - hint.frame.width - 24, y: aboveDock - hint.frame.height - 24))
        }
        if let selection = state.selection, selection.screenKey == screenKey,
           let zone = state.zones(for: screenKey).first(where: { $0.path == selection.path }) {
            zoneBar.apply(state.actions)
            // Inside the zone near its top-left corner, below the toolbar
            // when it would cover the bar (see `ZoneBarPlacement`).
            zoneBar.setFrameOrigin(ZoneBarPlacement.origin(
                zone: local(zone.rect), barSize: zoneBar.frame.size, toolbar: showsToolbar ? toolbar.frame : nil
            ))
            zoneBar.isHidden = false
        } else {
            zoneBar.isHidden = true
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
            if selected {
                EditorPalette.selectedFill.setFill()
                path.fill()
                EditorPalette.selectedBorder.setStroke()
                path.lineWidth = 2
            } else {
                NSColor.white.withAlphaComponent(0.06).setFill()
                path.fill()
                NSColor.white.withAlphaComponent(0.45).setStroke()
                path.lineWidth = 1
                let dashes: [CGFloat] = [5, 4]
                path.setLineDash(dashes, count: dashes.count, phase: 0)
            }
            path.stroke()
            drawSizeText(of: zone, centredIn: shown)
        }

        let lines = state.lines(for: screenKey)
        for line in lines {
            let path = NSBezierPath()
            path.move(to: local(line.start))
            path.line(to: local(line.end))
            path.lineWidth = 4
            path.lineCapStyle = .round
            NSColor.white.setStroke()
            path.stroke()
        }
        for line in lines {
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
            shadow.shadowBlurRadius = 4
            shadow.shadowOffset = NSSize(width: 0, height: -1)
            shadow.set()
            let pill = NSBezierPath(roundedRect: handleRect(for: line), xRadius: 7, yRadius: 7)
            NSColor.white.setFill()
            pill.fill()
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    /// The zone's share of the usable area and, below it, the size of a
    /// window snapped to it (see `ZoneSizeText`).
    private func drawSizeText(of zone: Zone, centredIn shown: CGRect) {
        guard let screen, let text = ZoneSizeText.lines(zone: zone.rect, visibleFrame: screen.visibleFrame) else { return }
        let share = NSAttributedString(string: text.share, attributes: [
            .font: NSFont.systemFont(ofSize: 20, weight: .semibold), .foregroundColor: NSColor.white,
        ])
        let size = NSAttributedString(string: text.size, attributes: [
            .font: NSFont.systemFont(ofSize: 14), .foregroundColor: NSColor.white,
        ])
        let shareSize = share.size(), sizeSize = size.size()
        let top = shown.midY - (shareSize.height + sizeSize.height) / 2
        share.draw(at: CGPoint(x: shown.midX - shareSize.width / 2, y: top))
        size.draw(at: CGPoint(x: shown.midX - sizeSize.width / 2, y: top + shareSize.height))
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

    /// Return and Esc act; every other key equivalent is swallowed, so while
    /// the editor is open Cmd-, Cmd-Q, Cmd-W and the rest of the main menu do
    /// nothing (they would open Settings underneath and steal key focus, or
    /// quit without the editor's completion).
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        canvas.editor?.handle(EditorKey(keyCode: event.keyCode))
        return true
    }

    /// The window covers a whole screen including the menu bar; never let AppKit move it.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}
#endif
