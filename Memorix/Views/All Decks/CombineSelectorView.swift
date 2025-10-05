//
//  CombineSelectorView.swift
//  Memorix
//
//  Created by James Durup on 05/10/2025.
//

import SwiftUI
// picker for combining multiple decks into one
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
    }

    // displays the header section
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

    // displays the breadcrumb navigation
    private var breadcrumb: some View
    {
        ScrollView(.horizontal, showsIndicators: false)
        {
            HStack(spacing: 6)
            {
                let comps = pathComponents(from: rootURL, to: currentFolder)
                ForEach(Array(comps.enumerated()), id: \ .offset)
                { idx, url in
                    Button(action:
                    {
                        currentFolder = url
                        selections = selections.filter { $0.deletingLastPathComponent() == url }
                    })
                    {
                        HStack(spacing: 4)
                        {
                            if idx == 0 { Image(systemName: "house") }
                            Text(url.lastPathComponent)
                                .font(.footnote.weight(idx == comps.count - 1 ? .semibold : .regular))
                        }
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.white.opacity(idx == comps.count - 1 ? 0.95 : 0.8))
                    if idx < comps.count - 1
                    {
                        Image(systemName: "chevron.right")
                            .foregroundStyle(Color.white.opacity(0.5))
                    }
                }
            }
        }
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
                Button("Select All")
                {
                    let (_, sets) = listItems(in: currentFolder)
                    let sanitized = sets.filter { $0.standardizedFileURL != targetURL.standardizedFileURL }
                    selections.formUnion(sanitized)
                }
                .help("Select all sets in this folder")
            }
            List
            {
                let (folders, sets) = listItems(in: currentFolder)
                if !folders.isEmpty
                {
                    Section("Folders")
                    {
                        ForEach(folders, id: \ .self)
                        { folder in
                            HStack
                            {
                                Label(folder.lastPathComponent, systemImage: "folder")
                                Spacer()
                            }
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2) { currentFolder = folder }
                        }
                    }
                }
                if !sets.isEmpty
                {
                    Section("Sets")
                    {
                        ForEach(sets, id: \ .self)
                        { file in
                            setRow(file: file)
                        }
                    }
                }
            }
            .listStyle(.inset)
        }
    }

    // displays the footer with action buttons
    private var footer: some View
    {
        HStack
        {
            Spacer()
            Button("Cancel") { onCancel() }
                .keyboardShortcut(.cancelAction)
            Button
            {
                let sanitized = selections.filter { $0.standardizedFileURL != targetURL.standardizedFileURL }
                onConfirm(Array(sanitized).sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending })
            }
            label:
            {
                Text("Combine")
            }
            .keyboardShortcut(.defaultAction)
            .disabled(selections.isEmpty)
        }
    }

    // row for a folder in the picker
    @ViewBuilder
    private func row(folder: URL) -> some View
    {
        HStack
        {
            Label(folder.lastPathComponent, systemImage: "folder")
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Color.white.opacity(0.6))
        }
        .contentShape(Rectangle())
        .onTapGesture { currentFolder = folder }
        .onTapGesture(count: 2) { currentFolder = folder }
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
            Label(file.deletingPathExtension().lastPathComponent, systemImage: "rectangle.stack")
        }
        .disabled(disabled)
    }

    // lists folders and sets in a directory
    private func listItems(in folder: URL) -> ([URL], [URL])
    {
        let fm = FileManager.default
        var folders: [URL] = []
        var sets: [URL] = []
        if let items = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
        {
            for item in items
            {
                let standardizedItem = item.standardizedFileURL
                let standardizedRoot = rootURL.standardizedFileURL
                if !standardizedItem.path.hasPrefix(standardizedRoot.path)
                {
                    continue
                }
                let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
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

