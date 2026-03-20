import SwiftUI
import AppKit
import ObjectiveC

struct SidebarWidthConstraint: ViewModifier
{
    let minWidth: CGFloat
    let maxWidth: CGFloat
    
    func body(content: Content) -> some SwiftUI.View
    {
        content.background(SidebarWidthConstraintView(minWidth: minWidth, maxWidth: maxWidth))
    }
}


private class SplitViewDelegate: NSObject, NSSplitViewDelegate
{
    let minWidth: CGFloat
    let maxWidth: CGFloat
    
    init(minWidth: CGFloat, maxWidth: CGFloat)
    {
        self.minWidth = minWidth
        self.maxWidth = maxWidth
    }
    
    func splitView(_ splitView: NSSplitView, constrainMinCoordinate proposedMinimumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat { minWidth }
    
    func splitView(_ splitView: NSSplitView, constrainMaxCoordinate proposedMaximumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat { maxWidth }
    
    func splitView(_ splitView: NSSplitView, resizeSubviewsWithOldSize oldSize: NSSize)
    {
        guard splitView.subviews.count >= 2 else { splitView.adjustSubviews(); return }

        let _sidebarView = splitView.subviews[0]
        let _currentWidth = _sidebarView.frame.width
        if _currentWidth > maxWidth { splitView.setPosition(maxWidth, ofDividerAt: 0) }
        else if _currentWidth < minWidth { splitView.setPosition(minWidth, ofDividerAt: 0) }

        splitView.adjustSubviews()
    }
}


private struct SidebarWidthConstraintView: NSViewRepresentable
{
    let minWidth: CGFloat
    let maxWidth: CGFloat
    
    func makeNSView(context: Context) -> NSView
    {
        let _view = NSView(); _view.setFrameSize(.zero); return _view
    }
    
    func updateNSView(_ nsView: NSView, context: Context)
    {
        DispatchQueue.main.async
        {
            var _currentView: NSView? = nsView.superview
            while let view = _currentView
            {
                if let _splitView = view as? NSSplitView
                {
                    if _splitView.delegate == nil
                    {
                        let _delegate = SplitViewDelegate(minWidth: minWidth, maxWidth: maxWidth)
                        _splitView.delegate = _delegate
                        objc_setAssociatedObject(_splitView, "SidebarWidthDelegate", _delegate, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
                    }

                    if _splitView.subviews.count >= 2
                    {
                        let _sidebarView = _splitView.subviews[0]
                        let _currentWidth = _sidebarView.frame.width
                        if _currentWidth > maxWidth { _splitView.setPosition(maxWidth, ofDividerAt: 0) }
                        else if _currentWidth < minWidth { _splitView.setPosition(minWidth, ofDividerAt: 0) }
                    }
                    break
                }
                _currentView = view.superview
            }
        }
    }
}

extension SwiftUI.View
{
    func constrainSidebarWidth(minWidth: CGFloat, maxWidth: CGFloat) -> some SwiftUI.View
    {
        modifier(SidebarWidthConstraint(minWidth: minWidth, maxWidth: maxWidth))
    }
}

struct AppSidebar: SwiftUI.View //OBJECTIVE FS-2.1
{
    @Binding var selectedSection: HomeSection
    @AppStorage("showTemporaryLLMDeleteButton") private var _showTemporaryLLMDeleteButton: Bool = false
    @AppStorage("showTemporaryStreakReminderButton") private var _showTemporaryStreakReminderButton: Bool = false
    @AppStorage("showTemporaryDataSeederButtons") private var _showTemporaryDataSeederButtons: Bool = true
    
    var body: some SwiftUI.View
    {
        List(selection: $selectedSection)
        {
            Section
            {
                NavigationLink(value: HomeSection.search) { Label("Search", systemImage: "magnifyingglass") }
            }

            Section
            {
                NavigationLink(value: HomeSection.overview) { Label("Home", systemImage: "house") }
            }

            Section
            {
                NavigationLink(value: HomeSection.allSets) { Label("All Sets", systemImage: "tray.full") }
                NavigationLink(value: HomeSection.newSet) { Label("New Set", systemImage: "sparkles") }
                NavigationLink(value: HomeSection.stats) { Label("Stats", systemImage: "chart.bar") }
                NavigationLink(value: HomeSection.achievements) { Label("Achievements", systemImage: "trophy") }
                NavigationLink(value: HomeSection.account) { Label("Settings", systemImage: "gearshape") }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("Memorix")
        .frame(minWidth: 220, maxWidth: 300)
        .safeAreaInset(edge: .bottom)
        {
            if _showTemporaryDataSeederButtons || _showTemporaryStreakReminderButton || _showTemporaryLLMDeleteButton
            {
                TemporaryDataSeederFooterView()
                    .padding(.horizontal, 10)
                    .padding(.bottom, 10)
            }
        }
    }
}
