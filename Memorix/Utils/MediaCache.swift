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

    private init() {}

    func preloadMedia(paths: [String]) {
        clear()
        let limitedPaths: [String] = Array(paths.prefix(25))
        let imageExtensions: [String] = ["png", "jpg", "jpeg", "gif", "heic"]
        let audioExtensions: [String] = ["mp3", "m4a", "wav", "aiff"]
        let videoExtensions: [String] = ["mp4", "mov", "m4v"]

        DispatchQueue.main.async {
            for path in limitedPaths where !path.isEmpty {
                self.loadingPaths.insert(path)
            }
        }

        DispatchQueue.global(qos: .userInitiated).async {
            for path in limitedPaths {
                guard !path.isEmpty, FileManager.default.fileExists(atPath: path) else {
                    DispatchQueue.main.async { self.loadingPaths.remove(path) }
                    continue
                }

                let url: URL = URL(fileURLWithPath: path)
                let ext: String = url.pathExtension.lowercased()

                if imageExtensions.contains(ext) {
                    if let image: NSImage = NSImage(contentsOf: url) {
                        DispatchQueue.main.async {
                            self.imageCache[path] = image
                            self.mediaTypeCache[path] = .image
                            self.loadingPaths.remove(path)
                        }
                    } else {
                        DispatchQueue.main.async { self.loadingPaths.remove(path) }
                    }
                } else if audioExtensions.contains(ext) {
                    do {
                        let player: AVAudioPlayer = try AVAudioPlayer(contentsOf: url)
                        player.prepareToPlay()
                        DispatchQueue.main.async {
                            self.audioCache[path] = player
                            self.mediaTypeCache[path] = .audio
                            self.loadingPaths.remove(path)
                        }
                    } catch {
                        DispatchQueue.main.async { self.loadingPaths.remove(path) }
                    }
                } else if videoExtensions.contains(ext) {
                    let player: AVPlayer = AVPlayer(url: url)
                    DispatchQueue.main.async {
                        self.videoCache[path] = player
                        self.mediaTypeCache[path] = .video
                        self.loadingPaths.remove(path)
                    }
                } else {
                    DispatchQueue.main.async { self.loadingPaths.remove(path) }
                }
            }
        }
    }

    func getImage(for path: String?) -> NSImage? {
        guard let path = path else { return nil }
        return imageCache[path]
    }

    func getAudioPlayer(for path: String?) -> AVAudioPlayer? {
        guard let path = path else { return nil }
        return audioCache[path]
    }

    func getVideoPlayer(for path: String?) -> AVPlayer? {
        guard let path = path else { return nil }
        return videoCache[path]
    }

    func getMediaType(for path: String?) -> MediaType? {
        guard let path = path else { return nil }
        return mediaTypeCache[path]
    }

    func isCached(_ path: String?) -> Bool {
        guard let path = path else { return false }
        return imageCache[path] != nil || audioCache[path] != nil || videoCache[path] != nil
    }

    func isLoading(path: String?) -> Bool {
        guard let path = path else { return false }
        return loadingPaths.contains(path)
    }

    func clear() {
        audioCache.values.forEach { $0.stop() }
        videoCache.values.forEach { $0.pause() }
        imageCache.removeAll()
        audioCache.removeAll()
        videoCache.removeAll()
        mediaTypeCache.removeAll()
        loadingPaths.removeAll()
    }

    func handleMemoryWarning() {
        clear()
    }
}

