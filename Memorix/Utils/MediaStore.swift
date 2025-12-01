import Foundation

struct MediaStore
{
    // staging area for media before it's committed - lives in caches so it can be cleaned up
    static func stagingFolderURL() -> URL
    {
        let cachesURL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        let stagingURL = cachesURL.appendingPathComponent("Memorix/TempMedia", isDirectory: true)
        createDirectoryIfNeeded(at: stagingURL)
        return stagingURL
    }

    // permanent media storage in app support
    static func appMediaFolderURL() -> URL
    {
        let mediaURL = DatabaseManager.baseAppSupportURL.appendingPathComponent("Media", isDirectory: true)
        createDirectoryIfNeeded(at: mediaURL)
        return mediaURL
    }

    static func isUnderStaging(_ path: String) -> Bool
    {
        let standardized = URL(fileURLWithPath: path).standardizedFileURL
        let staging = stagingFolderURL().standardizedFileURL
        return standardized.path.hasPrefix(staging.path)
    }

    static func isUnderAppMedia(_ path: String) -> Bool
    {
        let standardized = URL(fileURLWithPath: path).standardizedFileURL
        let appMedia = appMediaFolderURL().standardizedFileURL
        return standardized.path.hasPrefix(appMedia.path)
    }

    // copy a file to staging with a unique name
    static func stageCopy(of url: URL) -> String?
    {
        let stagingDir = stagingFolderURL()
        let uuid = UUID().uuidString
        let ext = url.pathExtension
        let filename = ext.isEmpty ? uuid : "\(uuid).\(ext)"
        let destination = stagingDir.appendingPathComponent(filename, isDirectory: false)

        do
        {
            try FileOperations.copyItem(from: url, to: destination)
            return destination.path
        }
        catch
        {
            return nil
        }
    }

    // move from staging to permanent storage, or copy if it's external
    static func commitIfStaged(path: String) -> String
    {
        let fileURL = URL(fileURLWithPath: path)
        
        if isUnderStaging(path)
        {
            // moving from staging to permanent
            let ext = fileURL.pathExtension
            let uuid = UUID().uuidString
            let filename = ext.isEmpty ? uuid : "\(uuid).\(ext)"
            let destURL = appMediaFolderURL().appendingPathComponent(filename, isDirectory: false)
            
            do
            {
                try FileOperations.copyItem(from: fileURL, to: destURL)
                deleteFileIfExists(atPath: path)
                return destURL.path
            }
            catch
            {
                // If copy fails, return original path to avoid data loss
                return path
            }
        }
        else if isUnderAppMedia(path)
        {
            // already in permanent storage, nothing to do
            return path
        }
        else
        {
            // external file, copy it to permanent storage
            let ext = fileURL.pathExtension
            let uuid = UUID().uuidString
            let filename = ext.isEmpty ? uuid : "\(uuid).\(ext)"
            let destURL = appMediaFolderURL().appendingPathComponent(filename, isDirectory: false)
            
            do
            {
                try FileOperations.copyItem(from: fileURL, to: destURL)
                return destURL.path
            }
            catch
            {
                // fallback to original path if copy fails
                return path
            }
        }
    }

    static func deleteFileIfExists(atPath path: String)
    {
        let fileURL = URL(fileURLWithPath: path)
        
        if FileOperations.fileExists(at: fileURL)
        {
            try? FileOperations.safeRemoveItem(at: fileURL)
        }
    }

    // run cleanup on background thread to avoid blocking UI
    static func cleanupUnusedMediaInBackground()
    {
        DispatchQueue.global(qos: .background).async
        {
            cleanupUnusedMedia()
        }
    }

    // remove media files that aren't referenced anywhere in the app data
    static func cleanupUnusedMedia()
    {
        let appDataURL = DatabaseManager.appDataURL
        let mediaFolder = appMediaFolderURL()
        let usedPaths = collectUsedMediaPaths(from: appDataURL)
        let fm = FileManager.default

        guard let enumerator = fm.enumerator(at: mediaFolder, includingPropertiesForKeys: nil)
        else
        {
            return
        }

        for case let fileURL as URL in enumerator
        {
            guard !fileURL.hasDirectoryPath
            else
            {
                continue
            }
            
            let standardized = fileURL.standardizedFileURL.path
            
            if !usedPaths.contains(standardized)
            {
                try? FileOperations.safeRemoveItem(at: fileURL)
            }
        }
    }

    // private helpers

    private static func createDirectoryIfNeeded(at url: URL)
    {
        if !FileOperations.fileExists(at: url)
        {
            try? FileOperations.createDirectoryIfNeeded(at: url)
        }
    }

    // scan all JSON files to find media path references
    private static func collectUsedMediaPaths(from rootURL: URL) -> Set<String>
    {
        var foundPaths = Set<String>()
        let fm = FileManager.default
        
        guard let enumerator = fm.enumerator(at: rootURL, includingPropertiesForKeys: nil)
        else
        {
            return foundPaths
        }

        for case let fileURL as URL in enumerator
        {
            if fileURL.pathExtension.lowercased() == "json", let data = try? Data(contentsOf: fileURL)
            {
                if let jsonObject = try? JSONSerialization.jsonObject(with: data)
                {
                    extractMediaPaths(from: jsonObject, into: &foundPaths)
                }
            }
        }
        
        return foundPaths
    }

    // recursively extract media paths from JSON structures
    private static func extractMediaPaths(from object: Any, into set: inout Set<String>)
    {
        if let dict = object as? [String: Any]
        {
            for (key, value) in dict
            {
                if (key == "termMediaPath" || key == "definitionMediaPath"), let pathStr = value as? String
                {
                    let path = URL(fileURLWithPath: pathStr).standardizedFileURL.path
                    set.insert(path)
                }
                else
                {
                    extractMediaPaths(from: value, into: &set)
                }
            }
        }
        else if let arr = object as? [Any]
        {
            for item in arr
            {
                extractMediaPaths(from: item, into: &set)
            }
        }
    }
}
