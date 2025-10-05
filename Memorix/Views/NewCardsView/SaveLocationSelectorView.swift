import SwiftUI

public struct SaveLocationSelectorView: View {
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
    ) {
        self.rootURL = rootURL
        self._currentFolder = State(initialValue: initialFolder ?? rootURL)
        self.onConfirm = onConfirm
        self.onCancel = onCancel
    }

    public var body: some View {
        VStack(spacing: 20) {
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
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
                .shadow(color: Color.black.opacity(0.25), radius: 20, x: 0, y: 12)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Choose save location")
                .font(.headline)
                .foregroundStyle(.white)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    let segments = pathComponents(from: rootURL, to: currentFolder)
                    ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                        Button(action: {
                            currentFolder = segment
                            selection = nil
                        }) {
                            HStack(spacing: 6) {
                                if index == 0 {
                                    Image(systemName: "house")
                                }
                                Text(segment.lastPathComponent)
                                    .lineLimit(1)
                                    .font(.subheadline.weight(index == segments.count - 1 ? .semibold : .regular))
                            }
                            .foregroundStyle(Color.white.opacity(index == segments.count - 1 ? 0.95 : 0.8))
                        }
                        .buttonStyle(.plain)
                        if index < segments.count - 1 {
                            Image(systemName: "chevron.right")
                                .foregroundStyle(Color.white.opacity(0.5))
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: .rect(cornerRadius: 14))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
        }
    }

    private var folderListView: some View {
        List {
            ForEach(listFolders(in: currentFolder), id: \.self) { folder in
                let isSelected = selection == folder
                HStack(spacing: 8) {
                    Image(systemName: "folder")
                        .foregroundStyle(Color.white.opacity(isSelected ? 1.0 : 0.9))
                    Text(folder.lastPathComponent)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Color.white.opacity(isSelected ? 1.0 : 0.95))
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(Color.white.opacity(isSelected ? 0.9 : 0.6))
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    selection = folder
                }
                .onTapGesture(count: 2) {
                    currentFolder = folder
                    selection = nil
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
        }
        .scrollContentBackground(.hidden)
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .listStyle(.plain)
        .scrollIndicators(.hidden)
        .environment(\.defaultMinListRowHeight, 28)
        .background(Color.clear)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Button(action: { onCancel() }) {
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

            Button(action: { selection = currentFolder }) {
                Text("Select Current")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .glassEffect(.regular, in: .rect(cornerRadius: 14))
            }
            .buttonStyle(.plain)

            Button(action: {
                if let selection { onConfirm(selection) }
            }) {
                Text("Choose")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .glassEffect(.regular.tint(Color.accentColor), in: .rect(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
            .disabled(selection == nil)
            .opacity(selection == nil ? 0.6 : 1.0)
        }
    }

    private func listFolders(in folder: URL) -> [URL] {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else {
            return []
        }
        return contents.filter { url in
            (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
        }
        .filter { url in
            // Ensure still under rootURL
            url.path.hasPrefix(rootURL.path)
        }
        .sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
    }

    private func pathComponents(from root: URL, to dest: URL) -> [URL] {
        // Both must be file URLs and dest must be within root
        let rootPath = root.standardizedFileURL.path
        let destPath = dest.standardizedFileURL.path
        guard destPath.hasPrefix(rootPath) else { return [root] }

        var components: [URL] = [root]
        let rootComponents = rootPath.components(separatedBy: "/").filter { !$0.isEmpty }
        let destComponents = destPath.components(separatedBy: "/").filter { !$0.isEmpty }

        for i in rootComponents.count..<destComponents.count {
            let newPath = "/" + destComponents[0...i].joined(separator: "/")
            components.append(URL(fileURLWithPath: newPath, isDirectory: true))
        }
        return components
    }
}

struct SaveLocationSelectorView_Previews: PreviewProvider {
    static var previews: some View {
        let root: URL
        if let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            root = appSupport
        } else {
            root = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        }

        return SaveLocationSelectorView(rootURL: root, initialFolder: nil, onConfirm: { url in
            print("Selected folder: \(url.path)")
        }, onCancel: {
            print("Cancelled")
        })
        .frame(width: 600, height: 480)
        .background(Color.black)
    }
}
