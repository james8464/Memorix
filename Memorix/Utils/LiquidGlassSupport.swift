// humanised

import SwiftUI
import AppKit

// liquid glass can flicker during window moves/resizes (even Apple's apps do this)
// so we fall back to standard materials while the window is in motion
final class LiquidGlassRuntime: ObservableObject
{
    static let shared = LiquidGlassRuntime()

    @Published private(set) var isMoving: Bool = false

    private var debounceWorkItem: DispatchWorkItem?

    func noteWindowMoved()
    {
        setMoving(true)

        debounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.setMoving(false)
        }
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
        noteWindowMoved() // end with a short debounce for stability
    }

    private func setMoving(_ value: Bool)
    {
        guard isMoving != value else { return }
        isMoving = value
    }
}

struct WindowActivityObserver: NSViewRepresentable
{
    func makeNSView(context: Context) -> NSView
    {
        ObserverView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class ObserverView: NSView
    {
        private var observers: [NSObjectProtocol] = []

        override func viewDidMoveToWindow()
        {
            super.viewDidMoveToWindow()
            tearDown()

            guard let window else { return }

            let nc = NotificationCenter.default

            observers.append(
                nc.addObserver(
                    forName: NSWindow.didMoveNotification,
                    object: window,
                    queue: .main
                )
                { _ in
                    LiquidGlassRuntime.shared.noteWindowMoved()
                }
            )

            observers.append(
                nc.addObserver(
                    forName: NSWindow.willStartLiveResizeNotification,
                    object: window,
                    queue: .main
                )
                { _ in
                    LiquidGlassRuntime.shared.noteResizeStart()
                }
            )

            observers.append(
                nc.addObserver(
                    forName: NSWindow.didEndLiveResizeNotification,
                    object: window,
                    queue: .main
                )
                { _ in
                    LiquidGlassRuntime.shared.noteResizeEnd()
                }
            )
        }

        deinit { tearDown() }

        private func tearDown()
        {
            let nc = NotificationCenter.default
            for o in observers { nc.removeObserver(o) }
            observers.removeAll()
        }
    }
}

// MARK: - Convenience surfaces

// apply glassEffect to the same view as the content, not in a background - otherwise it can obscure foreground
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
            content
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                        .fill(fallbackMaterial)
                        .overlay(
                            Group
                            {
                                if let tint
                                {
                                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                        .fill(tint.opacity(0.18))
                                }
                            }
                        )
                )
        }
        else
        {
            if let tint
            {
                content.glassEffect(.regular.tint(tint), in: .rect(cornerRadius: cornerRadius))
            }
            else
            {
                content.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
            }
        }
    }
}

extension View
{
    // applies liquid glass directly to the view, falls back to standard material during window motion
    func liquidGlassPill(
        cornerRadius: CGFloat,
        fallbackMaterial: Material = .ultraThinMaterial,
        tint: Color? = nil
    ) -> some View
    {
        self.modifier(
            LiquidGlassPillModifier(
                cornerRadius: cornerRadius,
                fallbackMaterial: fallbackMaterial,
                tint: tint
            )
        )
    }
}

