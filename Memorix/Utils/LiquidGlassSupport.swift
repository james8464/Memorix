import SwiftUI
import AppKit

final class LiquidGlassRuntime: ObservableObject
{
    static let shared = LiquidGlassRuntime()


    @Published private(set) var isMoving: Bool = false

    private var debounceWorkItem: DispatchWorkItem?

    // processes note window moved
    func noteWindowMoved()
    {
        setMoving(true)
        debounceWorkItem?.cancel()
        let _work = DispatchWorkItem { [weak self] in self?.setMoving(false) }
        debounceWorkItem = _work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: _work)
    }


    // processes note resize start
    func noteResizeStart()
    {
        debounceWorkItem?.cancel()
        setMoving(true)
    }

    // processes note resize end
    func noteResizeEnd()
    {
        noteWindowMoved()
    }

    // sets moving
    private func setMoving(_ value: Bool)
    {
        isMoving = value
    }
}

struct WindowActivityObserver: NSViewRepresentable
{
    // creates nsview
    func makeNSView(context: Context) -> NSView { ObserverView() }

    // updates nsview
    func updateNSView(_ nsView: NSView, context: Context) { }

    private final class ObserverView: NSView
    {
        private var observers: [NSObjectProtocol] = []

        // processes view did move to window
        override func viewDidMoveToWindow()
        {
            super.viewDidMoveToWindow()
            tearDown()

            guard let _window = window else
            {
                return
            }

            let _nc = NotificationCenter.default
            observers.append(_nc.addObserver(forName: NSWindow.didMoveNotification, object: _window, queue: .main) { _ in LiquidGlassRuntime.shared.noteWindowMoved() })
            observers.append(_nc.addObserver(forName: NSWindow.willStartLiveResizeNotification, object: _window, queue: .main) { _ in LiquidGlassRuntime.shared.noteResizeStart() })
            observers.append(_nc.addObserver(forName: NSWindow.didEndLiveResizeNotification, object: _window, queue: .main) { _ in LiquidGlassRuntime.shared.noteResizeEnd() })
        }

        // cleans up instance
        deinit { tearDown() }

        // processes tear down
        private func tearDown()
        {
            let _nc = NotificationCenter.default
            observers.forEach { _nc.removeObserver($0) }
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
                                if let _tint = tint
                                {
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                        .fill(_tint.opacity(0.18))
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
    // processes liquid glass pill
    func liquidGlassPill(cornerRadius: CGFloat, fallbackMaterial: Material = .ultraThinMaterial, tint: Color? = nil) -> some View
    {
        modifier(LiquidGlassPillModifier(cornerRadius: cornerRadius, fallbackMaterial: fallbackMaterial, tint: tint))
    }
}
