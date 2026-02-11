import Foundation
import AppKit
import AVFoundation
import AVKit


class MediaCache
{
    private var imageCache: [String: NSImage] = [:]
    private var audioCache: [String: AVAudioPlayer] = [:]
    private var videoCache: [String: AVPlayer] = [:]
    private var mediaTypeCache: [String: MediaType] = [:]
    private var loadingPaths: Set<String> = []


    enum MediaType
    {
        case image
        case audio
        case video
    }

    static let shared = MediaCache()

    // constructor
    private init()
    {
    }

    // processes preload media
    func preloadMedia(paths: [String]) //OBJECTIVE FC-4.5
    {
        clear()

        let _limitedPaths: [String] = Array(paths.prefix(25))
        let _imageExtensions: [String] = ["png", "jpg", "jpeg", "gif", "heic"]
        let _audioExtensions: [String] = ["mp3", "m4a", "wav", "aiff"]
        let _videoExtensions: [String] = ["mp4", "mov", "m4v"]

        DispatchQueue.main.async
        {
            for _path in _limitedPaths
            {
                if _path.isEmpty
                {
                    continue
                }
                self.loadingPaths.insert(_path)
            }
        }

        DispatchQueue.global(qos: .userInitiated).async
        {
            for _path in _limitedPaths
            {
                if _path.isEmpty || !FileManager.default.fileExists(atPath: _path)
                {
                    DispatchQueue.main.async
                    {
                        self.loadingPaths.remove(_path)
                    }
                    continue
                }

                let _url: URL = URL(fileURLWithPath: _path)
                let _ext: String = _url.pathExtension.lowercased()
                var _image: NSImage? = nil
                var _audioPlayer: AVAudioPlayer? = nil
                var _videoPlayer: AVPlayer? = nil
                var _mediaType: MediaType? = nil

                if _imageExtensions.contains(_ext)
                {
                    _image = NSImage(contentsOf: _url)
                    if _image != nil
                    {
                        _mediaType = .image
                    }
                }
                else if _audioExtensions.contains(_ext)
                {
                    do
                    {
                        let _player: AVAudioPlayer = try AVAudioPlayer(contentsOf: _url)
                        _player.prepareToPlay()
                        _audioPlayer = _player
                        _mediaType = .audio
                    }
                    catch
                    {
                    }
                }
                else if _videoExtensions.contains(_ext)
                {
                    _videoPlayer = AVPlayer(url: _url)
                    _mediaType = .video
                }

                DispatchQueue.main.async
                {
                    if let _image = _image
                    {
                        self.imageCache[_path] = _image
                    }
                    if let _audioPlayer = _audioPlayer
                    {
                        self.audioCache[_path] = _audioPlayer
                    }
                    if let _videoPlayer = _videoPlayer
                    {
                        self.videoCache[_path] = _videoPlayer
                    }
                    if let _mediaType = _mediaType
                    {
                        self.mediaTypeCache[_path] = _mediaType
                    }

                    self.loadingPaths.remove(_path)
                }
            }
        }
    }

    // gets image
    func getImage(for path: String?) -> NSImage?
    {
        guard let _path = path else
        {
            return nil
        }
        return imageCache[_path]
    }


    // gets audio player
    func getAudioPlayer(for path: String?) -> AVAudioPlayer?
    {
        guard let _path = path else
        {
            return nil
        }
        return audioCache[_path]
    }

    // gets video player
    func getVideoPlayer(for path: String?) -> AVPlayer?
    {
        guard let _path = path else
        {
            return nil
        }
        return videoCache[_path]
    }

    // gets media type
    func getMediaType(for path: String?) -> MediaType?
    {
        guard let _path = path else
        {
            return nil
        }
        return mediaTypeCache[_path]
    }

    // checks whether is cached
    func isCached(_ path: String?) -> Bool
    {
        guard let _path = path else
        {
            return false
        }
        let _hasImage: Bool = imageCache[_path] != nil
        let _hasAudio: Bool = audioCache[_path] != nil
        let _hasVideo: Bool = videoCache[_path] != nil
        return _hasImage || _hasAudio || _hasVideo
    }

    // checks whether is loading
    func isLoading(path: String?) -> Bool
    {
        guard let _path = path else
        {
            return false
        }
        return loadingPaths.contains(_path)
    }


    // clears this section
    func clear()
    {
        for _audioPlayer in audioCache.values
        {
            _audioPlayer.stop()
        }
        for _videoPlayer in videoCache.values
        {
            _videoPlayer.pause()
        }

        imageCache.removeAll()
        audioCache.removeAll()
        videoCache.removeAll()
        mediaTypeCache.removeAll()
        loadingPaths.removeAll()
    }

    // processes handle memory warning
    func handleMemoryWarning()
    {
        clear()
    }
}
