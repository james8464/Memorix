// humanised

import SwiftUI

public struct SaveLocationSelectorView: View
{
    public let rootURL: URL
    public let onConfirm: (URL) -> Void
    public let onCancel: () -> Void

    // tracks the navigation path through folders (like column browser)
    @State private var selectionPath: [URL] = []
    @State private var selectedFolder: URL? = nil
    @State private var columnWidth: CGFloat = 240

    public init(
        rootURL: URL,
        initialFolder: URL? = nil,
        onConfirm: @escaping (URL) -> Void,
        onCancel: @escaping () -> Void
    )
    {
        self.rootURL = rootURL
        self.onConfirm = onConfirm
        self.onCancel = onCancel
        
        // Initialize selection path if initial folder is provided
        if let _initial = initialFolder, _initial != rootURL
        {
            let _path = Self.computePathComponents(from: rootURL, to: _initial)
            self._selectionPath = State(initialValue: _path)
            self._selectedFolder = State(initialValue: _initial)
        }
    }
    
    // Static helper to compute path components (used in init)
    private static func computePathComponents(from root: URL, to dest: URL) -> [URL]
    {
        let _rootPath = root.standardizedFileURL.path
        let _destPath = dest.standardizedFileURL.path

        guard _destPath.hasPrefix(_rootPath) else
        {
            return [root]
        }

        var _components: [URL] = [root]
        let _rootComponents = _rootPath
            .components(separatedBy: "/")
            .filter { !$0.isEmpty }

        let _destComponents = _destPath
            .components(separatedBy: "/")
            .filter { !$0.isEmpty }

        for _i in _rootComponents.count..<_destComponents.count
        {
            let _newPath = "/" + _destComponents[0..._i]
                .joined(separator: "/")

            _components.append(
                URL(
                    fileURLWithPath: _newPath,
                    isDirectory: true
                )
            )
        }

        return _components
    }

    public var body: some View
    {
        VStack(spacing: 0)
        {
            // Column browser section
            columnBrowserView
                .frame(maxHeight: .infinity)
            
            // Footer with action buttons
            footer
                .padding(.horizontal, 32)
                .padding(.bottom, 24)
        }
        .frame(minWidth: 600, minHeight: 500, idealHeight: 560)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(AppColors.popupBackground)
                .shadow(
                    color: AppColors.textShadowColor,
                    radius: 20,
                    x: 0,
                    y: 10
                )
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }

    // Column browser view similar to All Sets view
    private var columnBrowserView: some View
    {
        ScrollViewReader
        { _proxy in
            ScrollView(.horizontal, showsIndicators: false)
            {
                HStack(spacing: 12)
                {
                    // Root column
                    ColumnList(
                        title: rootURL.lastPathComponent,
                        folders: listFolders(in: rootURL),
                        selectedFolder: bindingForIndex(0),
                        selectionPath: selectionPath,
                        columnWidth: columnWidth
                    )
                    .id("col-0")
                    
                    // Child columns for each selection depth
                    ForEach(Array(selectionPath.enumerated()), id: \.offset)
                    { _index, _folder in
                        ColumnList(
                            title: _folder.lastPathComponent,
                            folders: listFolders(in: _folder),
                            selectedFolder: bindingForIndex(_index + 1),
                            selectionPath: selectionPath,
                            columnWidth: columnWidth
                        )
                        .id("col-\(_index + 1)")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
            }
            .onChange(of: selectionPath)
            { _, _path in
                withAnimation(.easeOut(duration: 0.2))
                {
                    _proxy.scrollTo("col-\(_path.count)", anchor: .trailing)
                }
            }
            .onAppear
            {
                if !selectionPath.isEmpty
                {
                    withAnimation(.easeOut(duration: 0.2))
                    {
                        _proxy.scrollTo("col-\(selectionPath.count)", anchor: .trailing)
                    }
                }
            }
        }
    }
    
    // Creates a binding for folder selection at a specific column index
    private func bindingForIndex(_ index: Int) -> Binding<URL?>
    {
        Binding<URL?>(
            get:
            {
                if index == 0
                {
                    return selectionPath.first
                }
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
                    if let _newValue
                    {
                        selectionPath = [_newValue]
                        selectedFolder = _newValue
                    }
                    else
                    {
                        selectionPath = []
                        selectedFolder = nil
                    }
                    return
                }
                
                // Truncate path if needed
                if selectionPath.count > index
                {
                    selectionPath = Array(selectionPath.prefix(index))
                }
                
                if let _newValue
                {
                    if selectionPath.count == index
                    {
                        selectionPath.append(_newValue)
                        selectedFolder = _newValue
                    }
                    else if index >= 0 && index < selectionPath.count
                    {
                        selectionPath[index] = _newValue
                        selectedFolder = _newValue
                    }
                }
            }
        )
    }
    
    // Column list component
    private struct ColumnList: View
    {
        let title: String
        let folders: [URL]
        @Binding var selectedFolder: URL?
        let selectionPath: [URL]
        let columnWidth: CGFloat
        
        var body: some View
        {
            VStack(spacing: 0)
            {
                // Column header
                HStack
                {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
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
                
                // Folder list
                if folders.isEmpty
                {
                    VStack(spacing: 8)
                    {
                        Image(systemName: "folder.badge.questionmark")
                            .font(.system(size: 32, weight: .light))
                            .foregroundStyle(AppColors.tertiaryText)
                        Text("No folders")
                            .font(.system(size: 13))
                            .foregroundStyle(AppColors.secondaryText)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.vertical, 40)
                }
                else
                {
                    List
                    {
                        ForEach(folders, id: \.self)
                        { _folder in
                            FolderRow(
                                folder: _folder,
                                isSelected: selectedFolder == _folder,
                                selectionPath: selectionPath
                            )
                            .contentShape(Rectangle())
                            .onTapGesture
                            {
                                withAnimation(.easeInOut(duration: 0.15))
                                {
                                    selectedFolder = _folder
                                }
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listStyle(.plain)
                }
            }
            .frame(width: columnWidth)
            .background(AppColors.cardBackground.opacity(0.3))
            .clipShape(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true))
        }
    }
    
    // Folder row component
    private struct FolderRow: View
    {
        let folder: URL
        let isSelected: Bool
        let selectionPath: [URL]
        
        var body: some View
        {
            HStack(spacing: 10)
            {
                Image(systemName: "folder.fill")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(
                        isSelected 
                            ? AppColors.primaryText 
                            : AppColors.secondaryText
                    )
                    .frame(width: 16)
                
                Text(folder.lastPathComponent)
                    .font(.system(size: 14, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(
                        isSelected 
                            ? AppColors.primaryText 
                            : AppColors.secondaryText
                    )
                    .lineLimit(1)
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppColors.tertiaryText)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .fill(
                        isSelected 
                            ? AppColors.selectionBackground 
                            : Color.clear
                    )
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                    .stroke(
                        isSelected 
                            ? AppColors.selectionBorder 
                            : Color.clear,
                        lineWidth: 0.5
                    )
            )
        }
    }

    // shows the footer with action buttons for confirm and cancel
    private var footer: some View
    {
        HStack(spacing: 12)
        {
            Button(action:
            {
                onCancel()
            })
            {
                Text("Cancel")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .keyboardShortcut(.cancelAction)

            Spacer()

            Button(action:
            {
                let _currentFolder = selectionPath.last ?? rootURL
                withAnimation(.easeInOut(duration: 0.15))
                {
                    selectedFolder = _currentFolder
                }
            })
            {
                Text("Select Current")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)

            Button(action:
            {
                let _targetFolder = selectedFolder ?? selectionPath.last ?? rootURL
                onConfirm(_targetFolder)
            })
            {
                Text("Choose")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    // lists subfolders under a folder within the root
    private func listFolders(in folder: URL) -> [URL]
    {
        let _fm = FileManager.default

        var _contents: [URL]? = nil
        do
        {
            _contents = try _fm.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            )
        }
        catch
        {
        }
        guard let _contents = _contents
        else
        {
            return []
        }

        return _contents
            .filter
            { _url in
                var _isDir = false
                do
                {
                    if let _dirValue = try _url.resourceValues(
                        forKeys: [.isDirectoryKey]
                    ).isDirectory
                    {
                        _isDir = _dirValue
                    }
                }
                catch
                {
                    // if directory check fails, assume it's not a directory
                }
                return _isDir
            }
            .filter
            { _url in
                _url.path.hasPrefix(rootURL.path)
            }
            .sorted
            {
                $0.lastPathComponent.localizedCaseInsensitiveCompare(
                    $1.lastPathComponent
                ) == .orderedAscending
            }
    }

    // builds breadcrumb path components from root to destination
    private func pathComponents(
        from root: URL,
        to dest: URL
    ) -> [URL]
    {
        let _rootPath = root.standardizedFileURL.path
        let _destPath = dest.standardizedFileURL.path

        guard _destPath.hasPrefix(_rootPath) else
        {
            return [root]
        }

        var _components: [URL] = [root]
        let _rootComponents = _rootPath
            .components(separatedBy: "/")
            .filter { !$0.isEmpty }

        let _destComponents = _destPath
            .components(separatedBy: "/")
            .filter { !$0.isEmpty }

        for _i in _rootComponents.count..<_destComponents.count
        {
            let _newPath = "/" + _destComponents[0..._i]
                .joined(separator: "/")

            _components.append(
                URL(
                    fileURLWithPath: _newPath,
                    isDirectory: true
                )
            )
        }

        return _components
    }
}

struct SaveLocationSelectorView_Previews: PreviewProvider
{
    static var previews: some View
    {
        let _root: URL

        let _appSupport = FileOperations.applicationSupportDirectory()
        _root = _appSupport

        return SaveLocationSelectorView(
            rootURL: _root,
            initialFolder: nil,
            onConfirm: { _url in
                print("Selected folder: \(_url.path)")
            },
            onCancel: {
                print("Cancelled")
            }
        )
        .frame(width: 600, height: 480)
        .background(Color.black)
    }
}
