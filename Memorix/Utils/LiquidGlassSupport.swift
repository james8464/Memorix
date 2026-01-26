import SwiftUI
import AppKit

final class LiquidGlassRuntime: ObservableObject
{
    static let shared = LiquidGlassRuntime()

    @Published private(set) var isMoving: Bool = false

    private var debounceWorkItem: DispatchWorkItem?

    func noteWindowMoved()
    {
        setMoving(true)
        debounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.setMoving(false) }
        debounceWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
    }

    func noteResizeStart()
    {
        debounceWorkItem?.cancel()
        setMoving(true)
    }

    func noteResizeEnd()
    {
        noteWindowMoved()
    }

    private func setMoving(_ value: Bool)
    {
        guard isMoving != value else { return }
        isMoving = value
    }
}

struct WindowActivityObserver: NSViewRepresentable
{
    func makeNSView(context: Context) -> NSView { ObserverView() }

    func updateNSView(_ nsView: NSView, context: Context) { }

    private final class ObserverView: NSView
    {
        private var observers: [NSObjectProtocol] = []

        override func viewDidMoveToWindow()
        {
            super.viewDidMoveToWindow()
            tearDown()

            guard let window else { return }

            let nc = NotificationCenter.default
            observers.append(nc.addObserver(forName: NSWindow.didMoveNotification, object: window, queue: .main) { _ in LiquidGlassRuntime.shared.noteWindowMoved() })
            observers.append(nc.addObserver(forName: NSWindow.willStartLiveResizeNotification, object: window, queue: .main) { _ in LiquidGlassRuntime.shared.noteResizeStart() })
            observers.append(nc.addObserver(forName: NSWindow.didEndLiveResizeNotification, object: window, queue: .main) { _ in LiquidGlassRuntime.shared.noteResizeEnd() })
        }

        deinit { tearDown() }

        private func tearDown()
        {
            let nc = NotificationCenter.default
            observers.forEach { nc.removeObserver($0) }
            observers.removeAll()
        }
    }
}

private struct LiquidGlassPillModifier: ViewModifier
{
    let cornerRadius: CGFloat
    let fallbackMaterial: Material
    let tint: Color?

    @ObservedObject private var runtime = LiquidGlassRuntime.shared

    func body(content: Content) -> some View
    {
        if runtime.isMoving
        {
            return AnyView(
                content.background(
                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                        .fill(fallbackMaterial)
                        .overlay(
                            Group
                            {
                                if let tint
                                {
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                        .fill(tint.opacity(0.18))
                                }
                            }
                        )
                )
            )
        }
        return AnyView(
            content.glassEffect(tint == nil ? .regular : .regular.tint(tint!), in: .rect(cornerRadius: cornerRadius))
        )
    }
}

extension View
{
    func liquidGlassPill(cornerRadius: CGFloat, fallbackMaterial: Material = .ultraThinMaterial, tint: Color? = nil) -> some View
    {
        modifier(LiquidGlassPillModifier(cornerRadius: cornerRadius, fallbackMaterial: fallbackMaterial, tint: tint))
    }
}
