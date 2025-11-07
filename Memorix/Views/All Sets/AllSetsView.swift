import SwiftUI
import UniformTypeIdentifiers
import AppKit

// MARK: - Models

/// A node represents either a folder (with children) or a flashcard set (leaf).
enum Node: Identifiable, Hashable
{
    case folder(Folder)
    case set(FlashcardSet)

    var id: UUID
    {
        switch self
        {
        case .folder(let f): return f.id
        case .set(let s): return s.id
        }
    }

    var name: String
    {
        switch self
        {
        case .folder(let f): return f.name
        case .set(let s): return s.name
        }
    }

    var children: [Node]
    {
        switch self
        {
        case .folder(let f): return f.children
        case .set: return []
        }
    }

    var isFolder: Bool
    {
        if case .folder = self { return true } else { return false }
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

// MARK: - Column Browser View

struct AllSetsView: View
{
    @State private var roots: [Node] = []

    // Tracks a path of selected nodes for each column
    @State private var selectionPath: [Node] = []
    
    // Width of each column, adjustable by user
    @State private var columnWidth: CGFloat = 260

    @State private var navObserver: Any? = nil
    @Environment(\.colorScheme) private var colorScheme

    private var sessionUsername: String? { UserSession.currentUsername }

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
                    { hit in
                        selectSearchHit(hit)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .padding(.horizontal, 16)
                    .zIndex(1000)

                    // Middle: columns + detail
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

                    // Bottom toolbar row for actions
                    BottomToolbar(sessionUsername: sessionUsername, selectionPath: selectionPath)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                }
            }
            .navigationTitle("All Sets")
            .onAppear
            {
                loadUserRoot()
                if let hit = SearchNavigationCoordinator.shared.pendingHit
                {
                    selectSearchHit(hit)
                    SearchNavigationCoordinator.shared.pendingHit = nil
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .allSetsDataDidChange))
            { _ in
                loadUserRoot()
            }
            .onReceive(NotificationCenter.default.publisher(for: .navigateToAllSetsRequested))
            { notification in
                if let hit = notification.object as? SearchHit
                {
                    selectSearchHit(hit)
                }
            }
        }
    }

    // loads the current user's root folder and initialises the browser state
    private func loadUserRoot()
    {
        guard let username = sessionUsername
        else
        {
            roots = []
            return
        }
        let fm = FileManager.default
        // Resolve Application Support directory for the app
        guard let appSupport = try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        else
        {
            roots = []
            return
        }
        // Build: Application Support/appData/<username>
        let base = appSupport.appendingPathComponent("appData", isDirectory: true).appendingPathComponent(username, isDirectory: true)
        // Create the directory if missing (simple, no heavy error handling)
        _ = try? fm.createDirectory(at: base, withIntermediateDirectories: true)
        // Load directory contents recursively into Node models
        roots = [loadFolder(at: base)]
        if let root = roots.first
        {
            selectionPath = [root]
        }
    }

    // loads a folder recursively from disk into a node tree
    private func loadFolder(at url: URL) -> Node
    {
        let fm = FileManager.default
        let name = url.lastPathComponent
        var children: [Node] = []
        if let items = try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
        {
            for item in items
            {
                let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDir
                {
                    children.append(loadFolder(at: item))
                }
                else
                {
                    // Skip userSettings.json file
                    if item.lastPathComponent != "userSettings.json" {
                        children.append(.set(FlashcardSet(name: item.deletingPathExtension().lastPathComponent)))
                    }
                }
            }
        }
        return .folder(Folder(name: name, children: children.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }))
    }
    
    // selects a search result and navigates to it in the column browser
    private func selectSearchHit(_ hit: SearchHit)
    {
        guard let username = sessionUsername else { return }
        DispatchQueue.global(qos: .userInitiated).async
        {
            do
            {
                let idx = try SearchIndex(username: username)
                let segments = try idx.pathForNode(id: hit.id)
                #if DEBUG
                print("[AllSetsView] Navigating to path: \(segments.map { $0.name }.joined(separator: "/"))")
                #endif
                DispatchQueue.main.async
                {
                    navigateToPath(segments)
                }
            }
            catch
            {
                // Optionally handle error
            }
        }
    }

    // navigates to a sequence of path segments in the column browser
    private func navigateToPath(_ segments: [(type: String, name: String)])
    {
        guard !roots.isEmpty else { return }
        var newPath: [Node] = []
        let rootNode = roots[0]
        if let first = segments.first, rootNode.name == first.name
        {
            newPath.append(rootNode)
        }
        else
        {
            newPath.append(rootNode)
        }
        var currentNode = newPath[0]
        for seg in segments.dropFirst()
        {
            let children = currentNode.children
            if seg.type == "folder"
            {
                if let next = children.first(where: { node in
                    if case .folder(let f) = node { return f.name == seg.name } else { return false }
                })
                {
                    newPath.append(next)
                    currentNode = next
                }
                else { break }
            }
            else
            {
                if let next = children.first(where: { node in
                    if case .set(let s) = node { return s.name == seg.name } else { return false }
                })
                {
                    newPath.append(next)
                    currentNode = next
                }
                else { break }
            }
        }
        selectionPath = newPath
    }
}

// MARK: - Column Browser Implementation

fileprivate struct ColumnBrowser: View
{
    @Binding var roots: [Node]
    @Binding var selectionPath: [Node]
    @Binding var columnWidth: CGFloat
    let sessionUsername: String
    @Environment(\.colorScheme) private var colorScheme

    private var rootTitle: String { sessionUsername }

    var body: some View
    {
        ScrollViewReader
        { proxy in
            ScrollView(.horizontal)
            {
                HStack(spacing: 12)
                {
                    // Root column
                    ColumnWithResizer(
                        title: rootTitle,
                        nodes: roots,
                        selection: bindingForIndex(0),
                        columnWidth: $columnWidth,
                        selectionPath: selectionPath
                    )
                        .id("col-0")
                    // Child columns for each selection depth
                    ForEach(Array(selectionPath.enumerated()), id: \.element.id)
                    { index, node in
                        let children = node.children
                        ColumnWithResizer(
                            title: node.name,
                            nodes: children,
                            selection: bindingForIndex(index + 1),
                            columnWidth: $columnWidth,
                            selectionPath: selectionPath
                        )
                            .id("col-\(index + 1)")
                    }
                }
            }
            .padding(.top, 8)
            .padding(.horizontal, 8)
            .padding(.bottom, 64)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
                    .shadow(color: AppColors.textShadowColor, radius: 24, x: 0, y: 16)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(AppColors.borderColor, lineWidth: 1)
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
                        onPathItemTapped: { index in
                            // Navigate to the tapped path item by truncating selectionPath
                            selectionPath = Array(selectionPath.prefix(index + 1))
                        }
                    )
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                }
            }
            .onChange(of: selectionPath)
            { _, path in
                withAnimation(.easeOut(duration: 0.2))
                {
                    proxy.scrollTo("col-\(path.count)", anchor: .trailing)
                }
            }
            .onAppear
            {
                withAnimation(.easeOut(duration: 0.2))
                {
                    proxy.scrollTo("col-\(selectionPath.count)", anchor: .trailing)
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
                // Column 0 reflects the first selected item (if any)
                if index == 0
                {
                    return selectionPath.first
                }
                // For columns beyond 0, ensure the index exists in the path
                let pathIndex = index
                if pathIndex >= 0 && pathIndex < selectionPath.count
                {
                    return selectionPath[pathIndex]
                }
                return nil
            },
            set:
            { newValue in
                if index == 0
                {
                    // Reset path to just the new root selection or clear it
                    if let newValue
                    {
                        selectionPath = [newValue]
                    }
                    else
                    {
                        selectionPath = []
                    }
                    return
                }

                // Ensure we don't keep stale deeper selections
                if selectionPath.count > index
                {
                    selectionPath = Array(selectionPath.prefix(index))
                }
                else if selectionPath.count < index
                {
                    // If somehow we're setting beyond current depth, align to current count (no-op for safety)
                    selectionPath = Array(selectionPath.prefix(selectionPath.count))
                }

                if let newValue
                {
                    // Append or replace at this depth
                    if selectionPath.count == index
                    {
                        selectionPath.append(newValue)
                    }
                    else if index >= 0 && index < selectionPath.count
                    {
                        selectionPath[index] = newValue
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
            // Resizer grabber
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
                        { value in
                            let newWidth = max(180, min(400, columnWidth + value.translation.width))
                            columnWidth = newWidth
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
    @Environment(\.colorScheme) private var colorScheme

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
                { node in
                    ColumnRow(node: node, selection: $selection, selectionPath: selectionPath)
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
    @Environment(\.colorScheme) private var colorScheme

    var body: some View
    {
        let isFolder = node.isFolder
        let isSelected = (selection == node)
        HStack
        {
            Image(systemName: isFolder ? "folder" : "rectangle.stack")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(AppColors.primaryText.opacity(isSelected ? 1.0 : 0.9))
                .frame(width: 16)
            Text(node.name)
                .font(.body)
                .foregroundStyle(AppColors.primaryText.opacity(isSelected ? 1.0 : 0.95))
                .lineLimit(1)
            
            // Show lock icon if item is locked
            if let username = UserSession.currentUsername,
               ItemLockManager.isLocked(itemType: isFolder ? "folder" : "set", itemName: node.name, username: username)
            {
                Image(systemName: "lock.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppColors.textOpacity70)
            }
            
            Spacer()
            if isFolder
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
        .onDrag { DragDropSupport.itemProvider(for: node) }
        .onDrop(of: [UTType.plainText], isTargeted: nil)
        { providers in
            if case .folder(let f) = node
            {
                return DragDropSupport.handleDrop(providers: providers, destinationFolderName: f.name)
            }
            return false
        }
        .contextMenu
        {
            contextMenu(isFolder: isFolder)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(isSelected ? 0.12 : 0.0))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.white.opacity(isSelected ? 0.20 : 0.0), lineWidth: 1)
        )
        .animation(.easeOut(duration: 0.15), value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .confirmationDialog(
            nodeTitleForDelete(),
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        )
        {
            Button("Delete", role: .destructive)
            {
                // Password check is already done in the button that triggers showDeleteConfirm
                print("[AllSetsView] Context menu delete called for: \(node.name)")
                print("[AllSetsView] Context menu selectionPath count: \(selectionPath.count)")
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
            return "Delete folder ‘\(f.name)’?"
        case .set(let s):
            return "Delete set ‘\(s.name)’?"
        }
    }
}

// MARK: - Detail Pane

fileprivate struct DetailPane: View
{
    let selectionPath: [Node]
    @Environment(\.colorScheme) private var colorScheme

    var body: some View
    {
        let selected = selectionPath.last
        Group
        {
            if let selected
            {
                switch selected
                {
                case .folder(let folder):
                    VStack(alignment: .leading, spacing: 8)
                    {
                        Label(folder.name, systemImage: "folder")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(AppColors.primaryText)
                        Text("This folder has \(folder.children.count) item\(folder.children.count == 1 ? "" : "s").")
                            .foregroundStyle(AppColors.textOpacity70)
                        Spacer()
                    }
                    .padding()
                case .set(let set):
                    SetDetailView(set: set, selectionPath: selectionPath)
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
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
                .shadow(color: AppColors.textShadowColor, radius: 24, x: 0, y: 16)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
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
                    { index, node in
                        Button(action: {
                            if let onTap = onPathItemTapped
                            {
                                onTap(index)
                            }
                        })
                        {
                        HStack(spacing: 6)
                        {
                            Image(systemName: node.isFolder ? "folder" : "rectangle.stack")
                                    .font(.system(size: 12, weight: .medium))
                            Text(node.name)
                                .font(.subheadline.weight(.semibold))
                        }
                            .foregroundStyle(
                                index == selectionPath.count - 1 ?
                                AppColors.primaryText :
                                AppColors.textOpacity80
                            )
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(
                                        index == selectionPath.count - 1 ?
                                        AppColors.selectionBackground.opacity(0.5) :
                                        Color.clear
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        
                        if index < selectionPath.count - 1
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
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 14))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }
}

fileprivate struct BottomToolbar: View
{
    let sessionUsername: String?
    let selectionPath: [Node]
    @State private var hoveredButton: String? = nil
    @Environment(\.colorScheme) private var colorScheme
    
    // Group actions logically per HIG
    private let sharingActions: [String] = ["square.and.arrow.up", "arrow.down.circle"]
    private let securityAction: String = "lock"

    var body: some View
    {
        HStack(spacing: 16)
        {
            // Creation actions group (left side)
            HStack(spacing: 12)
            {
                toolbarTextButton(
                    title: "New Folder",
                    systemImage: "folder.badge.plus"
                ) {
                    if let folderNode = destinationFolderNode() {
                        AllSetsActions.newFolder(in: folderNode)
                    }
                }
                
                toolbarTextButton(
                    title: "New Flashcard Set",
                    systemImage: "doc.text.fill"
                ) {
                    if let folderNode = destinationFolderNode() {
                        AllSetsActions.newFlashcardSet(in: folderNode)
                    }
                }
            }
            
            Spacer()
            
            // Item actions group (right side)
            HStack(spacing: 8)
            {
                // Sharing/Output actions group
            GlassEffectContainer(spacing: 8)
            {
                HStack(spacing: 8)
                {
                        ForEach(Array(sharingActions.enumerated()), id: \.element)
                        { index, symbol in
                            toolbarIconButton(symbol: symbol)
                    }
                }
            }
            .padding(.horizontal, 6)
                
                // Small gap before security action (visual separation)
                Rectangle()
                    .fill(Color.clear)
                    .frame(width: 4)
                
                // Security action (separate grouping)
                toolbarIconButton(symbol: securityAction)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(height: 48)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
        )
    }
    
    // gets the selected set from the selection path
    private var selectedSet: FlashcardSet?
    {
        guard let lastNode = selectionPath.last else { return nil }
        if case .set(let set) = lastNode
        {
            return set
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
        // Check if no item is selected
        guard let lastNode = selectionPath.last else
        {
            showNoSelectionMessage(for: symbol)
            return
        }
        
        switch symbol
        {
        case "square.and.arrow.up":
            // Share - only works for sets
            if let set = selectedSet
            {
                selectedSymbol = symbol
            }
            else
            {
                showNoSelectionMessage(for: symbol)
            }
        case "arrow.down.circle":
            // Export - only works for sets
            if let set = selectedSet
            {
                guard let username = sessionUsername else { return }
                AllSetsActions.requireUnlockIfLocked(itemType: "set", itemName: set.name, username: username)
                {
                    AllSetsActions.exportSet(set.name, username: sessionUsername)
                }
            }
            else
            {
                showNoSelectionMessage(for: symbol)
            }
        case "lock":
            // Lock/Unlock - works for both sets and folders
            if case .set(let set) = lastNode
            {
                AllSetsActions.promptLockUnlock(itemType: "set", itemName: set.name, username: sessionUsername)
            }
            else if case .folder(let folder) = lastNode
            {
                AllSetsActions.promptLockUnlock(itemType: "folder", itemName: folder.name, username: sessionUsername)
            }
        default:
            break
        }
    }
    
    // shows an appropriate message when user tries to use an action without selecting an item
    private func showNoSelectionMessage(for symbol: String)
    {
        Sound.error()
        
        let actionName: String
        let message: String
        
        switch symbol
        {
        case "square.and.arrow.up":
            actionName = "Share"
            message = "Please select a flashcard set to share."
        case "arrow.down.circle":
            actionName = "Export"
            message = "Please select a flashcard set to export."
        case "lock":
            actionName = "Lock"
            message = "Please select a folder or flashcard set to lock."
        default:
            actionName = "Action"
            message = "Please select an item first."
        }
        
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "No Item Selected"
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        _ = alert.runModal()
    }

    // determines the destination folder for new items based on selection
    private func destinationFolderNode() -> Node? {
        // Prefer the last selected folder; if a set is selected, use its parent folder.
        if let last = selectionPath.last {
            switch last {
            case .folder:
                return last
            case .set:
                if let parent = selectionPath.dropLast().last {
                    if case .folder = parent {
                        return parent
                    }
                }
            }
        }
        // Fall back to the user's root folder if available
        if let username = sessionUsername {
            return .folder(Folder(name: username))
        }
        return nil
    }

    // builds a toolbar button with text and an icon (for creation actions)
    @ViewBuilder
    private func toolbarTextButton(title: String, systemImage: String, action: @escaping () -> Void) -> some View
    {
        Button(action: action)
        {
            HStack(spacing: 8)
            {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(AppColors.primaryText)
            .padding(.vertical, 10)
            .padding(.horizontal, 16)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(AppColors.cardBackgroundLight)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
            )
            .scaleEffect(hoveredButton == title ? 1.02 : 1.0)
            .brightness(hoveredButton == title ? 0.05 : 0.0)
        }
        .buttonStyle(.plain)
        .onHover { isHovering in
            withAnimation(.spring(response: 0.2, dampingFraction: 0.7))
            {
                hoveredButton = isHovering ? title : nil
            }
        }
    }
    
    // builds a toolbar icon button (for item actions)
    @ViewBuilder
    private func toolbarIconButton(symbol: String) -> some View
    {
        let isEnabled = selectedNode != nil
        let isHovered = hoveredButton == symbol
        
        Button(action: {
            handleAction(for: symbol)
        })
        {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isEnabled ? AppColors.primaryText : AppColors.textOpacity50)
                .frame(width: 32, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isEnabled ? AppColors.cardBackgroundLight : AppColors.cardBackground)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(
                                    isEnabled ? AppColors.borderColor : AppColors.borderColor.opacity(0.5),
                                    lineWidth: 1
                                )
                        )
                )
                .scaleEffect(isHovered && isEnabled ? 1.05 : 1.0)
                .brightness(isHovered && isEnabled ? 0.08 : 0.0)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(symbol))
        .onHover { hovering in
            if isEnabled
            {
                withAnimation(.spring(response: 0.2, dampingFraction: 0.7))
                {
                    hoveredButton = hovering ? symbol : nil
                }
            }
        }
        .background(
            Group
            {
                // Only attach ShareButtonHelper to the share button
                if symbol == "square.and.arrow.up"
                {
                    GeometryReader { geometry in
                        ShareButtonHelper(
                            symbol: selectedSymbol,
                            set: selectedSet,
                            username: sessionUsername,
                            buttonFrame: geometry.frame(in: .global),
                            onShareTriggered: { selectedSymbol = nil }
                        )
                    }
                }
            }
        )
    }
}

// Helper view for triggering share picker with proper NSView context
fileprivate struct ShareButtonHelper: NSViewRepresentable
{
    let symbol: String?
    let set: FlashcardSet?
    let username: String?
    let buttonFrame: CGRect
    let onShareTriggered: () -> Void
    
    func makeNSView(context: Context) -> NSView
    {
        let view = NSView(frame: .zero)
        view.isHidden = true // Hide the helper view itself
        return view
    }
    
    func updateNSView(_ nsView: NSView, context: Context)
    {
        guard let symbol = symbol,
              symbol == "square.and.arrow.up",
              let set = set,
              let fileURL = AllSetsActions.getSetFileURL(for: set.name, username: username),
              FileManager.default.fileExists(atPath: fileURL.path)
        else { return }
        
        // Wait a moment for layout to complete, then show the picker
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1)
        {
            guard let window = NSApplication.shared.keyWindow,
                  let contentView = window.contentView else { return }
            
            // Get the NSView's actual frame after SwiftUI has laid it out
            var finalRect: NSRect
            
            // Try to use the NSView's actual position in the view hierarchy
            if let superview = nsView.superview,
               nsView.frame.width > 0 && nsView.frame.height > 0
            {
                // Convert from the NSView's coordinate space to the contentView's coordinate space
                let viewFrame = nsView.frame
                let converted = superview.convert(viewFrame, to: contentView)
                finalRect = NSRect(
                    x: converted.origin.x,
                    y: converted.origin.y,
                    width: converted.width > 0 ? converted.width : buttonFrame.width,
                    height: converted.height > 0 ? converted.height : buttonFrame.height
                )
            }
            else
            {
                // Fallback: Use GeometryReader coordinates, converting from SwiftUI to AppKit
                let screenFrame = NSScreen.main?.frame ?? .zero
                let windowFrame = window.frame
                
                // Convert SwiftUI global (top-left origin) to AppKit window-relative (bottom-left origin)
                let buttonX = buttonFrame.origin.x - windowFrame.origin.x
                let buttonYInScreen = screenFrame.height - buttonFrame.origin.y - buttonFrame.height
                let windowYInScreen = screenFrame.height - windowFrame.origin.y - windowFrame.height
                let buttonY = buttonYInScreen - windowYInScreen
                
                finalRect = NSRect(
                    x: buttonX,
                    y: buttonY,
                    width: buttonFrame.width,
                    height: buttonFrame.height
                )
            }
            
            let sharingPicker = NSSharingServicePicker(items: [fileURL])
            sharingPicker.show(relativeTo: finalRect, of: contentView, preferredEdge: .minY)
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

