import Foundation

// common file system helpers
public enum FileOperations
{
    // handles
    public static func copyItem(from source: URL, to destination: URL) throws
    {
        try FileManager.default.copyItem(at: source, to: destination)
    }

    // handles
    public static func moveItem(from source: URL, to destination: URL) throws
    {
        try FileManager.default.moveItem(at: source, to: destination)
    }

    // handles
    public static func fileExists(atPath path: String) -> Bool
    {
        FileManager.default.fileExists(atPath: path)
    }


    // handles
    public static func fileExists(at url: URL) -> Bool
    {
        FileManager.default.fileExists(atPath: url.path)
    }

    // handles
    public static func createDirectoryIfNeeded(at url: URL) throws
    {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: nil)
    }

    // handles
    public static func safeRemoveItem(at url: URL) throws
    {
        if FileManager.default.fileExists(atPath: url.path)
        {
            try FileManager.default.removeItem(at: url)
        }
    }

    // handles
    public static func contentsOfDirectory(at url: URL, includingPropertiesForKeys keys: [URLResourceKey]?, options mask: FileManager.DirectoryEnumerationOptions) throws -> [URL]
    {
        try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: keys, options: mask)
    }

    // handles
    public static func documentsDirectory() -> URL
    {
        guard let _url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        else
        {
            return URL(fileURLWithPath: "/")
        }
        return _url
    }


    // app support storage location
    public static func applicationSupportDirectory() -> URL
    {
        guard let _url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else
        {
            return URL(fileURLWithPath: "/")
        }
        return _url
    }

    // handles
    public static func attributesOfItem(atPath path: String) throws -> [FileAttributeKey: Any]
    {
        try FileManager.default.attributesOfItem(atPath: path)
    }
}
