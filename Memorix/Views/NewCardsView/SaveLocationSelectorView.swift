import SwiftUI

public struct SaveLocationSelectorView: View
{
    public let rootURL: URL
    public let onConfirm: (URL) -> Void
    public let onCancel: () -> Void

    @State private var currentFolder: URL
    @State private var selection: URL?

    public init(
        rootURL: URL,
        initialFolder: URL? = nil,
        onConfirm: @escaping (URL) -> Void,
        onCancel: @escaping () -> Void
    )
    {
        self.rootURL = rootURL
        self._currentFolder = State(initialValue: initialFolder ?? rootURL)
        self.onConfirm = onConfirm
        self.onCancel = onCancel
    }

    // displays the save location selection interface
    public var body: some View
    {
        VStack(spacing: 20)
        {
            header
            Divider()
            folderListView
            Spacer()
            footer
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 420)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.clear)
                .glassEffect(
                    .regular,
                    in: .rect(cornerRadius: 20)
                )
                .shadow(
                    color: Color.black.opacity(0.25),
                    radius: 20,
                    x: 0,
                    y: 12
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
    }

    // shows the header and breadcrumb navigation
    private var header: some View
    {
        VStack(alignment: .leading, spacing: 8)
        {
            Text("Choose save location")
                .font(.headline)
                .foregroundStyle(.white)

            ScrollView(.horizontal, showsIndicators: false)
            {
                HStack(spacing: 6)
                {
                    let _segments = pathComponents(
                        from: rootURL,
                        to: currentFolder
                    )

                    ForEach(Array(_segments.enumerated()), id: \.offset)
                    { _index, _segment in
                        Button(action:
                        {
                            currentFolder = _segment
                            selection = nil
                        })
                        {
                            HStack(spacing: 6)
                            {
                                if _index == 0
                                {
                                    Image(systemName: "house")
                                }

                                Text(_segment.lastPathComponent)
                                    .lineLimit(1)
                                    .font(
                                        .subheadline.weight(
                                            _index == _segments.count - 1
                                                ? .semibold
                                                : .regular
                                        )
                                    )
                            }
                            .foregroundStyle(
                                Color.white.opacity(
                                    _index == _segments.count - 1
                                        ? 0.95
                                        : 0.8
                                )
                            )
                        }
                        .buttonStyle(.plain)

                        if _index < _segments.count - 1
                        {
                            Image(systemName: "chevron.right")
                                .foregroundStyle(
                                    Color.white.opacity(0.5)
                                )
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(
                        .regular,
                        in: .rect(cornerRadius: 14)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
        }
    }

    // lists folders in the current directory with selection
    private var folderListView: some View
    {
        List
        {
            ForEach(listFolders(in: currentFolder), id: \.self)
            { _folder in
                let _isSelected = selection == _folder

                HStack(spacing: 8)
                {
                    Image(systemName: "folder")
                        .foregroundStyle(
                            Color.white.opacity(
                                _isSelected ? 1.0 : 0.9
                            )
                        )

                    Text(_folder.lastPathComponent)
                        .font(
                            .system(
                                size: 15,
                                weight: .medium
                            )
                        )
                        .foregroundStyle(
                            Color.white.opacity(
                                _isSelected ? 1.0 : 0.95
                            )
                        )
                        .lineLimit(1)

                    Spacer()

                    Image(systemName: "chevron.right")
                        .foregroundStyle(
                            Color.white.opacity(
                                _isSelected ? 0.9 : 0.6
                            )
                        )
                }
                .contentShape(Rectangle())
                .onTapGesture
                {
                    selection = _folder
                }
                .onTapGesture(count: 2)
                {
                    currentFolder = _folder
                    selection = nil
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 6)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            Color.white.opacity(
                                _isSelected ? 0.12 : 0.0
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(
                            Color.white.opacity(
                                _isSelected ? 0.20 : 0.0
                            ),
                            lineWidth: 1
                        )
                )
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
                    .font(
                        .system(
                            size: 15,
                            weight: .semibold
                        )
                    )
                    .foregroundStyle(.white)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .glassEffect(
                        .regular,
                        in: .rect(cornerRadius: 14)
                    )
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)

            Spacer()

            Button(action:
            {
                selection = currentFolder
            })
            {
                Text("Select Current")
                    .font(
                        .system(
                            size: 15,
                            weight: .semibold
                        )
                    )
                    .foregroundStyle(.white)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .glassEffect(
                        .regular,
                        in: .rect(cornerRadius: 14)
                    )
            }
            .buttonStyle(.plain)

            Button(action:
            {
                if let _selection = selection
                {
                    onConfirm(_selection)
                }
            })
            {
                Text("Choose")
                    .font(
                        .system(
                            size: 15,
                            weight: .semibold
                        )
                    )
                    .foregroundStyle(.white)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .glassEffect(
                        .regular.tint(Color.accentColor),
                        in: .rect(cornerRadius: 14)
                    )
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
            .disabled(selection == nil)
            .opacity(selection == nil ? 0.6 : 1.0)
        }
    }

    // lists subfolders under a folder within the root
    private func listFolders(in folder: URL) -> [URL]
    {
        let _fm = FileManager.default

        guard let _contents = try? _fm.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )
        else
        {
            return []
        }

        return _contents
            .filter
            { _url in
                (try? _url.resourceValues(
                    forKeys: [.isDirectoryKey]
                ).isDirectory) ?? false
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

        if let _appSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first
        {
            _root = _appSupport
        }
        else
        {
            _root = URL(
                fileURLWithPath: NSTemporaryDirectory(),
                isDirectory: true
            )
        }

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
