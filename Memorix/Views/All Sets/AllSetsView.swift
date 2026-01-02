// humanised

import SwiftUI
import UniformTypeIdentifiers
import AppKit

enum Node: Identifiable, Hashable
{
    case folder(Folder)
    case set(FlashcardSet)

    var id: UUID
    {
        switch self
        {
        case .folder(let _f):
            return _f.id
        case .set(let _s):
            return _s.id
        }
    }

    var name: String
    {
        switch self
        {
        case .folder(let _f):
            return _f.name
        case .set(let _s):
            return _s.name
        }
    }

    var children: [Node]
    {
        switch self
        {
        case .folder(let _f):
            return _f.children
        case .set:
            return []
        }
    }

    var isFolder: Bool
    {
        if case .folder = self
        {
            return true
        }
        else
        {
            return false
        }
    }
}

struct Folder: Identifiable, Hashable
{
    let id: UUID
    var name: String
    var children: [Node]

    init(id: UUID = UUID(), name: String, children: [Node] = [])
    {
        self.id = id
        self.name = name
        self.children = children
    }
}

struct FlashcardSet: Identifiable, Hashable
{
    let id: UUID
    var name: String

    init(id: UUID = UUID(), name: String)
    {
        self.id = id
        self.name = name
    }
}

// column browser view

struct AllSetsView: View
{
    @State private var roots: [Node] = []

    // tracks a path of selected nodes for each column
    @State private var selectionPath: [Node] = []
    
    // width of each column, adjustable by user
    @State private var columnWidth: CGFloat = 260

    @State private var navObserver: Any? = nil

    private var sessionUsername: String?
    {
        UserSession.currentUsername
    }

    private var usernameForTitle: String
    {
        sessionUsername ?? ""
    }

    var body: some View
    {
        NavigationStack
        {
            ZStack(alignment: .topLeading)
            {
                VStack(spacing: 16)
                {
                    AppSearchBar(username: sessionUsername)
                    { _hit in
                        selectSearchHit(_hit)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 24)
                    .padding(.horizontal, 16)
                    .zIndex(1000)

                    // middle: columns + detail
                    HStack(spacing: 16)
                    {
                        ColumnBrowser(
                            roots: $roots,
                            selectionPath: $selectionPath,
                            columnWidth: $columnWidth,
                            sessionUsername: usernameForTitle
                        )
                        DetailPane(selectionPath: selectionPath)
                            .frame(minWidth: 260)
                    }
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                    // bottom toolbar row for actions
                    BottomToolbar(sessionUsername: sessionUsername, selectionPath: selectionPath)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
            }
            .ignoresSafeArea(.container, edges: .top)
            .navigationTitle("All Sets")
            .onAppear
            {
                loadUserRoot()
                if let _hit = SearchNavigationCoordinator.shared.pendingHit
                {
                    selectSearchHit(_hit)
                    SearchNavigationCoordinator.shared.pendingHit = nil
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .allSetsDataDidChange))
            { _ in
                // preserve current selection path before reloading
                let _preservedPath = selectionPath
                loadUserRoot()
                // try to restore the preserved path
                restoreSelectionPath(_preservedPath)
            }
            .onReceive(NotificationCenter.default.publisher(for: .navigateToAllSetsRequested))
            { _notification in
                if let _hit = _notification.object as? SearchHit
                {
                    selectSearchHit(_hit)
                }
            }
        }
    }

    // loads the current user's root folder and initialises the browser state
    private func loadUserRoot()
    {
        guard let _username = sessionUsername
        else
        {
            roots = []
            return
        }
        let _fm = FileManager.default
        // resolve Application Support directory for the app
        var _appSupport: URL? = nil
        do
        {
            _appSupport = try _fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        }
        catch
        {
        }
        guard let _appSupport = _appSupport
        else
        {
            roots = []
            return
        }
        // build: Application Support/appData/<username>
        let _base = _appSupport.appendingPathComponent("appData", isDirectory: true).appendingPathComponent(_username, isDirectory: true)
        // create the directory if missing (simple, no heavy error handling)
        do
        {
            try _fm.createDirectory(at: _base, withIntermediateDirectories: true)
        }
        catch
        {
        }
        // load directory contents recursively into Node models
        roots = [loadFolder(at: _base)]
        // ensure root is always selected by default
        if let _root = roots.first, selectionPath.isEmpty
        {
            selectionPath = [_root]
        }
    }
    
    // tries to restore a previously selected path after data reload
    private func restoreSelectionPath(_ preservedPath: [Node])
    {
        guard !preservedPath.isEmpty, !roots.isEmpty else
        {
            // if no preserved path or no roots, set to root
            if let _root = roots.first
            {
                selectionPath = [_root]
            }
            return
        }
        
        // start from root
        var _restoredPath: [Node] = []
        guard let _root = roots.first else { return }
        
        // verify first item matches root (should always be the user folder)
        if preservedPath.first?.name == _root.name
        {
            _restoredPath.append(_root)
        }
        else
        {
            // root doesn't match, just use root
            selectionPath = [_root]
            return
        }
        
        // try to restore each subsequent item in the path
        var _currentNode = _root
        let _preservedItems = Array(preservedPath.dropFirst())
        for (_index, _preservedNode) in _preservedItems.enumerated()
        {
            // find matching child in current node's children
            let _children = _currentNode.children
            
            // first try exact match by ID or name
            if let _matchingChild = _children.first(where: { $0.id == _preservedNode.id || $0.name == _preservedNode.name })
            {
                _restoredPath.append(_matchingChild)
                _currentNode = _matchingChild
            }
            else
            {
                // if it's a set and we can't find it, it might have been renamed
                if !_preservedNode.isFolder
                {
                    let _setsInFolder = _children.filter { !$0.isFolder }
                    if _setsInFolder.count == 1
                    {
                        // only one set in folder, likely the renamed one
                        _restoredPath.append(_setsInFolder[0])
                        _currentNode = _setsInFolder[0]
                    }
                    else if _setsInFolder.count > 1
                    {
                        // multiple sets - can't reliably determine which one was renamed
                        // but if this is the last item in preserved path, try to keep selection
                        // by using the first set (better than losing selection entirely)
                        let _isLastItem = _index == _preservedItems.count - 1
                        if _isLastItem
                        {
                            // it's the selected item, try to preserve selection by using first set
                            // (in practice, if user renamed a set, it's likely the only one or first one)
                            _restoredPath.append(_setsInFolder[0])
                            _currentNode = _setsInFolder[0]
                        }
                        else
                        {
                            // not the last item, can't determine which one - stop here
                            break
                        }
                    }
                    else
                    {
                        // no sets in folder - set was probably deleted, stop here
                        break
                    }
                }
                else
                {
                    // it's a folder and we can't find it - stop here
                    break
                }
            }
        }
        
        selectionPath = _restoredPath
    }

    // loads a folder recursively from disk into a node tree
    private func loadFolder(at url: URL) -> Node
    {
        let _fm = FileManager.default
        let _name = url.lastPathComponent
        var _children: [Node] = []
        var _items: [URL]? = nil
        do
        {
            _items = try _fm.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
        }
        catch
        {
        }
        if let _items = _items
        {
            for _item in _items
            {
                var _isDir = false
                do
                {
                    if let _dirValue = try _item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory
                    {
                        _isDir = _dirValue
                    }
                }
                catch
                {
                    // if directory check fails, assume it's not a directory
                }
                if _isDir
                {
                    _children.append(loadFolder(at: _item))
                }
                else
                {
                    // skip userSettings.json file
                    if _item.lastPathComponent != "userSettings.json"
                    {
                        _children.append(.set(FlashcardSet(name: _item.deletingPathExtension().lastPathComponent)))
                    }
                }
            }
        }
        return .folder(Folder(name: _name, children: _children.sorted
        {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }))
    }
    
    // selects a search result and navigates to it in the column browser
    private func selectSearchHit(_ hit: SearchHit)
    {
        guard let _username = sessionUsername else
        {
            return
        }
        DispatchQueue.global(qos: .userInitiated).async
        {
            do
            {
                let _idx = try SearchIndex(username: _username)
                let _segments = try _idx.pathForNode(id: hit.id)
                DispatchQueue.main.async
                {
                    navigateToPath(_segments)
                }
            }
            catch
            {
                // optionally handle error
            }
        }
    }

    // navigates to a sequence of path segments in the column browser
    private func navigateToPath(_ segments: [(type: String, name: String)])
    {
        guard !roots.isEmpty else
        {
            return
        }
        var _newPath: [Node] = []
        let _rootNode = roots[0]
        if let _first = segments.first, _rootNode.name == _first.name
        {
            _newPath.append(_rootNode)
        }
        else
        {
            _newPath.append(_rootNode)
        }
        var _currentNode = _newPath[0]
        for _seg in segments.dropFirst()
        {
            let _children = _currentNode.children
            if _seg.type == "folder"
            {
                if let _next = _children.first(where:
                { _node in
                    if case .folder(let _f) = _node
                    {
                        return _f.name == _seg.name
                    }
                    else
                    {
                        return false
                    }
                })
                {
                    _newPath.append(_next)
                    _currentNode = _next
                }
                else
                {
                    break
                }
            }
            else
            {
                if let _next = _children.first(where:
                { _node in
                    if case .set(let _s) = _node
                    {
                        return _s.name == _seg.name
                    }
                    else
                    {
                        return false
                    }
                })
                {
                    _newPath.append(_next)
                    _currentNode = _next
                }
                else
                {
                    break
                }
            }
        }
        selectionPath = _newPath
    }
}

// column browser implementation

fileprivate struct ColumnBrowser: View
{
    @Binding var roots: [Node]
    @Binding var selectionPath: [Node]
    @Binding var columnWidth: CGFloat
    let sessionUsername: String

    private var rootTitle: String
    {
        sessionUsername
    }

    var body: some View
    {
        ScrollViewReader
        { _proxy in
            ScrollView(.horizontal)
            {
                HStack(spacing: 12)
                {
                    // root column
                    ColumnWithResizer(
                        title: rootTitle,
                        nodes: roots,
                        selection: bindingForIndex(0),
                        columnWidth: $columnWidth,
                        selectionPath: selectionPath
                    )
                        .id("col-0")
                    // child columns for each folder in the selection path
                    // only create columns for folders (sets don't have children to show)
                    ForEach(Array(selectionPath.enumerated()), id: \.element.id)
                    { _index, _node in
                        // only show column if this node is a folder (has children to display)
                        if _node.isFolder
                        {
                            let _children = _node.children
                            ColumnWithResizer(
                                title: _node.name,
                                nodes: _children,
                                selection: bindingForIndex(_index + 1),
                                columnWidth: $columnWidth,
                                selectionPath: selectionPath
                            )
                                .id("col-\(_index + 1)")
                        }
                    }
                }
            }
            .padding(.top, 8)
            .padding(.horizontal, 8)
            .padding(.bottom, 64)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .fill(.ultraThinMaterial)
                    .shadow(
                        color: AppColors.textShadowColor,
                        radius: 24,
                        x: 0,
                        y: 12
                    )
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
            .overlay(alignment: .bottom)
            {
                VStack(spacing: 0)
                {
                    Rectangle()
                        .fill(AppColors.dividerColor)
                        .frame(height: 1)
                    PathBar(
                        selectionPath: selectionPath,
                        onPathItemTapped:
                        { _index in
                            // navigate to the tapped path item by truncating selectionPath
                            selectionPath = Array(selectionPath.prefix(_index + 1))
                        }
                    )
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                }
            }
            .onChange(of: selectionPath)
            { _, _path in
                // calculate which column to scroll to
                // col-0 is root, then each folder in path gets a column
                // find the index of the last folder in the path
                let _lastFolderIndex = _path.lastIndex(where: { $0.isFolder }) ?? -1
                // column ID is index + 1 (since col-0 is root)
                // if no folder found, scroll to root (col-0)
                let _targetColumn = _lastFolderIndex >= 0 ? _lastFolderIndex + 1 : 0
                // use a small delay to ensure the column is rendered before scrolling
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05)
                {
                    withAnimation(.easeOut(duration: 0.2))
                    {
                        _proxy.scrollTo("col-\(_targetColumn)", anchor: .trailing)
                    }
                }
            }
            .onAppear
            {
                // calculate which column to scroll to
                let _lastFolderIndex = selectionPath.lastIndex(where: { $0.isFolder }) ?? -1
                let _targetColumn = _lastFolderIndex >= 0 ? _lastFolderIndex + 1 : 0
                // use a small delay to ensure the column is rendered before scrolling
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05)
                {
                    withAnimation(.easeOut(duration: 0.2))
                    {
                        _proxy.scrollTo("col-\(_targetColumn)", anchor: .trailing)
                    }
                }
            }
        }
    }

    // builds a selection binding for the given column index
    private func bindingForIndex(_ index: Int) -> Binding<Node?>
    {
        Binding<Node?>(
            get:
            {
                // column 0 reflects the first selected item (if any)
                if index == 0
                {
                    return selectionPath.first
                }
                // for columns beyond 0, ensure the index exists in the path
                let _pathIndex = index
                if _pathIndex >= 0 && _pathIndex < selectionPath.count
                {
                    return selectionPath[_pathIndex]
                }
                return nil
            },
            set:
            { _newValue in
                if index == 0
                {
                    // reset path to just the new root selection or clear it
                    if let _newValue
                    {
                        selectionPath = [_newValue]
                    }
                    else
                    {
                        selectionPath = []
                    }
                    return
                }

                if let _newValue
                {
                    // only append if it's a folder (sets don't create new columns)
                    if _newValue.isFolder
                    {
                        // for folders: append if at the end, or replace and truncate if in the middle
                        if selectionPath.count == index
                        {
                            // at the end, append to create new column
                            selectionPath.append(_newValue)
                        }
                        else if index >= 0 && index < selectionPath.count
                        {
                            // in the middle, replace and truncate deeper selections
                            selectionPath[index] = _newValue
                            if selectionPath.count > index + 1
                            {
                                selectionPath = Array(selectionPath.prefix(index + 1))
                            }
                        }
                    }
                    else
                    {
                        // for sets: append to path but don't create new column (columns only created for folders)
                        // keep all folder columns open, just update the selection
                        if !selectionPath.isEmpty
                        {
                            // check if last item is already a set - if so, replace it
                            // otherwise, append the set (this keeps folder columns open)
                            if let _last = selectionPath.last, !_last.isFolder
                            {
                                // last item is a set, replace it
                                selectionPath[selectionPath.count - 1] = _newValue
                            }
                            else
                            {
                                // last item is a folder, append the set (keeps folder columns visible)
                                selectionPath.append(_newValue)
                            }
                        }
                        else
                        {
                            // if path is empty (shouldn't happen), just set it
                            selectionPath = [_newValue]
                        }
                    }
                }
            }
        )
    }
}

fileprivate struct ColumnWithResizer: View
{
    let title: String
    let nodes: [Node]
    @Binding var selection: Node?
    @Binding var columnWidth: CGFloat
    let selectionPath: [Node]

    var body: some View
    {
        HStack(spacing: 0)
        {
            ColumnList(title: title, nodes: nodes, selection: $selection, selectionPath: selectionPath)
                .frame(width: columnWidth)
            // resizer grabber
            Rectangle()
                .fill(.clear)
                .frame(width: 8)
                .overlay(
                    ZStack
                    {
                        Rectangle()
                            .fill(Color.white.opacity(0.08))
                            .frame(width: 1)
                        Capsule()
                            .fill(Color.white.opacity(0.15))
                            .frame(width: 3)
                    }
                )
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged
                        { _value in
                            let _newWidth = max(180, min(400, columnWidth + _value.translation.width))
                            columnWidth = _newWidth
                        }
                )
                .accessibilityLabel("Resize column")
        }
    }
}

fileprivate struct ColumnList: View
{
    let title: String
    let nodes: [Node]
    @Binding var selection: Node?
    let selectionPath: [Node]

    var body: some View
    {
        VStack(spacing: 0)
        {
            HStack
            {
                Text(title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .overlay(
                Rectangle()
                    .fill(AppColors.dividerColor)
                    .frame(height: 1)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            )

            List
            {
                ForEach(nodes)
                { _node in
                    ColumnRow(node: _node, selection: $selection, selectionPath: selectionPath)
                }
            }
            .scrollContentBackground(.hidden)
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listStyle(.plain)
        }
        .padding(.vertical, 8)
        .background(AppColors.cardBackground.opacity(0.3))
    }
}

fileprivate struct ColumnRow: View
{
    let node: Node
    @Binding var selection: Node?
    let selectionPath: [Node]
    @State private var showDeleteConfirm: Bool = false

    var body: some View
    {
        let _isFolder = node.isFolder
        let _isSelected = (selection == node)
        HStack
        {
            Image(systemName: _isFolder ? "folder" : "rectangle.stack")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(AppColors.primaryText.opacity(_isSelected ? 1.0 : 0.9))
                .frame(width: 16)
            Text(node.name)
                .font(.body)
                .foregroundStyle(AppColors.primaryText.opacity(_isSelected ? 1.0 : 0.95))
                .lineLimit(1)
            
            // show lock icon if item is locked
            if let _username = UserSession.currentUsername,
               ItemLockManager.isLocked(itemType: _isFolder ? "folder" : "set", itemName: node.name, username: _username)
            {
                Image(systemName: "lock.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppColors.textOpacity70)
            }
            
            Spacer()
            if _isFolder
            {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppColors.textOpacity60)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture
        {
            selection = node
        }
        .onDrag
        {
            DragDropSupport.itemProvider(for: node)
        }
        .onDrop(of: [UTType.plainText], isTargeted: nil)
        { _providers in
            if case .folder(let _f) = node
            {
                return DragDropSupport.handleDrop(providers: _providers, destinationFolderName: _f.name)
            }
            return false
        }
        .contextMenu
        {
            contextMenu(isFolder: _isFolder)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 8)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .fill(Color.white.opacity(_isSelected ? 0.12 : 0.0))
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .stroke(Color.white.opacity(_isSelected ? 0.20 : 0.0), lineWidth: 1)
        )
        .animation(.easeOut(duration: 0.15), value: _isSelected)
        .accessibilityAddTraits(_isSelected ? .isSelected : [])
        .confirmationDialog(
            nodeTitleForDelete(),
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        )
        {
            Button("Delete", role: .destructive)
            {
                // password check is already done in the button that triggers showDeleteConfirm
                AllSetsActions.delete(node, selectionPath: selectionPath, skipPasswordCheck: true)
            }
            Button("Cancel", role: .cancel) {}
        } message:
        {
            Text("This action cannot be undone.")
        }
    }

    // builds the context menu for the row depending on whether it is a folder
    @ViewBuilder
    private func contextMenu(isFolder: Bool) -> some View
    {
        Button(action: { AllSetsActions.open(node, selection: $selection) })
        {
            Label("Open", systemImage: "arrow.right.circle")
        }
        Button(action: { AllSetsActions.copy(node) })
        {
            Label("Copy", systemImage: "doc.on.doc")
        }
        Button(action: { AllSetsActions.paste(into: node) })
        {
            Label("Paste", systemImage: "doc.on.clipboard")
        }
        if isFolder
        {
            Divider()
            Button(action: { AllSetsActions.newFolder(in: node) })
            {
                Label("New Folder", systemImage: "folder.badge.plus")
            }
            Button(action: { AllSetsActions.newFlashcardSet(in: node) })
            {
                Label("New Flashcard Set", systemImage: "doc.text.fill")
            }
        }
        Divider()
        Button(action: {
            guard let username = UserSession.currentUsername else { return }
            let itemType = isFolder ? "folder" : "set"
            let itemName = node.name
            AllSetsActions.requireUnlockIfLocked(itemType: itemType, itemName: itemName, username: username)
            {
                AllSetsActions.rename(node)
            }
        })
        {
            Label("Rename…", systemImage: "pencil")
        }
        Button(action: {
            guard let username = UserSession.currentUsername else { return }
            let itemType = isFolder ? "folder" : "set"
            let itemName = node.name
            AllSetsActions.requireUnlockIfLocked(itemType: itemType, itemName: itemName, username: username)
            {
                AllSetsActions.duplicate(node)
            }
        })
        {
            Label("Duplicate", systemImage: "plus.square.on.square")
        }
        if !isFolder {
            Button(action: {
                guard let username = UserSession.currentUsername else { return }
                AllSetsActions.requireUnlockIfLocked(itemType: "set", itemName: node.name, username: username)
                {
                    AllSetsActions.combine(node)
                }
            })
            {
                Label("Combine", systemImage: "square.stack.3d.up")
            }
        }
        Divider()
        Button(role: .destructive, action: {
            guard let username = UserSession.currentUsername else { return }
            let itemType = isFolder ? "folder" : "set"
            let itemName = node.name
            AllSetsActions.requireUnlockIfLocked(itemType: itemType, itemName: itemName, username: username)
            {
                showDeleteConfirm = true
            }
        })
        {
            Label("Delete", systemImage: "trash")
        }
    }

    // returns the appropriate delete title for the selected node
    private func nodeTitleForDelete() -> String
    {
        switch node
        {
        case .folder(let f):
            // Truncate long names to keep title on single line (HIG requirement)
            let truncatedName = f.name.count > 30 ? String(f.name.prefix(27)) + "..." : f.name
            return "Delete folder '\(truncatedName)'?"
        case .set(let s):
            // Truncate long names to keep title on single line (HIG requirement)
            let truncatedName = s.name.count > 30 ? String(s.name.prefix(27)) + "..." : s.name
            return "Delete set '\(truncatedName)'?"
        }
    }
}

// detail pane

fileprivate struct DetailPane: View
{
    let selectionPath: [Node]

    var body: some View
    {
        let _selected = selectionPath.last

        Group
        {
            if let _selected
            {
                switch _selected
                {
                case .folder(let _folder):
                    VStack(alignment: .leading, spacing: 8)
                    {
                        Label(_folder.name, systemImage: "folder")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(AppColors.primaryText)
                        Text("This folder has \(_folder.children.count) item\(_folder.children.count == 1 ? "" : "s").")
                            .foregroundStyle(AppColors.textOpacity70)
                        Spacer()
                    }
                    .padding()
                case .set(let _set):
                    SetDetailView(set: _set, selectionPath: selectionPath)
                        .padding()
                }
            }
            else
            {
                VStack(spacing: 8)
                {
                    Image(systemName: "rectangle.split.3x1")
                        .font(.system(size: 36))
                        .foregroundStyle(AppColors.textOpacity75)
                    Text("Browse your folders and sets")
                        .font(.headline)
                        .foregroundStyle(AppColors.primaryText)
                    Text("Select an item to see details here.")
                        .foregroundStyle(AppColors.textOpacity75)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(4)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
                .shadow(color: AppColors.textShadowColor, radius: 24, x: 0, y: 16)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
}

fileprivate struct PathBar: View
{
    let selectionPath: [Node]
    let onPathItemTapped: ((Int) -> Void)?

    init(selectionPath: [Node], onPathItemTapped: ((Int) -> Void)? = nil)
    {
        self.selectionPath = selectionPath
        self.onPathItemTapped = onPathItemTapped
    }

    var body: some View
    {
        ScrollView(.horizontal, showsIndicators: false)
        {
            HStack(spacing: 8)
            {
                if selectionPath.isEmpty
                {
                    Label("No selection", systemImage: "rectangle.split.3x1")
                        .foregroundStyle(AppColors.textOpacity80)
                }
                else
                {
                    ForEach(Array(selectionPath.enumerated()), id: \.element.id)
                    { _index, _node in
                        Button(action:
                        {
                            if let _onTap = onPathItemTapped
                            {
                                _onTap(_index)
                            }
                        })
                        {
                        HStack(spacing: 6)
                        {
                            Image(systemName: _node.isFolder ? "folder" : "rectangle.stack")
                                    .font(.system(size: 12, weight: .medium))
                            Text(_node.name)
                                .font(.subheadline.weight(.semibold))
                        }
                            .foregroundStyle(
                                _index == selectionPath.count - 1 ?
                                AppColors.primaryText :
                                AppColors.textOpacity80
                            )
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(
                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                                    .fill(
                                        _index == selectionPath.count - 1 ?
                                        AppColors.selectionBackground.opacity(0.5) :
                                        Color.clear
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        
                        if _index < selectionPath.count - 1
                        {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(AppColors.textOpacity50)
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .fill(.ultraThinMaterial)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
}

fileprivate struct BottomToolbar: View
{
    let sessionUsername: String?
    let selectionPath: [Node]
    @State private var hoveredButton: String? = nil
    
    // group actions logically per HIG
    private let sharingActions: [String] = ["square.and.arrow.up", "arrow.down.circle"]
    private let securityAction: String = "lock"

    var body: some View
    {
        HStack(spacing: 0)
        {
            // creation actions group (left side)
            HStack(spacing: 8)
            {
                toolbarTextButton(
                    title: "New Folder",
                    systemImage: "folder.badge.plus"
                )
                {
                    if let _folderNode = destinationFolderNode()
                    {
                        AllSetsActions.newFolder(in: _folderNode)
                    }
                }
                
                toolbarTextButton(
                    title: "New Set",
                    systemImage: "doc.text.fill"
                )
                {
                    if let _folderNode = destinationFolderNode()
                    {
                        AllSetsActions.newFlashcardSet(in: _folderNode)
                    }
                }
            }
            .padding(.leading, 12)
            
            Spacer()
            
            // item actions group (right side)
            HStack(spacing: 0)
            {
                // sharing/output actions group
                HStack(spacing: 0)
                {
                    ForEach(Array(sharingActions.enumerated()), id: \.element)
                    { _index, _symbol in
                        toolbarIconButton(symbol: _symbol)
                    }
                }
                
                // divider before security action
                Rectangle()
                    .fill(AppColors.dividerColor)
                    .frame(width: 0.5, height: 20)
                    .padding(.horizontal, 6)
                
                // security action (separate grouping)
                toolbarIconButton(symbol: securityAction)
            }
            .padding(.trailing, 12)
        }
        .frame(height: 44)
        .background(
            // Subtle background with top border divider
            VStack(spacing: 0)
            {
                // Top divider line
                Rectangle()
                    .fill(AppColors.dividerColor)
                    .frame(height: 0.5)
                
                // Subtle background
                Rectangle()
                    .fill(AppColors.background)
            }
        )
    }
    
    // gets the selected set from the selection path
    private var selectedSet: FlashcardSet?
    {
        guard let _lastNode = selectionPath.last else
        {
            return nil
        }
        if case .set(let _set) = _lastNode
        {
            return _set
        }
        return nil
    }
    
    // gets the selected node (set or folder)
    private var selectedNode: Node?
    {
        return selectionPath.last
    }
    
    @State private var selectedSymbol: String? = nil
    
    // handles action for a toolbar button symbol
    private func handleAction(for symbol: String)
    {
        // check if no item is selected
        guard let _lastNode = selectionPath.last else
        {
            showNoSelectionMessage(for: symbol)
            return
        }
        
        switch symbol
        {
        case "square.and.arrow.up":
            // share - only works for sets
            if selectedSet != nil
            {
                selectedSymbol = symbol
            }
            else
            {
                showNoSelectionMessage(for: symbol)
            }
        case "arrow.down.circle":
            // export - only works for sets
            if let _set = selectedSet
            {
                guard let _username = sessionUsername else
                {
                    return
                }
                AllSetsActions.requireUnlockIfLocked(itemType: "set", itemName: _set.name, username: _username)
                {
                    AllSetsActions.exportSet(_set.name, username: sessionUsername)
                }
            }
            else
            {
                showNoSelectionMessage(for: symbol)
            }
        case "lock":
            // lock/Unlock - works for both sets and folders
            if case .set(let _set) = _lastNode
            {
                AllSetsActions.promptLockUnlock(itemType: "set", itemName: _set.name, username: sessionUsername)
            }
            else if case .folder(let _folder) = _lastNode
            {
                AllSetsActions.promptLockUnlock(itemType: "folder", itemName: _folder.name, username: sessionUsername)
            }
        default:
            break
        }
    }
    
    // shows an appropriate message when user tries to use an action without selecting an item
    private func showNoSelectionMessage(for symbol: String)
    {
        Sound.error()
        
        let _message: String
        
        switch symbol
        {
        case "square.and.arrow.up":
            _message = "Please select a flashcard set to share."
        case "arrow.down.circle":
            _message = "Please select a flashcard set to export."
        case "lock":
            _message = "Please select a folder or flashcard set to lock."
        default:
            _message = "Please select an item first."
        }
        
        let _alert = NSAlert()
        _alert.alertStyle = .informational
        _alert.messageText = "No Item Selected"
        _alert.informativeText = _message
        _alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        _ = _alert.runModal()
    }

    // determines the destination folder for new items based on selection
    private func destinationFolderNode() -> Node?
    {
        // prefer the last selected folder; if a set is selected, use its parent folder
        if let _last = selectionPath.last
        {
            switch _last
            {
            case .folder:
                return _last
            case .set:
                if let _parent = selectionPath.dropLast().last
                {
                    if case .folder = _parent
                    {
                        return _parent
                    }
                }
            }
        }
        // fall back to the user's root folder if available
        if let _username = sessionUsername
        {
            return .folder(Folder(name: _username))
        }
        return nil
    }

    // builds a toolbar button with text and an icon (for creation actions)
    // Button style with press state for toolbar text buttons
    private struct ToolbarTextButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
                .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
        }
    }
    
    @ViewBuilder
    private func toolbarTextButton(title: String, systemImage: String, action: @escaping () -> Void) -> some View
    {
        let _isHovered = hoveredButton == title
        
        Button(action: action)
        {
            HStack(spacing: 6)
            {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .medium))
                Text(title)
                    .font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(AppColors.primaryText)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .fill(_isHovered ? AppColors.cardBackgroundMedium : Color.clear)
            )
        }
        .buttonStyle(ToolbarTextButtonStyle())
        .onHover
        { _isHovering in
            withAnimation(.easeInOut(duration: 0.15))
            {
                hoveredButton = _isHovering ? title : nil
            }
        }
    }
    
    // Button style with press state for toolbar icon buttons
    private struct ToolbarIconButtonStyle: ButtonStyle {
        let isEnabled: Bool
        let isHovered: Bool
        
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
                .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
        }
    }
    
    // builds a toolbar icon button (for item actions)
    @ViewBuilder
    private func toolbarIconButton(symbol: String) -> some View
    {
        let _isEnabled = selectedNode != nil
        let _isHovered = hoveredButton == symbol
        
        Button(action:
        {
            handleAction(for: symbol)
        })
        {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(_isEnabled ? AppColors.primaryText : AppColors.textOpacity50)
                .frame(width: 44, height: 44)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                        .fill(_isHovered && _isEnabled ? AppColors.cardBackgroundMedium : Color.clear)
                )
        }
        .buttonStyle(ToolbarIconButtonStyle(isEnabled: _isEnabled, isHovered: _isHovered))
        .accessibilityLabel(Text(symbol))
        .onHover
        { _hovering in
            if _isEnabled
            {
                withAnimation(.easeInOut(duration: 0.15))
                {
                    hoveredButton = _hovering ? symbol : nil
                }
            }
        }
        .background(
            Group
            {
                // only attach ShareButtonHelper to the share button
                if symbol == "square.and.arrow.up"
                {
                    GeometryReader
                    { _geometry in
                        ShareButtonHelper(
                            symbol: selectedSymbol,
                            set: selectedSet,
                            username: sessionUsername,
                            buttonFrame: _geometry.frame(in: .global),
                            onShareTriggered:
                            {
                                selectedSymbol = nil
                            }
                        )
                    }
                }
            }
        )
    }
}

// helper view for triggering share picker with proper NSView context
fileprivate struct ShareButtonHelper: NSViewRepresentable
{
    let symbol: String?
    let set: FlashcardSet?
    let username: String?
    let buttonFrame: CGRect
    let onShareTriggered: () -> Void
    
    func makeNSView(context: Context) -> NSView
    {
        let _view = NSView(frame: .zero)
        _view.isHidden = true // hide the helper view itself
        return _view
    }
    
    func updateNSView(_ nsView: NSView, context: Context)
    {
        guard let _symbol = symbol,
              _symbol == "square.and.arrow.up",
              let _set = set,
              let _fileURL = AllSetsActions.getSetFileURL(for: _set.name, username: username),
              FileManager.default.fileExists(atPath: _fileURL.path)
        else
        {
            return
        }
        
        // wait a moment for layout to complete, then show the picker
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1)
        {
            guard let _window = NSApplication.shared.keyWindow,
                  let _contentView = _window.contentView else
            {
                return
            }
            
            // get the NSView's actual frame after SwiftUI has laid it out
            var _finalRect: NSRect
            
            // try to use the NSView's actual position in the view hierarchy
            if let _superview = nsView.superview,
               nsView.frame.width > 0 && nsView.frame.height > 0
            {
                // convert from the NSView's coordinate space to the contentView's coordinate space
                let _viewFrame = nsView.frame
                let _converted = _superview.convert(_viewFrame, to: _contentView)
                _finalRect = NSRect(
                    x: _converted.origin.x,
                    y: _converted.origin.y,
                    width: _converted.width > 0 ? _converted.width : buttonFrame.width,
                    height: _converted.height > 0 ? _converted.height : buttonFrame.height
                )
            }
            else
            {
                // fallback: use GeometryReader coordinates, converting from SwiftUI to AppKit
                let _screenFrame = NSScreen.main?.frame ?? .zero
                let _windowFrame = _window.frame
                
                // convert SwiftUI global (top-left origin) to AppKit window-relative (bottom-left origin)
                let _buttonX = buttonFrame.origin.x - _windowFrame.origin.x
                let _buttonYInScreen = _screenFrame.height - buttonFrame.origin.y - buttonFrame.height
                let _windowYInScreen = _screenFrame.height - _windowFrame.origin.y - _windowFrame.height
                let _buttonY = _buttonYInScreen - _windowYInScreen
                
                _finalRect = NSRect(
                    x: _buttonX,
                    y: _buttonY,
                    width: buttonFrame.width,
                    height: buttonFrame.height
                )
            }
            
            let _sharingPicker = NSSharingServicePicker(items: [_fileURL])
            _sharingPicker.show(relativeTo: _finalRect, of: _contentView, preferredEdge: .minY)
            onShareTriggered()
        }
    }
}

struct AllSetsView_Previews: PreviewProvider
{
    static var previews: some View
    {
        AllSetsView()
            .previewLayout(.sizeThatFits)
            .frame(height: 400)
            .padding()
    }
}


