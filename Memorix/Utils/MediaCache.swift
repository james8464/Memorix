// humanised

import Foundation
import AppKit
import AVFoundation
import AVKit

// cache for preloaded media to avoid reloading on each display
class MediaCache
{
    private var _imageCache: [String: NSImage] = [:]
    private var _audioCache: [String: AVAudioPlayer] = [:]
    private var _videoCache: [String: AVPlayer] = [:]
    private var _mediaTypeCache: [String: MediaType] = [:]
    private var _loadingPaths: Set<String> = []
    
    enum MediaType
    {
        case image
        case audio
        case video
    }
    
    static let shared = MediaCache()
    
    private init() {}
    
    // preload all media from paths
    func preloadMedia(paths: [String])
    {
        // clear existing cache before loading new media
        clear()
        
        // simple limit: only cache first 25 items to save memory
        let _limitedPaths = Array(paths.prefix(25))
        
        let _imageExtensions = ["png", "jpg", "jpeg", "gif", "heic"]
        let _audioExtensions = ["mp3", "m4a", "wav", "aiff"]
        let _videoExtensions = ["mp4", "mov", "m4v"]
        
        // mark all paths as loading
        DispatchQueue.main.async
        {
            for _path in _limitedPaths
            {
                if !_path.isEmpty
                {
                    self._loadingPaths.insert(_path)
                }
            }
        }
        
        DispatchQueue.global(qos: .userInitiated).async
        {
            for _path in _limitedPaths
            {
                guard !_path.isEmpty,
                      FileManager.default.fileExists(atPath: _path) else
                {
                    DispatchQueue.main.async
                    {
                        self._loadingPaths.remove(_path)
                    }
                    continue
                }
                
                let _url = URL(fileURLWithPath: _path)
                let _ext = _url.pathExtension.lowercased()
                
                if _imageExtensions.contains(_ext)
                {
                    if let _image = NSImage(contentsOf: _url)
                    {
                        DispatchQueue.main.async
                        {
                            self._imageCache[_path] = _image
                            self._mediaTypeCache[_path] = .image
                            self._loadingPaths.remove(_path)
                        }
                    }
                    else
                    {
                        DispatchQueue.main.async
                        {
                            self._loadingPaths.remove(_path)
                        }
                    }
                }
                else if _audioExtensions.contains(_ext)
                {
                    do
                    {
                        let _player = try AVAudioPlayer(contentsOf: _url)
                        _player.prepareToPlay()
                        DispatchQueue.main.async
                        {
                            self._audioCache[_path] = _player
                            self._mediaTypeCache[_path] = .audio
                            self._loadingPaths.remove(_path)
                        }
                    }
                    catch
                    {
                        DispatchQueue.main.async
                        {
                            self._loadingPaths.remove(_path)
                        }
                    }
                }
                else if _videoExtensions.contains(_ext)
                {
                    let _player = AVPlayer(url: _url)
                    DispatchQueue.main.async
                    {
                        self._videoCache[_path] = _player
                        self._mediaTypeCache[_path] = .video
                        self._loadingPaths.remove(_path)
                    }
                }
                else
                {
                    DispatchQueue.main.async
                    {
                        self._loadingPaths.remove(_path)
                    }
                }
            }
        }
    }
    
    // get preloaded image
    func getImage(for path: String?) -> NSImage?
    {
        guard let _path = path else { return nil }
        return _imageCache[_path]
    }
    
    // get preloaded audio player
    func getAudioPlayer(for path: String?) -> AVAudioPlayer?
    {
        guard let _path = path else { return nil }
        return _audioCache[_path]
    }
    
    // get preloaded video player
    func getVideoPlayer(for path: String?) -> AVPlayer?
    {
        guard let _path = path else { return nil }
        return _videoCache[_path]
    }
    
    // get media type
    func getMediaType(for path: String?) -> MediaType?
    {
        guard let _path = path else { return nil }
        return _mediaTypeCache[_path]
    }
    
    // check if media is cached
    func isCached(_ path: String?) -> Bool
    {
        guard let _path = path else { return false }
        return _imageCache[_path] != nil || 
               _audioCache[_path] != nil || 
               _videoCache[_path] != nil
    }
    
    // check if media is currently being loaded
    func isLoading(path: String?) -> Bool
    {
        guard let _path = path else { return false }
        return _loadingPaths.contains(_path)
    }
    
    // clear cache
    func clear()
    {
        _audioCache.values.forEach { $0.stop() }
        _videoCache.values.forEach { $0.pause() }
        _imageCache.removeAll()
        _audioCache.removeAll()
        _videoCache.removeAll()
        _mediaTypeCache.removeAll()
        _loadingPaths.removeAll()
    }
    
    // clear cache when memory is low (simple memory pressure handling)
    func handleMemoryWarning()
    {
        clear()
    }
}

