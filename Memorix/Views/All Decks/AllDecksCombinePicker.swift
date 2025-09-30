import SwiftUI

public struct AllDecksCombinePicker: View {
    let rootURL: URL
    let targetURL: URL
    let targetName: String
    let onConfirm: ([URL]) -> Void
    let onCancel: () -> Void

    @State private var currentFolder: URL
    @State private var selections: Set<URL> = []

    public init(rootURL: URL, targetURL: URL, targetName: String, onConfirm: @escaping ([URL]) -> Void, onCancel: @escaping () -> Void) {
        self.rootURL = rootURL
        self.targetURL = targetURL
        self.targetName = targetName
        self.onConfirm = onConfirm
        self.onCancel = onCancel
        _currentFolder = State(initialValue: rootURL)
    }

    public var body: some View {
        VStack(spacing: 12) {
            header
            content
            footer
        }
        .padding(12)
        .frame(minWidth: 520, minHeight: 480)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
        )
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Combine into ‘\(targetName)’")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
            breadcrumb
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 12))
        )
    }

    private var breadcrumb: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                let comps = pathComponents(from: rootURL, to: currentFolder)
                ForEach(Array(comps.enumerated()), id: \.offset) { idx, url in
                    Button(action: {
                        currentFolder = url
                        selections = selections.filter { $0.deletingLastPathComponent() == url }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "folder")
                            Text(url.lastPathComponent)
                                .font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(Color.white.opacity(idx == comps.count - 1 ? 0.95 : 0.8))
                    }
                    .buttonStyle(.plain)
                    if idx < comps.count - 1 {
                        Image(systemName: "chevron.right")
                            .foregroundStyle(Color.white.opacity(0.5))
                    }
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 8)
        }
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 10))
        )
    }

    private var content: some View {
        VStack(spacing: 0) {
            HStack {
                Text(currentFolder.lastPathComponent)
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 10)
            .overlay(
                Rectangle()
                    .fill(Color.white.opacity(0.08))
                    .frame(height: 1)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            )

            List {
                let (folders, sets) = listItems(in: currentFolder)
                ForEach(folders, id: \.self) { folder in
                    row(folder: folder)
                        .onTapGesture(count: 2) { currentFolder = folder }
                }
                ForEach(sets, id: \.self) { file in
                    row(file: file)
                }
            }
            .scrollContentBackground(.hidden)
            .listStyle(.plain)
        }
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 12))
        )
    }

    private var footer: some View {
        HStack {
            Button("Cancel") { onCancel() }
                .buttonStyle(.plain)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .glassEffect(.regular, in: .rect(cornerRadius: 12))
            Spacer()
            Button(action: {
                let sanitized = selections.filter { $0.standardizedFileURL != targetURL.standardizedFileURL }
                onConfirm(Array(sanitized).sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending })
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "square.stack.3d.up")
                    Text("Combine")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .glassEffect(.regular, in: .rect(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .disabled(selections.isEmpty)
        }
    }

    // MARK: - Rows

    @ViewBuilder
    private func row(folder: URL) -> some View {
        HStack {
            Image(systemName: "folder")
                .foregroundStyle(.white.opacity(0.9))
            Text(folder.lastPathComponent)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white.opacity(0.95))
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(Color.white.opacity(0.6))
        }
        .contentShape(Rectangle())
        .onTapGesture { currentFolder = folder }
        .padding(.vertical, 6)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func row(file: URL) -> some View {
        let disabled = file.standardizedFileURL == targetURL.standardizedFileURL
        let isSelected = selections.contains(file)
        HStack {
            Image(systemName: "rectangle.stack")
                .foregroundStyle(Color.white.opacity(disabled ? 0.5 : 0.9))
            Text(file.deletingPathExtension().lastPathComponent)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.white.opacity(disabled ? 0.6 : 0.95))
                .lineLimit(1)
            Spacer()
            if isSelected { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor) }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if disabled { return }
            if isSelected { selections.remove(file) } else { selections.insert(file) }
            // Always ensure targetURL is not in selections:
            selections.remove(targetURL)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(isSelected ? 0.12 : 0.0))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.white.opacity(isSelected ? 0.20 : 0.0), lineWidth: 1)
        )
    }

    // MARK: - Helpers

    private func listItems(in folder: URL) -> ([URL], [URL]) {
        let fm = FileManager.default
        var folders: [URL] = []
        var sets: [URL] = []
        if let items = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) {
            for item in items {
                // Restrict navigation inside rootURL
                let standardizedItem = item.standardizedFileURL
                let standardizedRoot = rootURL.standardizedFileURL
                if !standardizedItem.path.hasPrefix(standardizedRoot.path) {
                    continue
                }
                let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDir {
                    folders.append(item)
                } else if item.pathExtension.lowercased() == "json" {
                    sets.append(item)
                }
            }
        }
        folders.sort { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
        sets.sort { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
        return (folders, sets)
    }

    private func pathComponents(from root: URL, to current: URL) -> [URL] {
        let rootComps = root.standardizedFileURL.pathComponents
        let curComps = current.standardizedFileURL.pathComponents
        guard curComps.starts(with: rootComps) else { return [root] }
        var urls: [URL] = []
        for i in 0..<curComps.count {
            let slice = Array(curComps.prefix(i+1))
            if slice.count >= rootComps.count, slice.starts(with: rootComps) {
                urls.append(URL(fileURLWithPath: NSString.path(withComponents: slice)))
            }
        }
        return urls
    }
}

