import SwiftUI
import AppKit
import ObjectiveC

struct SidebarWidthConstraint: ViewModifier
{
    let minWidth: CGFloat
    let maxWidth: CGFloat
    
    func body(content: Content) -> some SwiftUI.View
    {
        content
            .background(SidebarWidthConstraintView(minWidth: minWidth, maxWidth: maxWidth))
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
    
    func splitView(_ splitView: NSSplitView, constrainMinCoordinate proposedMinimumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat
    {
        return minWidth
    }
    
    func splitView(_ splitView: NSSplitView, constrainMaxCoordinate proposedMaximumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat
    {
        return maxWidth
    }
    
    func splitView(_ splitView: NSSplitView, resizeSubviewsWithOldSize oldSize: NSSize)
    {
        if splitView.subviews.count >= 2
        {
            let _sidebarView = splitView.subviews[0]
            let _currentWidth = _sidebarView.frame.width
            
            if _currentWidth > maxWidth
            {
                splitView.setPosition(maxWidth, ofDividerAt: 0)
            }
            else if _currentWidth < minWidth
            {
                splitView.setPosition(minWidth, ofDividerAt: 0)
            }
        }
        splitView.adjustSubviews()
    }
}

private struct SidebarWidthConstraintView: NSViewRepresentable
{
    let minWidth: CGFloat
    let maxWidth: CGFloat
    
    func makeNSView(context: Context) -> NSView
    {
        let _view = NSView()
        _view.setFrameSize(.zero)
        return _view
    }
    
    func updateNSView(_ nsView: NSView, context: Context)
    {
        DispatchQueue.main.async
        {
            // find the NSSplitView that contains this view
            var _currentView: NSView? = nsView.superview
            while _currentView != nil
            {
                if let _splitView = _currentView as? NSSplitView
                {
                    // set up delegate to constrain width
                    if _splitView.delegate == nil
                    {
                        let _delegate = SplitViewDelegate(minWidth: minWidth, maxWidth: maxWidth)
                        _splitView.delegate = _delegate
                        // retain the delegate
                        objc_setAssociatedObject(_splitView, "SidebarWidthDelegate", _delegate, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
                    }
                    
                    // NSSplitView has subviews, check if we have at least 2 (sidebar and detail)
                    if _splitView.subviews.count >= 2
                    {
                        let _sidebarView = _splitView.subviews[0]
                        let _currentWidth = _sidebarView.frame.width
                        
                        // constrain width immediately
                        if _currentWidth > maxWidth
                        {
                            _splitView.setPosition(maxWidth, ofDividerAt: 0)
                        }
                        else if _currentWidth < minWidth
                        {
                            _splitView.setPosition(minWidth, ofDividerAt: 0)
                        }
                    }
                    break
                }
                _currentView = _currentView?.superview
            }
        }
    }
}

extension SwiftUI.View
{
    func constrainSidebarWidth(minWidth: CGFloat, maxWidth: CGFloat) -> some SwiftUI.View
    {
        self.modifier(SidebarWidthConstraint(minWidth: minWidth, maxWidth: maxWidth))
    }
}

struct AppSidebar: SwiftUI.View
{
    @Binding var selectedSection: HomeSection
    
    var body: some SwiftUI.View
    {
        List(selection: $selectedSection)
        {
            Section
            {
                NavigationLink(value: HomeSection.search)
                {
                    Label("Search", systemImage: "magnifyingglass")
                }
            }
            
            Section
            {
                NavigationLink(value: HomeSection.overview)
                {
                    Label("Home", systemImage: "house")
                }
            }
            
            Section
            {
                NavigationLink(value: HomeSection.allSets)
                {
                    Label("All Sets", systemImage: "tray.full")
                }

                NavigationLink(value: HomeSection.newSet)
                {
                    Label("New Set", systemImage: "sparkles")
                }

                NavigationLink(value: HomeSection.stats)
                {
                    Label("Stats", systemImage: "chart.bar")
                }
                
                NavigationLink(value: HomeSection.achievements)
                {
                    Label("Achievements", systemImage: "trophy")
                }
                
                NavigationLink(value: HomeSection.account)
                {
                    Label("Settings", systemImage: "gearshape")
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("Memorix")
        .frame(minWidth: 220, maxWidth: 300)
    }
}

