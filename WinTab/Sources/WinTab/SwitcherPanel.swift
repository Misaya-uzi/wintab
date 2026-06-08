import AppKit

final class SwitcherPanel {
    private var panel: NSPanel?
    private var itemViews: [SwitcherItemView] = []
    private(set) var windows: [WindowInfo] = []
    private(set) var selectedIndex: Int = 0

    private let itemWidth: CGFloat = 86
    private let itemHeight: CGFloat = 74
    private let itemGap: CGFloat = 4
    private let panelPadding: CGFloat = 8

    var isVisible: Bool {
        panel?.isVisible == true
    }

    var selectedWindow: WindowInfo? {
        guard windows.indices.contains(selectedIndex) else { return nil }
        return windows[selectedIndex]
    }

    func show(windows: [WindowInfo]) {
        self.windows = windows
        selectedIndex = windows.count > 1 ? 1 : 0
        buildPanelIfNeeded()
        render()
        positionPanel()
        panel?.orderFrontRegardless()
    }

    func moveSelection(by offset: Int) {
        guard !windows.isEmpty else { return }
        selectedIndex = (selectedIndex + offset + windows.count) % windows.count
        render()
    }

    func close() {
        panel?.orderOut(nil)
        windows = []
        selectedIndex = 0
    }

    private func buildPanelIfNeeded() {
        guard panel == nil else { return }
        let newPanel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 90),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        newPanel.level = .modalPanel
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = true
        newPanel.hidesOnDeactivate = false
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel = newPanel
    }

    private func render() {
        guard let panel else { return }
        itemViews.removeAll()

        let maxItems = min(windows.count, maxVisibleItems())
        let contentWidth = CGFloat(maxItems) * itemWidth + CGFloat(max(maxItems - 1, 0)) * itemGap
        let width = contentWidth + panelPadding * 2
        let height = itemHeight + panelPadding * 2
        panel.setContentSize(NSSize(width: width, height: height))

        let container = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        container.material = .menu
        container.blendingMode = .behindWindow
        container.state = .active
        container.wantsLayer = true
        container.layer?.cornerRadius = 8
        container.layer?.borderWidth = 1
        container.layer?.borderColor = NSColor.white.withAlphaComponent(0.10).cgColor

        let start = visibleWindowStart(maxItems: maxItems)
        let visible = Array(windows[start..<min(start + maxItems, windows.count)])

        for (itemOffset, window) in visible.enumerated() {
            let absoluteIndex = start + itemOffset
            let x = panelPadding + CGFloat(itemOffset) * (itemWidth + itemGap)
            let item = SwitcherItemView(window: window)
            item.frame = NSRect(x: x, y: panelPadding, width: itemWidth, height: itemHeight)
            item.isSelected = absoluteIndex == selectedIndex
            container.addSubview(item)
            itemViews.append(item)
        }

        panel.contentView = container
    }

    private func maxVisibleItems() -> Int {
        guard let screen = NSScreen.main else { return 7 }
        let usableWidth = max(screen.visibleFrame.width - 120, itemWidth + panelPadding * 2)
        let fullItemWidth = itemWidth + itemGap
        let count = Int((usableWidth + itemGap - panelPadding * 2) / fullItemWidth)
        return max(1, min(count, 11))
    }

    private func visibleWindowStart(maxItems: Int) -> Int {
        guard windows.count > maxItems else { return 0 }
        let half = maxItems / 2
        let proposed = selectedIndex - half
        return min(max(proposed, 0), windows.count - maxItems)
    }

    private func positionPanel() {
        guard let panel, let screen = NSScreen.main else { return }
        let frame = panel.frame
        let screenFrame = screen.visibleFrame
        let origin = NSPoint(
            x: screenFrame.midX - frame.width / 2,
            y: screenFrame.midY - frame.height / 2
        )
        panel.setFrameOrigin(origin)
    }
}

final class SwitcherItemView: NSView {
    private let iconView = NSImageView()
    private let appLabel = NSTextField(labelWithString: "")

    var isSelected: Bool = false {
        didSet {
            needsDisplay = true
            appLabel.textColor = isSelected ? .white : .labelColor
        }
    }

    init(window: WindowInfo) {
        super.init(frame: .zero)
        wantsLayer = true

        iconView.image = window.icon
        iconView.imageScaling = .scaleProportionallyUpOrDown
        addSubview(iconView)

        appLabel.stringValue = window.appName
        appLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        appLabel.alignment = .center
        appLabel.lineBreakMode = .byTruncatingTail
        addSubview(appLabel)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        iconView.frame = NSRect(x: bounds.midX - 22, y: 25, width: 44, height: 44)
        appLabel.frame = NSRect(x: 5, y: 5, width: bounds.width - 10, height: 16)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        if isSelected {
            let capsule = NSBezierPath(
                roundedRect: NSRect(x: bounds.midX - 30, y: 20, width: 60, height: 54),
                xRadius: 9,
                yRadius: 9
            )
            NSColor.controlAccentColor.withAlphaComponent(0.18).setFill()
            capsule.fill()

            let underline = NSBezierPath(
                roundedRect: NSRect(x: bounds.midX - 17, y: 1, width: 34, height: 3),
                xRadius: 1.5,
                yRadius: 1.5
            )
            NSColor.controlAccentColor.setFill()
            underline.fill()
            return
        }
    }
}
