import Foundation
import AppKit
import AVFoundation
import AVKit


class MediaCache {
    private var imageCache: [String: NSImage] = [:]
    private var audioCache: [String: AVAudioPlayer] = [:]
    private var videoCache: [String: AVPlayer] = [:]
    private var mediaTypeCache: [String: MediaType] = [:]
    private var loadingPaths: Set<String> = []


    enum MediaType {
        case image, audio, video
    }

    static let shared = MediaCache()

    // constructor
    private init() {}

    // processes preload media
    func preloadMedia(paths: [String]) {
        clear()
        let _limitedPaths: [String] = Array(paths.prefix(25))
        let _imageExtensions: [String] = ["png", "jpg", "jpeg", "gif", "heic"]
        let _audioExtensions: [String] = ["mp3", "m4a", "wav", "aiff"]
        let _videoExtensions: [String] = ["mp4", "mov", "m4v"]

        DispatchQueue.main.async {
            for _path in _limitedPaths where !_path.isEmpty {
                self.loadingPaths.insert(_path)
            }
        }

        DispatchQueue.global(qos: .userInitiated).async {
            for _path in _limitedPaths {
                guard !_path.isEmpty, FileManager.default.fileExists(atPath: _path) else {
                    DispatchQueue.main.async { self.loadingPaths.remove(_path) }
                    continue
                }

                let _url: URL = URL(fileURLWithPath: _path)
                let _ext: String = _url.pathExtension.lowercased()

                if _imageExtensions.contains(_ext) {
                    if let _image: NSImage = NSImage(contentsOf: _url) {
                        DispatchQueue.main.async {
                            self.imageCache[_path] = _image
                            self.mediaTypeCache[_path] = .image
                            self.loadingPaths.remove(_path)
                        }
                    } else {
                        DispatchQueue.main.async { self.loadingPaths.remove(_path) }
                    }
                } else if _audioExtensions.contains(_ext) {
                    do {
                        let _player: AVAudioPlayer = try AVAudioPlayer(contentsOf: _url)
                        _player.prepareToPlay()
                        DispatchQueue.main.async {
                            self.audioCache[_path] = _player
                            self.mediaTypeCache[_path] = .audio
                            self.loadingPaths.remove(_path)
                        }
                    }
                    catch {
                        DispatchQueue.main.async { self.loadingPaths.remove(_path) }
                    }
                } else if _videoExtensions.contains(_ext) {
                    let _player: AVPlayer = AVPlayer(url: _url)
                    DispatchQueue.main.async {
                        self.videoCache[_path] = _player
                        self.mediaTypeCache[_path] = .video
                        self.loadingPaths.remove(_path)
                    }
                } else {
                    DispatchQueue.main.async { self.loadingPaths.remove(_path) }
                }
            }
        }
    }

    // gets image
    func getImage(for path: String?) -> NSImage? {
        guard let path = path else
        {
            return nil
        }
        return imageCache[path]
    }


    // gets audio player
    func getAudioPlayer(for path: String?) -> AVAudioPlayer? {
        guard let path = path else
        {
            return nil
        }
        return audioCache[path]
    }

    // gets video player
    func getVideoPlayer(for path: String?) -> AVPlayer? {
        guard let path = path else
        {
            return nil
        }
        return videoCache[path]
    }

    // gets media type
    func getMediaType(for path: String?) -> MediaType? {
        guard let path = path else
        {
            return nil
        }
        return mediaTypeCache[path]
    }

    // checks whether is cached
    func isCached(_ path: String?) -> Bool {
        guard let path = path else
        {
            return false
        }
        return imageCache[path] != nil || audioCache[path] != nil || videoCache[path] != nil
    }

    // checks whether is loading
    func isLoading(path: String?) -> Bool {
        guard let path = path else
        {
            return false
        }
        return loadingPaths.contains(path)
    }


    // clears this section
    func clear() {
        audioCache.values.forEach { $0.stop() }
        videoCache.values.forEach { $0.pause() }
        imageCache.removeAll()
        audioCache.removeAll()
        videoCache.removeAll()
        mediaTypeCache.removeAll()
        loadingPaths.removeAll()
    }

    // processes handle memory warning
    func handleMemoryWarning() {
        clear()
    }
}
