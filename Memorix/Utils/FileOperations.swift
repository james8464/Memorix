import Foundation

public class FileOperations
{
    public static func copyItem(from source: URL, to destination: URL) throws
    {
        try FileManager.default.copyItem(at: source, to: destination)
    }

    public static func moveItem(from source: URL, to destination: URL) throws
    {
        try FileManager.default.moveItem(at: source, to: destination)
    }

    public static func fileExists(atPath path: String) -> Bool
    {
        return FileManager.default.fileExists(atPath: path)
    }

    public static func fileExists(at url: URL) -> Bool
    {
        return FileManager.default.fileExists(atPath: url.path)
    }

    // creates parent dirs too if needed
    public static func createDirectoryIfNeeded(at url: URL) throws
    {
        try FileManager.default.createDirectory(
            at: url,
            withIntermediateDirectories: true,
            attributes: nil
        )
    }

    // only removes if it actually exists
    public static func safeRemoveItem(at url: URL) throws
    {
        if FileManager.default.fileExists(atPath: url.path)
        {
            try FileManager.default.removeItem(at: url)
        }
    }

    public static func contentsOfDirectory(at url: URL) throws -> [URL]
    {
        return try FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: nil,
            options: []
        )
    }

    public static func contentsOfDirectory(
        at url: URL,
        includingPropertiesForKeys keys: [URLResourceKey]?,
        options mask: FileManager.DirectoryEnumerationOptions
    ) throws -> [URL]
    {
        return try FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: keys,
            options: mask
        )
    }

    public static func createTemporaryDirectory() throws -> URL
    {
        return try FileManager.default.url(
            for: .itemReplacementDirectory,
            in: .userDomainMask,
            appropriateFor: FileManager.default.temporaryDirectory,
            create: true
        )
    }

    public static func documentsDirectory() -> URL
    {
        guard let _url = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        ).first
        else
        {
            // fallback - shouldn't happen but just in case
            return FileManager.default.temporaryDirectory
        }
        return _url
    }

    // where we store app data
    public static func applicationSupportDirectory() -> URL
    {
        guard let _url = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first
        else
        {
            // fallback to documents if this somehow fails
            return documentsDirectory()
        }
        return _url
    }

    public static func attributesOfItem(atPath path: String) throws -> [FileAttributeKey: Any]
    {
        return try FileManager.default.attributesOfItem(atPath: path)
    }
}
