// humanised

import Foundation

struct MediaStore
{
    static func stagingFolderURL() -> URL
    {
        let _cachesURL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        let _stagingURL = _cachesURL.appendingPathComponent("Memorix/TempMedia", isDirectory: true)
        createDirectoryIfNeeded(at: _stagingURL)
        return _stagingURL
    }

    static func appMediaFolderURL() -> URL
    {
        let _mediaURL = DatabaseManager.baseAppSupportURL.appendingPathComponent("Media", isDirectory: true)
        createDirectoryIfNeeded(at: _mediaURL)
        return _mediaURL
    }

    static func isUnderStaging(_ path: String) -> Bool
    {
        let _standardized = URL(fileURLWithPath: path).standardizedFileURL
        let _staging = stagingFolderURL().standardizedFileURL
        return _standardized.path.hasPrefix(_staging.path)
    }

    static func isUnderAppMedia(_ path: String) -> Bool
    {
        let _standardized = URL(fileURLWithPath: path).standardizedFileURL
        let _appMedia = appMediaFolderURL().standardizedFileURL
        return _standardized.path.hasPrefix(_appMedia.path)
    }

    // copy a file to staging with a unique name
    static func stageCopy(of url: URL) -> String?
    {
        let _stagingDir = stagingFolderURL()
        let _uuid = UUID().uuidString
        let _ext = url.pathExtension
        let _filename = _ext.isEmpty ? _uuid : "\(_uuid).\(_ext)"
        let _destination = _stagingDir.appendingPathComponent(_filename, isDirectory: false)

        do
        {
            try FileOperations.copyItem(from: url, to: _destination)
            return _destination.path
        }
        catch
        {
            return nil
        }
    }

    // move from staging to permanent storage, or copy if it's external
    static func commitIfStaged(path: String) -> String
    {
        let _fileURL = URL(fileURLWithPath: path)
        
        if isUnderStaging(path)
        {
            // moving from staging to permanent
            let _ext = _fileURL.pathExtension
            let _uuid = UUID().uuidString
            let _filename = _ext.isEmpty ? _uuid : "\(_uuid).\(_ext)"
            let _destURL = appMediaFolderURL().appendingPathComponent(_filename, isDirectory: false)
            
            do
            {
                try FileOperations.copyItem(from: _fileURL, to: _destURL)
                deleteFileIfExists(atPath: path)
                return _destURL.path
            }
            catch
            {
                // if copy fails, return original path to avoid data loss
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
            let _ext = _fileURL.pathExtension
            let _uuid = UUID().uuidString
            let _filename = _ext.isEmpty ? _uuid : "\(_uuid).\(_ext)"
            let _destURL = appMediaFolderURL().appendingPathComponent(_filename, isDirectory: false)
            
            do
            {
                try FileOperations.copyItem(from: _fileURL, to: _destURL)
                return _destURL.path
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
        let _fileURL = URL(fileURLWithPath: path)
        
        if FileOperations.fileExists(at: _fileURL)
        {
            do
            {
                try FileOperations.safeRemoveItem(at: _fileURL)
            }
            catch
            {
                // if deletion fails, just continue
            }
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
        let _appDataURL = DatabaseManager.appDataURL
        let _mediaFolder = appMediaFolderURL()
        let _usedPaths = collectUsedMediaPaths(from: _appDataURL)
        let _fm = FileManager.default

        guard let _enumerator = _fm.enumerator(at: _mediaFolder, includingPropertiesForKeys: nil)
        else
        {
            return
        }

        for case let _fileURL as URL in _enumerator
        {
            guard !_fileURL.hasDirectoryPath
            else
            {
                continue
            }
            
            let _standardized = _fileURL.standardizedFileURL.path
            
            if !_usedPaths.contains(_standardized)
            {
                do
                {
                    try FileOperations.safeRemoveItem(at: _fileURL)
                }
                catch
                {
                    // if deletion fails, just continue
                }
            }
        }
    }

    // private helpers

    private static func createDirectoryIfNeeded(at url: URL)
    {
        if !FileOperations.fileExists(at: url)
        {
            do
            {
                try FileOperations.createDirectoryIfNeeded(at: url)
            }
            catch
            {
                // if directory creation fails, just continue
            }
        }
    }

    // scan all JSON files to find media path references
    private static func collectUsedMediaPaths(from rootURL: URL) -> Set<String>
    {
        var _foundPaths = Set<String>()
        let _fm = FileManager.default
        
        guard let _enumerator = _fm.enumerator(at: rootURL, includingPropertiesForKeys: nil)
        else
        {
            return _foundPaths
        }

        for case let _fileURL as URL in _enumerator
        {
            if _fileURL.pathExtension.lowercased() == "json"
            {
                var _data: Data? = nil
                do
                {
                    _data = try Data(contentsOf: _fileURL)
                }
                catch
                {
                }
                if let _data = _data
                {
                    var _jsonObject: Any? = nil
                    do
                    {
                        _jsonObject = try JSONSerialization.jsonObject(with: _data)
                    }
                    catch
                    {
                        // if json parsing fails, just continue
                    }
                    if let _jsonObject = _jsonObject
                    {
                        extractMediaPaths(from: _jsonObject, into: &_foundPaths)
                    }
                }
            }
        }
        
        return _foundPaths
    }

    // recursively extract media paths from JSON structures
    private static func extractMediaPaths(from object: Any, into set: inout Set<String>)
    {
        if let _dict = object as? [String: Any]
        {
            for (_key, _value) in _dict
            {
                if (_key == "termMediaPath" || _key == "definitionMediaPath"), let _pathStr = _value as? String
                {
                    let _path = URL(fileURLWithPath: _pathStr).standardizedFileURL.path
                    set.insert(_path)
                }
                else
                {
                    extractMediaPaths(from: _value, into: &set)
                }
            }
        }
        else if let _arr = object as? [Any]
        {
            for _item in _arr
            {
                extractMediaPaths(from: _item, into: &set)
            }
        }
    }
}
