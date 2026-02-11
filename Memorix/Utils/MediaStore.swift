import Foundation

// media file helpers
struct MediaStore
{
    // get temp folder for media processing
    static func stagingFolderURL() -> URL
    {
        // get caches base folder
        let _cachesURL: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        // build staging folder path
        let _stagingURL: URL = _cachesURL.appendingPathComponent("Memorix/TempMedia", isDirectory: true)
        // ensure folder exists
        createDirectoryIfNeeded(at: _stagingURL)
        return _stagingURL
    }

    // get permanent folder for stored media
    static func appMediaFolderURL() -> URL
    {
        // build media folder path
        let _mediaURL: URL = DatabaseManager.baseAppSupportURL.appendingPathComponent("Media", isDirectory: true)
        // ensure folder exists
        createDirectoryIfNeeded(at: _mediaURL)
        return _mediaURL
    }

    // copy file into staging folder
    static func stageCopy(of url: URL) -> URL
    {
        let _ext: String = url.pathExtension
        let _uuid: String = UUID().uuidString
        let _filename: String
        if _ext.isEmpty
        {
            _filename = _uuid
        }
        else
        {
            _filename = "\(_uuid).\(_ext)"
        }
        let _destURL: URL = stagingFolderURL().appendingPathComponent(_filename, isDirectory: false)

        do
        {
            try FileOperations.copyItem(from: url, to: _destURL)
            return _destURL
        }
        catch
        {
            return url
        }
    }

    // copy file path into staging folder
    static func stageCopy(path: String) -> String
    {
        let _url: URL = URL(fileURLWithPath: path)
        return stageCopy(of: _url).path
    }

    // check if path is in temp staging folder
    static func isUnderStaging(_ path: String) -> Bool
    {
        // normalise input path
        let _standardisedPathURL: URL = URL(fileURLWithPath: path).standardizedFileURL
        // normalise base folder
        let _staging: URL = stagingFolderURL().standardizedFileURL
        return _standardisedPathURL.path.hasPrefix(_staging.path)
    }

    // check if path is in permanent media folder
    static func isUnderAppMedia(_ path: String) -> Bool
    {
        // normalise input path
        let _standardisedPathURL: URL = URL(fileURLWithPath: path).standardizedFileURL
        // normalise base folder
        let _appMedia: URL = appMediaFolderURL().standardizedFileURL
        return _standardisedPathURL.path.hasPrefix(_appMedia.path)
    }

    // ensure file is stored in app media folder
    static func commitIfStaged(path: String) -> String //OBJECTIVE FC-4.1, FC-4.4
    {
        // parse incoming file url
        let _fileURL: URL = URL(fileURLWithPath: path)
        let _isStaged: Bool = isUnderStaging(path)

        if !_isStaged && isUnderAppMedia(path)
        {
            // keep path if already stored
            return path
        }

        let _ext: String = _fileURL.pathExtension
        let _uuid: String = UUID().uuidString
        let _fileName: String
        if _ext.isEmpty
        {
            _fileName = _uuid
        }
        else
        {
            _fileName = "\(_uuid).\(_ext)"
        }
        let _destinationURL: URL = appMediaFolderURL().appendingPathComponent(_fileName, isDirectory: false)

        do
        {
            try FileOperations.copyItem(from: _fileURL, to: _destinationURL)
            if _isStaged
            {
                // move staged file into app storage
                deleteFileIfExists(atPath: path)
            }

            // copy external file into app storage
            return _destinationURL.path
        }
        catch
        {
            // keep original path if copy fails
            return path
        }
    }

    // delete file if it exists
    static func deleteFileIfExists(atPath path: String)
    {
        // build file url
        let _fileURL: URL = URL(fileURLWithPath: path)
        // remove file if present
        if FileOperations.fileExists(at: _fileURL)
        {
            do
            {
                try FileOperations.safeRemoveItem(at: _fileURL)
            }
            catch
            {
                // ignore removal failure
            }
        }
    }

    // run cleanup on background thread to avoid blocking UI
    static func cleanupUnusedMediaInBackground()
    {
        // run cleanup off main thread
        DispatchQueue.global(qos: .background).async
        {
            cleanupUnusedMedia()
        }
    }

    // delete media files not referenced by app data
    static func cleanupUnusedMedia()
    {
        // collect referenced media paths
        let _appDataURL: URL = DatabaseManager.appDataURL
        let _mediaFolder: URL = appMediaFolderURL()
        let _usedPaths: Set<String> = collectUsedMediaPaths(from: _appDataURL)
        let _fm: FileManager = FileManager.default

        // walk stored media folder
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

            // remove file if unused
            let _standardisedPath: String = _fileURL.standardizedFileURL.path

            if !_usedPaths.contains(_standardisedPath)
            {
                do
                {
                    try FileOperations.safeRemoveItem(at: _fileURL)
                }
                catch
                {
                    // ignore removal failure
                }
            }
        }
    }

    // create directory if it doesn't exist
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
                // ignore create failure
            }
        }
    }

    // scan all JSON files to find media path references
    private static func collectUsedMediaPaths(from rootURL: URL) -> Set<String>
    {
        // store discovered paths
        var _foundPaths: Set<String> = Set<String>()
        let _fm: FileManager = FileManager.default

        // walk app data files
        guard let _enumerator: FileManager.DirectoryEnumerator = _fm.enumerator(at: rootURL, includingPropertiesForKeys: nil)
        else
        {
            return _foundPaths
        }

        for case let _fileURL as URL in _enumerator
        {
            if _fileURL.pathExtension.lowercased() != "json"
            {
                continue
            }

            // decode json file
            let _data: Data
            do
            {
                _data = try Data(contentsOf: _fileURL)
            }
            catch
            {
                // ignore read failure
                continue
            }

            // parse json object
            let _jsonObject: Any
            do
            {
                _jsonObject = try JSONSerialization.jsonObject(with: _data)
            }
            catch
            {
                // ignore parse failure
                continue
            }

            extractMediaPaths(from: _jsonObject, into: &_foundPaths)
        }

        return _foundPaths
    }

    // find media paths inside json
    private static func extractMediaPaths(from object: Any, into set: inout Set<String>)
    {
        if let _dict = object as? [String: Any]
        {
            for (_key, _value) in _dict
            {
                // handle media path keys
                let _isMediaPathKey: Bool = _key == "termMediaPath" || _key == "definitionMediaPath"
                if _isMediaPathKey
                {
                    if let _pathStr: String = _value as? String
                    {
                        let _path: String = URL(fileURLWithPath: _pathStr).standardizedFileURL.path
                        set.insert(_path)
                    }
                }
                else
                {
                    // recurse into nested value
                    extractMediaPaths(from: _value, into: &set)
                }
            }
        }
        else if let _arr = object as? [Any]
        {
            // walk array values
            for _item in _arr
            {
                extractMediaPaths(from: _item, into: &set)
            }
        }
    }
}
