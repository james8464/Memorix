// humanised

import SwiftUI

public struct CombineSelectorView: View
{
    let rootURL: URL
    let targetURL: URL
    let targetName: String
    let onConfirm: ([URL]) -> Void
    let onCancel: () -> Void

    @State private var selectionPath: [URL] = []
    @State private var selectedSet: URL? = nil
    @State private var columnWidth: CGFloat = 240

    public init(rootURL: URL, targetURL: URL, targetName: String, onConfirm: @escaping ([URL]) -> Void, onCancel: @escaping () -> Void)
    {
        self.rootURL = rootURL
        self.targetURL = targetURL
        self.targetName = targetName
        self.onConfirm = onConfirm
        self.onCancel = onCancel
    }

    public var body: some View
    {
        VStack(spacing: 16)
        {
            header

            columnBrowserView
                .frame(maxHeight: .infinity)

            footer
        }
        .padding(24)
        .frame(minWidth: 640, minHeight: 520)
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
                Text("Combine into ‘\(targetName)’")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText)

                Text("Select a set to merge.")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.secondaryText)
            }

            Spacer()

            currentFolderChip
        }
    }

    private var currentFolderChip: some View
    {
        HStack(spacing: 8)
        {
            Image(systemName: "folder.fill")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(AppColors.primaryText)

            Text(currentFolder.lastPathComponent)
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

    private var columnBrowserView: some View
    {
        ScrollViewReader
        { _proxy in
            ScrollView(.horizontal, showsIndicators: false)
            {
                HStack(spacing: 12)
                {
                    let _rootItems = listItems(in: rootURL)
                    ColumnList(
                        title: rootURL.lastPathComponent,
                        items: _rootItems,
                        selectedFolder: bindingForIndex(0),
                        selectedSet: $selectedSet,
                        targetURL: targetURL,
                        columnWidth: columnWidth
                    )
                    .id("col-0")

                    ForEach(Array(selectionPath.enumerated()), id: \.offset)
                    { _index, _folder in
                        let _items = listItems(in: _folder)
                        ColumnList(
                            title: _folder.lastPathComponent,
                            items: _items,
                            selectedFolder: bindingForIndex(_index + 1),
                            selectedSet: $selectedSet,
                            targetURL: targetURL,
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

    private var footer: some View
    {
        HStack(spacing: 12)
        {
            Button(action: { onCancel() })
            {
                Text("Cancel")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .keyboardShortcut(.cancelAction)

            Spacer()

            Button
            {
                if let _selected = selectedSet
                {
                    onConfirm([_selected])
                }
            }
            label:
            {
                Text("Combine")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .disabled(selectedSet == nil)
            .opacity(selectedSet == nil ? 0.6 : 1.0)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private var currentFolder: URL
    {
        selectionPath.last ?? rootURL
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
                    }
                    else
                    {
                        selectionPath = []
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
                    }
                    else if index >= 0 && index < selectionPath.count
                    {
                        selectionPath[index] = _newValue
                    }
                }
            }
        )
    }

    private func listItems(in folder: URL) -> [BrowserItem]
    {
        let _fm = FileManager.default
        var _items: [URL]? = nil
        do
        {
            _items = try _fm.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            )
        }
        catch
        {
        }

        var _folders: [URL] = []
        var _sets: [URL] = []

        if let _items
        {
            for _item in _items
            {
                let _standardizedItem = _item.standardizedFileURL
                let _standardizedRoot = rootURL.standardizedFileURL
                if !_standardizedItem.path.hasPrefix(_standardizedRoot.path)
                {
                    continue
                }

                if shouldHideItem(_item)
                {
                    continue
                }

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
                }

                if _isDir
                {
                    _folders.append(_item)
                }
                else if _item.pathExtension.lowercased() == "json"
                {
                    _sets.append(_item)
                }
            }
        }

        _folders.sort { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
        _sets.sort { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }

        var _results: [BrowserItem] = []
        _results.append(contentsOf: _folders.map { BrowserItem(url: $0, isFolder: true) })
        _results.append(contentsOf: _sets.map { BrowserItem(url: $0, isFolder: false) })
        return _results
    }

    private func shouldHideItem(_ url: URL) -> Bool
    {
        let _name = url.deletingPathExtension().lastPathComponent
        return _name == "userSettings"
    }

    private struct BrowserItem: Identifiable
    {
        let url: URL
        let isFolder: Bool

        var id: URL { url }
    }

    private struct ColumnList: View
    {
        let title: String
        let items: [BrowserItem]
        @Binding var selectedFolder: URL?
        @Binding var selectedSet: URL?
        let targetURL: URL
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

                if items.isEmpty
                {
                    VStack(spacing: 8)
                    {
                        Image(systemName: "tray")
                            .font(.system(size: 32, weight: .light))
                            .foregroundStyle(AppColors.tertiaryText)
                        Text("No items")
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
                        ForEach(items)
                        { _item in
                            BrowserRow(
                                item: _item,
                                isSelectedFolder: selectedFolder == _item.url,
                                isSelectedSet: selectedSet == _item.url,
                                isDisabled: !_item.isFolder && _item.url.standardizedFileURL == targetURL.standardizedFileURL
                            )
                            .contentShape(Rectangle())
                            .onTapGesture
                            {
                                if _item.isFolder
                                {
                                    withAnimation(.easeInOut(duration: 0.15))
                                    {
                                        selectedFolder = _item.url
                                    }
                                }
                                else
                                {
                                    if _item.url.standardizedFileURL == targetURL.standardizedFileURL
                                    {
                                        return
                                    }
                                    selectedSet = _item.url
                                }
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listStyle(.plain)
                    .scrollIndicators(.hidden)
                    .environment(\.defaultMinListRowHeight, 28)
                    .background(Color.clear)
                }
            }
            .frame(width: columnWidth)
            .background(AppColors.cardBackground.opacity(0.25))
            .clipShape(ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true))
        }
    }

    private struct BrowserRow: View
    {
        let item: BrowserItem
        let isSelectedFolder: Bool
        let isSelectedSet: Bool
        let isDisabled: Bool

        var body: some View
        {
            let _isSelected = item.isFolder ? isSelectedFolder : isSelectedSet

            HStack(spacing: 10)
            {
                Image(systemName: item.isFolder ? "folder.fill" : "rectangle.stack")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(
                        isDisabled
                            ? AppColors.textOpacity60
                            : (_isSelected ? AppColors.primaryText : AppColors.secondaryText)
                    )
                    .frame(width: 16)

                Text(item.url.deletingPathExtension().lastPathComponent)
                    .font(.system(size: 14, weight: _isSelected ? .semibold : .regular))
                    .foregroundStyle(isDisabled ? AppColors.textOpacity60 : AppColors.primaryText)
                    .lineLimit(1)

                Spacer()

                if item.isFolder
                {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(AppColors.tertiaryText)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                    .fill(
                        _isSelected
                            ? AppColors.selectionBackground
                            : Color.clear
                    )
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                    .stroke(
                        _isSelected
                            ? AppColors.selectionBorder
                            : Color.clear,
                        lineWidth: 0.5
                    )
            )
            .opacity(isDisabled ? 0.6 : 1.0)
        }
    }
}
