import SwiftUI
import AVFoundation
import AVKit
import AppKit

struct MediaDisplayView: View //OBJECTIVE FC-4.5
{
    let mediaPath: String?
    let context: MediaContext

    enum MediaContext
    {
        case term
        case definition
    }

    enum MediaType
    {
        case image
        case audio
        case video
    }

    @State private var mediaType: MediaType? = nil
    @State private var image: NSImage? = nil
    @State private var isLoading: Bool = false
    @State private var loadError: Bool = false

    @State private var audioPlayer: AVAudioPlayer? = nil
    @State private var isPlaying: Bool = false
    @State private var videoPlayer: AVPlayer? = nil
    @State private var showVideoPlayer: Bool = false
    @State private var isVideoPlaying: Bool = false

    private var mediaTypeFromPath: MediaType?
    {
        guard let _path = mediaPath, !_path.isEmpty
        else
        {
            return nil
        }

        let _url: URL = URL(fileURLWithPath: _path)
        let _extension: String = _url.pathExtension.lowercased()
        let _imageExtensions: [String] = ["png", "jpg", "jpeg", "gif", "heic"] //OBJECTIVE FC-4.4
        let _audioExtensions: [String] = ["mp3", "m4a", "wav", "aiff"]
        let _videoExtensions: [String] = ["mp4", "mov", "m4v"]

        if _imageExtensions.contains(_extension)
        {
            return .image
        }
        else if _audioExtensions.contains(_extension)
        {
            return .audio
        }
        else if _videoExtensions.contains(_extension)
        {
            return .video
        }

        return nil
    }

    private var preferredHeight: CGFloat
    {
        let _resolvedType: MediaType? = mediaType ?? mediaTypeFromPath
        if _resolvedType == .audio
        {
            return 72
        }
        if _resolvedType == nil
        {
            return 0
        }
        return 200
    }

    var body: some View
    {
        Group
        {
            if preferredHeight == 0
            {
                Color.clear.frame(height: 0)
            }
            else if isLoading
            {
                loadingView
            }
            else if loadError
            {
                unavailableView
            }
            else
            {
                mediaContentView
            }
        }
        .frame(maxWidth: 300)
        .frame(height: preferredHeight, alignment: .center)
        .task(id: mediaPath)
        {
            loadMediaForPath()
        }
        .onDisappear
        {
            audioPlayer?.stop()
            videoPlayer?.pause()
            isPlaying = false
            isVideoPlaying = false
        }
    }

    private var loadingView: some View
    {
        ProgressView()
            .progressViewStyle(.circular)
            .tint(AppColours.primaryText)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                    .fill(AppColours.inputBackground)
            )
    }

    private var unavailableView: some View
    {
        Image(systemName: "photo")
            .font(.system(size: 32))
            .foregroundStyle(AppColours.tertiaryText)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                    .fill(AppColours.inputBackground)
            )
            .accessibilityLabel("Media unavailable")
    }

    @ViewBuilder
    private var mediaContentView: some View
    {
        switch mediaType
        {
        case .image:
            imageView
        case .audio:
            audioView
        case .video:
            videoView
        case .none:
            Color.clear.frame(height: 0)
        }
    }

    private var imageView: some View
    {
        Group
        {
            if let _image = image
            {
                Image(nsImage: _image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipShape(ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true))
                    .shadow(color: AppColours.textShadowColor.opacity(0.3), radius: 8, x: 0, y: 4)
                    .accessibilityLabel(context == .term ? "Term image" : "Definition image")
            }
            else
            {
                unavailableView
            }
        }
    }

    private var audioView: some View
    {
        HStack(spacing: 12)
        {
            Button(action: toggleAudioPlayback)
            {
                Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(AppColours.primaryText)
            }
            .buttonStyle(.plain)
            .frame(width: 44, height: 44)
            .accessibilityLabel(isPlaying ? "Pause audio" : "Play audio")
            .accessibilityHint("Press to play or pause the audio")

            VStack(alignment: .leading, spacing: 4)
            {
                Text("Audio")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppColours.secondaryText)
                if let _player = audioPlayer
                {
                    Text(formatDuration(_player.duration))
                        .font(.caption2)
                        .foregroundStyle(AppColours.tertiaryText)
                }
            }
            Spacer()
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                .fill(AppColours.inputBackground)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                .stroke(AppColours.borderColor, lineWidth: 1)
        )
    }

    private var videoView: some View
    {
        Group
        {
            if showVideoPlayer, let _player = videoPlayer
            {
                ZStack(alignment: .bottomTrailing)
                {
                    InlineVideoPlayerView(player: _player)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipShape(ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true))

                    Button(action: toggleVideoPlayback)
                    {
                        Image(systemName: isVideoPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppColours.primaryText)
                            .frame(width: 28, height: 28)
                            .background(
                                Circle()
                                    .fill(AppColours.cardBackgroundMedium.opacity(0.92))
                            )
                            .overlay(
                                Circle()
                                    .stroke(AppColours.borderColor, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .padding(10)
                }
                .onAppear
                {
                    _player.play()
                    isVideoPlaying = true
                }
                .onDisappear
                {
                    _player.pause()
                    isVideoPlaying = false
                }
            }
            else
            {
                Button
                {
                    showVideoPlayer = true
                    if let _player = videoPlayer
                    {
                        _player.pause()
                        _player.seek(to: .zero)
                        _player.play()
                        isVideoPlaying = true
                    }
                }
                label:
                {
                    ZStack
                    {
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                            .fill(AppColours.inputBackground)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        VStack(spacing: 8)
                        {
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
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func loadMediaForPath()
    {
        resetMedia()

        guard let _path = mediaPath, !_path.isEmpty
        else
        {
            return
        }

        guard let _detectedType = mediaTypeFromPath
        else
        {
            loadError = true
            return
        }

        guard FileManager.default.fileExists(atPath: _path)
        else
        {
            loadError = true
            return
        }

        isLoading = true
        mediaType = _detectedType
        let _url: URL = URL(fileURLWithPath: _path)

        switch _detectedType
        {
        case .image:
            loadImage(from: _url)
        case .audio:
            loadAudio(from: _url)
        case .video:
            loadVideo(from: _url)
        }
    }

    private func loadImage(from url: URL)
    {
        if let _image = MediaCache.shared.getImage(for: url.path)
        {
            image = _image
            isLoading = false
            loadError = false
            return
        }

        if let _image = NSImage(contentsOf: url)
        {
            image = _image
            isLoading = false
            loadError = false
            return
        }

        isLoading = false
        loadError = true
    }

    private func loadAudio(from url: URL)
    {
        if let _player = MediaCache.shared.getAudioPlayer(for: url.path)
        {
            audioPlayer = _player
            isLoading = false
            loadError = false
            return
        }

        do
        {
            let _player = try AVAudioPlayer(contentsOf: url)
            _player.prepareToPlay()
            audioPlayer = _player
            isLoading = false
            loadError = false
        }
        catch
        {
            isLoading = false
            loadError = true
        }
    }

    private func loadVideo(from url: URL)
    {
        if let _player = MediaCache.shared.getVideoPlayer(for: url.path)
        {
            videoPlayer = _player
            isLoading = false
            loadError = false
            return
        }

        videoPlayer = AVPlayer(url: url)
        isLoading = false
        loadError = false
    }

    private func toggleAudioPlayback()
    {
        guard let _player = audioPlayer
        else
        {
            return
        }

        if isPlaying
        {
            _player.pause()
            isPlaying = false
        }
        else
        {
            _player.play()
            isPlaying = true

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1)
            {
                if !_player.isPlaying && self.isPlaying
                {
                    self.isPlaying = false
                }
            }
        }
    }

    private func toggleVideoPlayback()
    {
        guard let _player = videoPlayer
        else
        {
            return
        }

        if isVideoPlaying
        {
            _player.pause()
            isVideoPlaying = false
        }
        else
        {
            _player.play()
            isVideoPlaying = true
        }
    }

    private func resetMedia()
    {
        audioPlayer?.stop()
        audioPlayer = nil
        videoPlayer?.pause()
        videoPlayer = nil
        image = nil
        mediaType = nil
        isPlaying = false
        showVideoPlayer = false
        isVideoPlaying = false
        isLoading = false
        loadError = false
    }

    private func formatDuration(_ duration: TimeInterval) -> String
    {
        let _minutes: Int = Int(duration) / 60
        let _seconds: Int = Int(duration) % 60
        return String(format: "%d:%02d", _minutes, _seconds)
    }
}

private struct InlineVideoPlayerView: NSViewRepresentable
{
    let player: AVPlayer

    func makeNSView(context: Context) -> AVPlayerView
    {
        let _view = AVPlayerView()
        _view.controlsStyle = .none
        _view.videoGravity = .resizeAspect
        _view.showsFullScreenToggleButton = false
        _view.player = player
        return _view
    }

    func updateNSView(_ nsView: AVPlayerView, context: Context)
    {
        nsView.player = player
    }
}
