import SwiftUI
import AVFoundation
import AVKit
import AppKit

struct MediaDisplayView: View { //OBJECTIVE FC-4.5
    let mediaPath: String?
    let context: MediaContext

    enum MediaContext {
        case term, definition
    }

    @State private var mediaType: MediaType? = nil
    @State private var image: NSImage? = nil
    @State private var isLoading: Bool = false
    @State private var loadError: Bool = false

    @State private var audioPlayer: AVAudioPlayer? = nil
    @State private var isPlaying: Bool = false
    @State private var videoPlayer: AVPlayer? = nil
    @State private var showVideoPlayer: Bool = false
    @State private var currentLoadingPath: String? = nil

    enum MediaType {
        case image, audio, video
    }

    // constructor
    init(mediaPath: String?, context: MediaContext) {
        self.mediaPath = mediaPath
        self.context = context
        print("[MediaDisplayView] Initialised with path: \(mediaPath ?? "nil"), context: \(context)")
        if let path = mediaPath, !path.isEmpty {
            _isLoading = State(initialValue: true)
        }
    }

    var body: some View {
        Group {
            if let path = mediaPath, !path.isEmpty {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(AppColours.primaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 100)
                } else if loadError {
                    Image(systemName: "photo")
                        .font(.system(size: 32))
                        .foregroundStyle(AppColours.tertiaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 100)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                .fill(AppColours.inputBackground)
                        )
                        .accessibilityLabel("Media unavailable")
                } else {
                    mediaContentView
                }
            } else {
                Color.clear.frame(height: 0)
            }
        }
        .task(id: mediaPath) {
            if currentLoadingPath != mediaPath {
                resetMedia()
                currentLoadingPath = mediaPath
                loadFromCacheOrDetect()
            }
        }
    }

    @ViewBuilder
    private var mediaContentView: some View {
        switch mediaType {
        case .image: imageView
        case .audio: audioView
        case .video: videoView
        case .none: EmptyView()
        }
    }

    private var imageView: some View {
        Group {
            if let img = image {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 300, minHeight: 100, maxHeight: 200)
                    .clipShape(ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true))
                    .shadow(color: AppColours.textShadowColor.opacity(0.3), radius: 8, x: 0, y: 4)
                    .accessibilityLabel(context == .term ? "Term image" : "Definition image")
            } else {
                Color.clear.frame(height: 100)
            }
        }
    }

    private var audioView: some View {
        HStack(spacing: 12) {
            Button(action: toggleAudioPlayback) {
                Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(AppColours.primaryText)
            }
            .buttonStyle(.plain)
            .frame(width: 44, height: 44)
            .accessibilityLabel(isPlaying ? "Pause audio" : "Play audio")
            .accessibilityHint("Press to play or pause the audio")

            VStack(alignment: .leading, spacing: 4) {
                Text("Audio")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppColours.secondaryText)
                if let player = audioPlayer {
                    Text(formatDuration(player.duration))
                        .font(.caption2)
                        .foregroundStyle(AppColours.tertiaryText)
                }
            }
            Spacer()
        }
        .padding(12)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                .fill(AppColours.inputBackground)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                .stroke(AppColours.borderColor, lineWidth: 1)
        )
        .frame(maxWidth: 300)
    }


    private var videoView: some View {
        VStack(spacing: 8) {
            if showVideoPlayer, let player = videoPlayer {
                VideoPlayer(player: player)
                    .frame(maxWidth: 300)
                    .frame(height: 200)
                    .clipShape(ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true))
                    .onAppear { player.play() }
                    .onDisappear { player.pause() }
            } else {
                ZStack {
                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                        .fill(AppColours.inputBackground)
                        .frame(maxWidth: 300)
                        .frame(height: 200)

                    VStack(spacing: 8) {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(AppColours.primaryText)
                        Text("Video")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AppColours.secondaryText)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Play video")
                }
                .contentShape(Rectangle())
                .onTapGesture { showVideoPlayer = true }
            }
        }
    }


    // loads from cache or detect
    private func loadFromCacheOrDetect() {
        let _tempPath = mediaPath
        if !(_tempPath == nil)
        {
            return
        }
        let path = _tempPath!
        if !(!path.isEmpty)
        {
            return
        }

        if let cachedImage = MediaCache.shared.getImage(for: path) {
            DispatchQueue.main.async {
                self.mediaType = .image
                self.image = cachedImage
                self.isLoading = false
                self.loadError = false
            }
            return
        }

        if let cachedAudio = MediaCache.shared.getAudioPlayer(for: path) {
            DispatchQueue.main.async {
                self.mediaType = .audio
                self.audioPlayer = cachedAudio
                self.isLoading = false
                self.loadError = false
            }
            return
        }

        if let cachedVideo = MediaCache.shared.getVideoPlayer(for: path) {
            DispatchQueue.main.async {
                self.mediaType = .video
                self.videoPlayer = cachedVideo
                self.isLoading = false
                self.loadError = false
            }
            return
        }

        if MediaCache.shared.isLoading(path: path) {
            DispatchQueue.main.async {
                self.isLoading = true
                self.loadError = false
            }

            Task {
                var attempts = 0
                let maxAttempts = 10

                while attempts < maxAttempts {
                    if let cachedImage = MediaCache.shared.getImage(for: path) {
                        await MainActor.run {
                            self.mediaType = .image
                            self.image = cachedImage
                            self.isLoading = false
                            self.loadError = false
                        }
                        return
                    }

                    if let cachedAudio = MediaCache.shared.getAudioPlayer(for: path) {
                        await MainActor.run {
                            self.mediaType = .audio
                            self.audioPlayer = cachedAudio
                            self.isLoading = false
                            self.loadError = false
                        }
                        return
                    }

                    if let cachedVideo = MediaCache.shared.getVideoPlayer(for: path) {
                        await MainActor.run {
                            self.mediaType = .video
                            self.videoPlayer = cachedVideo
                            self.isLoading = false
                            self.loadError = false
                        }
                        return
                    }

                    if !MediaCache.shared.isLoading(path: path) { break }

                    attempts += 1
                    do {
                        try await Task.sleep(nanoseconds: 100_000_000)
                    }
                    catch {
                    }
                }

                await MainActor.run { self.detectAndLoadMedia() }
            }
            return
        }

        detectAndLoadMedia()
    }

    // processes detect and load media
    private func detectAndLoadMedia() {
        guard let path = mediaPath, !path.isEmpty else {
            print("[MediaDisplayView] No media path provided")
            return
        }

        let fileURL = URL(fileURLWithPath: path)
        let fileExists = FileManager.default.fileExists(atPath: path)
        print("[MediaDisplayView] Checking file at path: \(path)")
        print("[MediaDisplayView] File exists: \(fileExists)")

        guard fileExists else {
            print("[MediaDisplayView] File does not exist, showing error")
            DispatchQueue.main.async {
                self.mediaType = nil
                self.isLoading = false
                self.loadError = true
            }
            return
        }

        let fileExtension = fileURL.pathExtension.lowercased()
        print("[MediaDisplayView] File extension: \(fileExtension)")

        isLoading = true
        loadError = false

        let imageExtensions = ["png", "jpg", "jpeg", "gif", "heic"] //OBJECTIVE FC-4.4
        let audioExtensions = ["mp3", "m4a", "wav", "aiff"]
        let videoExtensions = ["mp4", "mov", "m4v"]

        DispatchQueue.global(qos: .userInitiated).async {
            if imageExtensions.contains(fileExtension) {
                print("[MediaDisplayView] Detected image type")
                DispatchQueue.main.async {
                    self.mediaType = .image
                    self.loadImage(from: fileURL)
                }
            } else if audioExtensions.contains(fileExtension) {
                print("[MediaDisplayView] Detected audio type")
                DispatchQueue.main.async {
                    self.mediaType = .audio
                    self.loadAudio(from: fileURL)
                }
            } else if videoExtensions.contains(fileExtension) {
                print("[MediaDisplayView] Detected video type")
                DispatchQueue.main.async {
                    self.mediaType = .video
                    self.loadVideo(from: fileURL)
                }
            } else {
                print("[MediaDisplayView] Unknown file type")
                DispatchQueue.main.async {
                    self.mediaType = nil
                    self.isLoading = false
                    self.loadError = true
                }
            }
        }
    }

    // loads image
    private func loadImage(from url: URL) {
        print("[MediaDisplayView] Loading image from: \(url.path)")
        if let img = NSImage(contentsOf: url) {
            print("[MediaDisplayView] Image loaded successfully, size: \(img.size)")
            image = img
            isLoading = false
            loadError = false
        } else {
            print("[MediaDisplayView] Failed to load image")
            isLoading = false
            loadError = true
        }
    }


    // loads audio
    private func loadAudio(from url: URL) {
        do {
            let _player = try AVAudioPlayer(contentsOf: url)
            _player.prepareToPlay()
            audioPlayer = _player
            isLoading = false
            loadError = false
        }
        catch {
            isLoading = false
            loadError = true
        }
    }

    // loads video
    private func loadVideo(from url: URL) {
        let player = AVPlayer(url: url)
        videoPlayer = player
        isLoading = false
        loadError = false
    }


    // processes toggle audio playback
    private func toggleAudioPlayback() {
        let _tempPlayer = audioPlayer
        if !(_tempPlayer == nil)
        {
            return
        }
        let _player = _tempPlayer!

        if isPlaying {
            _player.pause()
            isPlaying = false
        } else {
            _player.play()
            isPlaying = true

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                if !_player.isPlaying && self.isPlaying {
                    self.isPlaying = false
                }
            }
        }
    }

    // resets media
    private func resetMedia() {
        print("[MediaDisplayView] Resetting media state")
        audioPlayer?.stop()
        audioPlayer = nil
        videoPlayer?.pause()
        videoPlayer = nil
        image = nil
        mediaType = nil
        isPlaying = false
        showVideoPlayer = false
        loadError = false
    }

    // processes format duration
    private func formatDuration(_ duration: TimeInterval) -> String {
        let _minutes = Int(duration) / 60
        let _seconds = Int(duration) % 60
        return String(format: "%d:%02d", _minutes, _seconds)
    }
}
