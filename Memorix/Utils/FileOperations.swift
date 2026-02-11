import Foundation

// common file system helpers
public enum FileOperations //OBJECTIVE FS-5.5
{
    // processes copy item
    public static func copyItem(from source: URL, to destination: URL) throws
    {
        try FileManager.default.copyItem(at: source, to: destination)
    }

    // processes move item
    public static func moveItem(from source: URL, to destination: URL) throws
    {
        try FileManager.default.moveItem(at: source, to: destination)
    }

    // processes file exists
    public static func fileExists(atPath path: String) -> Bool
    {
        FileManager.default.fileExists(atPath: path)
    }


    // processes file exists
    public static func fileExists(at url: URL) -> Bool
    {
        FileManager.default.fileExists(atPath: url.path)
    }

    // creates directory if needed
    public static func createDirectoryIfNeeded(at url: URL) throws
    {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: nil)
    }

    // processes safe remove item
    public static func safeRemoveItem(at url: URL) throws
    {
        if FileManager.default.fileExists(atPath: url.path)
        {
            try FileManager.default.removeItem(at: url)
        }
    }

    // processes contents of directory
    public static func contentsOfDirectory(at url: URL, includingPropertiesForKeys keys: [URLResourceKey]?, options mask: FileManager.DirectoryEnumerationOptions) throws -> [URL]
    {
        try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: keys, options: mask)
    }

    // processes documents directory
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

    // processes attributes of item
    public static func attributesOfItem(atPath path: String) throws -> [FileAttributeKey: Any]
    {
        try FileManager.default.attributesOfItem(atPath: path)
    }
}
