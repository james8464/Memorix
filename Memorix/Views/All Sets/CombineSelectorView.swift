// humanised

import SwiftUI

public struct CombineSelectorView: View
{
    let rootURL: URL
    let targetURL: URL
    let targetName: String
    let onConfirm: ([URL]) -> Void
    let onCancel: () -> Void
    @State private var currentFolder: URL
    @State private var selections: Set<URL> = []

    public init(rootURL: URL, targetURL: URL, targetName: String, onConfirm: @escaping ([URL]) -> Void, onCancel: @escaping () -> Void)
    {
        self.rootURL = rootURL
        self.targetURL = targetURL
        self.targetName = targetName
        self.onConfirm = onConfirm
        self.onCancel = onCancel
        _currentFolder = State(initialValue: rootURL)
    }

    // displays the picker UI
    public var body: some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            header
            content
            footer
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 480)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(AppColors.popupBackground)
                .shadow(color: Color.black.opacity(0.25), radius: 20, x: 0, y: 12)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
    }

    private var header: some View
    {
        VStack(alignment: .leading, spacing: 6)
        {
            Text("Combine into ‘\(targetName)’")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)
            Text("Select one or more sets from your library to merge")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
            breadcrumb
        }
    }

    private var breadcrumb: some View
    {
        ScrollView(.horizontal, showsIndicators: false)
        {
            HStack(spacing: 6)
            {
                let comps = pathComponents(from: rootURL, to: currentFolder)
                ForEach(Array(comps.enumerated()), id: \.offset)
                { idx, url in
                    Button(action:
                    {
                        currentFolder = url
                        selections = selections.filter { $0.deletingLastPathComponent() == url }
                    })
                    {
                        HStack(spacing: 6)
                        {
                            if idx == 0 { Image(systemName: "house") }
                            Text(url.lastPathComponent)
                                .font(
                                    {
                                        let _weight: Font.Weight
                                        if idx == comps.count - 1
                                        {
                                            _weight = .semibold
                                        }
                                        else
                                        {
                                            _weight = .regular
                                        }
                                        return .footnote.weight(_weight)
                                    }()
                                )
                                .lineLimit(1)
                        }
                        .foregroundStyle(
                            {
                                let _opacity: Double
                                if idx == comps.count - 1
                                {
                                    _opacity = 0.95
                                }
                                else
                                {
                                    _opacity = 0.8
                                }
                                return Color.white.opacity(_opacity)
                            }()
                        )
                    }
                    .buttonStyle(.plain)
                    if idx < comps.count - 1
                    {
                        Image(systemName: "chevron.right")
                            .foregroundStyle(Color.white.opacity(0.5))
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                .fill(AppColors.popupBackground)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
    }

    // displays the main content area
    private var content: some View
    {
        VStack(alignment: .leading, spacing: 8)
        {
            HStack
            {
                Text(currentFolder.lastPathComponent)
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Button(action: {
                    let (_, sets) = listItems(in: currentFolder)
                    let sanitized = sets.filter { $0.standardizedFileURL != targetURL.standardizedFileURL }
                    selections.formUnion(sanitized)
                })
                {
                    Text("Select All")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .glassEffect(.regular, in: .rect(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .help("Select all sets in this folder")
            }
            List
            {
                let (folders, sets) = listItems(in: currentFolder)
                if !folders.isEmpty
                {
                    Section("Folders")
                    {
                        ForEach(folders, id: \.self)
                        { folder in
                            row(folder: folder)
                        }
                    }
                }
                if !sets.isEmpty
                {
                    Section("Sets")
                    {
                        ForEach(sets, id: \.self)
                        { file in
                            setRow(file: file)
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

    // displays the footer with action buttons
    private var footer: some View
    {
        HStack(spacing: 12)
        {
            Button(action: { onCancel() })
            {
                Text("Cancel")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .glassEffect(.regular, in: .rect(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)

            Spacer()

            Button
            {
                let sanitized = selections.filter { $0.standardizedFileURL != targetURL.standardizedFileURL }
                onConfirm(Array(sanitized).sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending })
            }
            label:
            {
                Text("Combine")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .glassEffect(.regular.tint(Color.accentColor), in: .rect(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
            .disabled(selections.isEmpty)
            .opacity(
                {
                    if selections.isEmpty
                    {
                        return 0.6
                    }
                    return 1.0
                }()
            )
        }
    }

    // row for a folder in the picker
    @ViewBuilder
    private func row(folder: URL) -> some View
    {
        HStack
        {
            Image(systemName: "folder")
                .foregroundStyle(Color.white.opacity(0.9))
            Text(folder.lastPathComponent)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.95))
                .lineLimit(1)
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(Color.white.opacity(0.6))
        }
        .contentShape(Rectangle())
        .onTapGesture { currentFolder = folder }
        .onTapGesture(count: 2) { currentFolder = folder }
        .padding(.vertical, 6)
        .padding(.horizontal, 6)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .fill(Color.white.opacity(0.0))
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .stroke(Color.white.opacity(0.0), lineWidth: 1)
        )
    }

    // row for a set in the picker
    @ViewBuilder
    private func setRow(file: URL) -> some View
    {
        let disabled = file.standardizedFileURL == targetURL.standardizedFileURL
        let isOn = Binding<Bool>(
            get: { selections.contains(file) },
            set: { newValue in
                if disabled { return }
                if newValue { selections.insert(file) } else { selections.remove(file) }
                selections.remove(targetURL)
            }
        )
        Toggle(isOn: isOn)
        {
            HStack(spacing: 8)
            {
                Image(systemName: "rectangle.stack")
                Text(file.deletingPathExtension().lastPathComponent)
                    .font(.system(size: 15, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(
                Color.white.opacity(
                    {
                        if disabled
                        {
                            return 0.6
                        }
                        return 0.95
                    }()
                )
            )
        }
        .toggleStyle(.switch)
        .padding(.vertical, 6)
        .padding(.horizontal, 6)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)                .fill(
                    Color.white.opacity(
                        {
                            if selections.contains(file)
                            {
                                return 0.12
                            }
                            return 0.0
                        }()
                    )
                )
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                .stroke(
                    Color.white.opacity(
                        {
                            if selections.contains(file)
                            {
                                return 0.20
                            }
                            return 0.0
                        }()
                    ),
                    lineWidth: 1
                )
        )
        .disabled(disabled)
        .opacity(
            {
                if disabled
                {
                    return 0.6
                }
                return 1.0
            }()
        )
    }

    // lists folders and sets in a directory
    private func listItems(in folder: URL) -> ([URL], [URL])
    {
        let fm = FileManager.default
        var folders: [URL] = []
        var sets: [URL] = []
        var items: [URL]? = nil
        do
        {
            items = try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
        }
        catch
        {
        }
        if let items = items
        {
            for item in items
            {
                let standardizedItem = item.standardizedFileURL
                let standardizedRoot = rootURL.standardizedFileURL
                if !standardizedItem.path.hasPrefix(standardizedRoot.path)
                {
                    continue
                }
                var isDir = false
                do
                {
                    if let _dirValue = try item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory
                    {
                        isDir = _dirValue
                    }
                }
                catch
                {
                    // if directory check fails, assume it's not a directory
                }
                if isDir
                {
                    folders.append(item)
                }
                else if item.pathExtension.lowercased() == "json"
                {
                    sets.append(item)
                }
            }
        }
        folders.sort { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
        sets.sort { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
        return (folders, sets)
    }

    // builds breadcrumb path components from root to current folder
    private func pathComponents(from root: URL, to current: URL) -> [URL]
    {
        let rootComps = root.standardizedFileURL.pathComponents
        let curComps = current.standardizedFileURL.pathComponents
        guard curComps.starts(with: rootComps) else { return [root] }
        var urls: [URL] = []
        for i in 0..<curComps.count
        {
            let slice = Array(curComps.prefix(i+1))
            if slice.count >= rootComps.count, slice.starts(with: rootComps)
            {
                urls.append(URL(fileURLWithPath: NSString.path(withComponents: slice)))
            }
        }
        return urls
    }
}

