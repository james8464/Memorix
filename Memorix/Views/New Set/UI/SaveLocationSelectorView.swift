
import SwiftUI

public struct SaveLocationSelectorView: View
{
    public let rootURL: URL
    public let onConfirm: (URL) -> Void
    public let onCancel: () -> Void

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
        
        if let _initial = initialFolder, _initial != rootURL
        {
            let _path = Self.computePathComponents(from: rootURL, to: _initial)
            self._selectionPath = State(initialValue: _path)
            self._selectedFolder = State(initialValue: _initial)
        }
    }
    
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

        return Array(_components.dropFirst())
    }

    public var body: some View
    {
        VStack(spacing: 16)
        {
            header
            
            browserCard
            
            footer
        }
        .padding(24)
        .frame(minWidth: 640, minHeight: 520, idealHeight: 580)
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
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .stroke(AppColors.borderColor, lineWidth: 1)
        )
    }

    private var header: some View
    {
        HStack(alignment: .top)
        {
            VStack(alignment: .leading, spacing: 6)
            {
                Text("Choose Save Location")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)
                
                Text("Select a folder to save this set.")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.secondaryText)
            }
            
            Spacer()
            
            selectedFolderChip
        }
    }

    private var selectedFolderChip: some View
    {
        HStack(spacing: 8)
        {
            Image(systemName: "folder.fill")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(AppColors.primaryText)
            
            Text(selectedFolderName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColors.primaryText)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 18), isUniform: true)
                .fill(AppColors.selectionBackground.opacity(0.6))
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 18), isUniform: true)
                .stroke(AppColors.selectionBorder, lineWidth: 0.6)
        )
        .frame(maxWidth: 220, alignment: .trailing)
    }
    
    private var browserCard: some View
    {
        VStack(spacing: 0)
        {
            columnBrowserView
                .frame(maxHeight: .infinity)
            
            Rectangle()
                .fill(AppColors.dividerColor)
                .frame(height: 1)
            
            pathBar
        }
    }

    private var columnBrowserView: some View
    {
        ScrollViewReader
        { _proxy in
            ScrollView(.horizontal, showsIndicators: false)
            {
                HStack(spacing: 12)
                {
                    ColumnList(
                        title: rootURL.lastPathComponent,
                        folders: listFolders(in: rootURL),
                        selectedFolder: bindingForIndex(0),
                        selectionPath: selectionPath,
                        columnWidth: columnWidth
                    )
                    .id("col-0")
                    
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
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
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

    private var pathBar: some View
    {
        ScrollView(.horizontal, showsIndicators: false)
        {
            HStack(spacing: 8)
            {
                ForEach(Array(displayPath.enumerated()), id: \.offset)
                { _index, _folder in
                    Button(action:
                    {
                        navigateToPathIndex(_index)
                    })
                    {
                        HStack(spacing: 6)
                        {
                            Image(systemName: _index == 0 ? "person.crop.circle" : "folder")
                                .font(.system(size: 12, weight: .medium))
                            
                            Text(_folder.lastPathComponent)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(
                            _index == displayPath.count - 1
                                ? AppColors.primaryText
                                : AppColors.textOpacity80
                        )
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 18), isUniform: true)
                                .fill(
                                    _index == displayPath.count - 1
                                        ? AppColors.selectionBackground.opacity(0.5)
                                        : Color.clear
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    
                    if _index < displayPath.count - 1
                    {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(AppColors.textOpacity50)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
    }
    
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

    private var displayPath: [URL]
    {
        [rootURL] + selectionPath
    }
    
    private var selectedFolderName: String
    {
        let _folder = selectedFolder ?? selectionPath.last ?? rootURL
        return _folder.lastPathComponent
    }
    
    private func navigateToPathIndex(_ index: Int)
    {
        if index == 0
        {
            selectionPath = []
            selectedFolder = nil
            return
        }
        
        let _newPath = Array(selectionPath.prefix(index))
        selectionPath = _newPath
        selectedFolder = _newPath.last
    }
    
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
            .background(AppColors.cardBackground.opacity(0.25))
            .clipShape(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true))
        }
    }
    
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
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                    .fill(
                        isSelected 
                            ? AppColors.selectionBackground 
                            : Color.clear
                    )
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                    .stroke(
                        isSelected 
                            ? AppColors.selectionBorder 
                            : Color.clear,
                        lineWidth: 0.5
                    )
            )
        }
    }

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
                let _targetFolder = selectedFolder ?? selectionPath.last ?? rootURL
                onConfirm(_targetFolder)
            })
            {
                Text("Save")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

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
                }
                return _isDir
            }
            .filter
            { _url in
                _url.path.hasPrefix(rootURL.path)
            }
            .filter
            { _url in
                _url.lastPathComponent != "userSettings"
            }
            .sorted
            {
                $0.lastPathComponent.localizedCaseInsensitiveCompare(
                    $1.lastPathComponent
                ) == .orderedAscending
            }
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
