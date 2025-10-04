import Foundation

struct MediaStore {
    static func stagingFolderURL() -> URL {
        let cachesURL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        let stagingURL = cachesURL.appendingPathComponent("Memorix/TempMedia", isDirectory: true)
        createDirectoryIfNeeded(at: stagingURL)
        return stagingURL
    }

    static func appMediaFolderURL() -> URL {
        let mediaURL = DatabaseManager.baseAppSupportURL.appendingPathComponent("Media", isDirectory: true)
        createDirectoryIfNeeded(at: mediaURL)
        return mediaURL
    }

    static func isUnderStaging(_ path: String) -> Bool {
        let standardized = URL(fileURLWithPath: path).standardizedFileURL
        let staging = stagingFolderURL().standardizedFileURL
        return standardized.path.hasPrefix(staging.path)
    }

    static func isUnderAppMedia(_ path: String) -> Bool {
        let standardized = URL(fileURLWithPath: path).standardizedFileURL
        let appMedia = appMediaFolderURL().standardizedFileURL
        return standardized.path.hasPrefix(appMedia.path)
    }

    static func stageCopy(of url: URL) -> String? {
        let stagingDir = stagingFolderURL()
        let uuid = UUID().uuidString
        let ext = url.pathExtension
        let filename = ext.isEmpty ? uuid : "\(uuid).\(ext)"
        let destination = stagingDir.appendingPathComponent(filename, isDirectory: false)

        do {
            try FileManager.default.copyItem(at: url, to: destination)
            return destination.path
        } catch {
            return nil
        }
    }

    static func commitIfStaged(path: String) -> String {
        let fileURL = URL(fileURLWithPath: path)
        if isUnderStaging(path) {
            let ext = fileURL.pathExtension
            let uuid = UUID().uuidString
            let filename = ext.isEmpty ? uuid : "\(uuid).\(ext)"
            let destURL = appMediaFolderURL().appendingPathComponent(filename, isDirectory: false)
            do {
                try FileManager.default.copyItem(at: fileURL, to: destURL)
                deleteFileIfExists(atPath: path)
                return destURL.path
            } catch {
                // If copy fails, return original path to avoid data loss
                return path
            }
        } else if isUnderAppMedia(path) {
            return path
        } else {
            let ext = fileURL.pathExtension
            let uuid = UUID().uuidString
            let filename = ext.isEmpty ? uuid : "\(uuid).\(ext)"
            let destURL = appMediaFolderURL().appendingPathComponent(filename, isDirectory: false)
            do {
                try FileManager.default.copyItem(at: fileURL, to: destURL)
                return destURL.path
            } catch {
                return path
            }
        }
    }

    static func deleteFileIfExists(atPath path: String) {
        let fileURL = URL(fileURLWithPath: path)
        if FileManager.default.fileExists(atPath: fileURL.path) {
            try? FileManager.default.removeItem(at: fileURL)
        }
    }

    static func cleanupUnusedMediaInBackground() {
        DispatchQueue.global(qos: .background).async {
            cleanupUnusedMedia()
        }
    }

    static func cleanupUnusedMedia() {
        let appDataURL = DatabaseManager.appDataURL
        let mediaFolder = appMediaFolderURL()
        let usedPaths = collectUsedMediaPaths(from: appDataURL)
        let fm = FileManager.default

        guard let enumerator = fm.enumerator(at: mediaFolder, includingPropertiesForKeys: nil) else {
            return
        }

        for case let fileURL as URL in enumerator {
            guard !fileURL.hasDirectoryPath else { continue }
            let standardized = fileURL.standardizedFileURL.path
            if !usedPaths.contains(standardized) {
                try? fm.removeItem(at: fileURL)
            }
        }
    }

    // MARK: - Private Helpers

    private static func createDirectoryIfNeeded(at url: URL) {
        let fm = FileManager.default
        if !fm.fileExists(atPath: url.path) {
            try? fm.createDirectory(at: url, withIntermediateDirectories: true, attributes: nil)
        }
    }

    private static func collectUsedMediaPaths(from rootURL: URL) -> Set<String> {
        var foundPaths = Set<String>()
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: rootURL, includingPropertiesForKeys: nil) else {
            return foundPaths
        }

        for case let fileURL as URL in enumerator {
            if fileURL.pathExtension.lowercased() == "json", let data = try? Data(contentsOf: fileURL) {
                if let jsonObject = try? JSONSerialization.jsonObject(with: data) {
                    extractMediaPaths(from: jsonObject, into: &foundPaths)
                }
            }
        }
        return foundPaths
    }

    private static func extractMediaPaths(from object: Any, into set: inout Set<String>) {
        if let dict = object as? [String: Any] {
            for (key, value) in dict {
                if (key == "termMediaPath" || key == "definitionMediaPath"), let pathStr = value as? String {
                    let path = URL(fileURLWithPath: pathStr).standardizedFileURL.path
                    set.insert(path)
                } else {
                    extractMediaPaths(from: value, into: &set)
                }
            }
        } else if let arr = object as? [Any] {
            for item in arr {
                extractMediaPaths(from: item, into: &set)
            }
        }
    }
}
