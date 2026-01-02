// humanised

import SwiftUI
import AVFoundation
import AVKit
import AppKit

struct MediaDisplayView: View
{
    let mediaPath: String?
    let context: MediaContext
    
    enum MediaContext
    {
        case term
        case definition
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
    
    enum MediaType
    {
        case image
        case audio
        case video
    }
    
    init(mediaPath: String?, context: MediaContext)
    {
        self.mediaPath = mediaPath
        self.context = context
        print("[MediaDisplayView] Initialized with path: \(mediaPath ?? "nil"), context: \(context)")
        if let path = mediaPath, !path.isEmpty
        {
            _isLoading = State(initialValue: true)
        }
    }
    
    var body: some View
    {
        Group
        {
            if let path = mediaPath, !path.isEmpty
            {
                if isLoading
                {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(AppColors.primaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 100)
                }
                else if loadError
                {
                    // Graceful error handling - show placeholder
                    Image(systemName: "photo")
                        .font(.system(size: 32))
                        .foregroundStyle(AppColors.tertiaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 100)
                        .background(
                            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                                .fill(AppColors.inputBackground)
                        )
                        .accessibilityLabel("Media unavailable")
                }
                else
                {
                    mediaContentView
                }
            }
            else
            {
                // Empty state - reserve minimal space to prevent layout issues
                Color.clear
                    .frame(height: 0)
            }
        }
        .task(id: mediaPath)
        {
            // only reset if path actually changed
            if currentLoadingPath != mediaPath
            {
                resetMedia()
                currentLoadingPath = mediaPath
                loadFromCacheOrDetect()
            }
        }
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
            EmptyView()
        }
    }
    
    // MARK: - Image Display
    
    private var imageView: some View
    {
        Group
        {
            if let img = image
            {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 300)
                    .frame(maxHeight: 200)
                    .frame(minHeight: 100)
                    .clipShape(ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true))
                    .shadow(color: AppColors.textShadowColor.opacity(0.3), radius: 8, x: 0, y: 4)
                    .accessibilityLabel(context == .term ? "Term image" : "Definition image")
            }
            else
            {
                // Placeholder while image is being set
                Color.clear
                    .frame(height: 100)
            }
        }
    }
    
    // MARK: - Audio Display
    
    private var audioView: some View
    {
        HStack(spacing: 12)
        {
            Button(action: toggleAudioPlayback)
            {
                Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(AppColors.primaryText)
            }
            .buttonStyle(.plain)
            .frame(width: 44, height: 44)
            .accessibilityLabel(isPlaying ? "Pause audio" : "Play audio")
            .accessibilityHint("Press to play or pause the audio")
            
            // Audio waveform placeholder or duration
            VStack(alignment: .leading, spacing: 4)
            {
                Text("Audio")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppColors.secondaryText)
                if let player = audioPlayer
                {
                    Text(formatDuration(player.duration))
                        .font(.caption2)
                        .foregroundStyle(AppColors.tertiaryText)
                }
            }
            Spacer()
        }
        .padding(12)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                .fill(AppColors.inputBackground)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                .stroke(AppColors.borderColor, lineWidth: 1)
        )
        .frame(maxWidth: 300)
    }
    
    // MARK: - Video Display
    
    private var videoView: some View
    {
        VStack(spacing: 8)
        {
            if showVideoPlayer, let player = videoPlayer
            {
                VideoPlayer(player: player)
                    .frame(maxWidth: 300)
                    .frame(height: 200)
                    .clipShape(ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true))
                    .onAppear
                    {
                        player.play()
                    }
                    .onDisappear
                    {
                        player.pause()
                    }
            }
            else
            {
                // Video thumbnail with play button
                ZStack
                {
                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                        .fill(AppColors.inputBackground)
                        .frame(maxWidth: 300)
                        .frame(height: 200)
                    
                    VStack(spacing: 8)
                    {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(AppColors.primaryText)
                        Text("Video")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AppColors.secondaryText)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Play video")
                }
                .contentShape(Rectangle())
                .onTapGesture
                {
                    showVideoPlayer = true
                }
            }
        }
    }
    
    // MARK: - Media Detection and Loading
    
    // try to load from cache first, otherwise detect and load
    private func loadFromCacheOrDetect()
    {
        guard let _path = mediaPath, !_path.isEmpty else
        {
            return
        }
        
        // check cache first
        if let _cachedImage = MediaCache.shared.getImage(for: _path)
        {
            DispatchQueue.main.async
            {
                self.mediaType = .image
                self.image = _cachedImage
                self.isLoading = false
                self.loadError = false
            }
            return
        }
        
        if let _cachedAudio = MediaCache.shared.getAudioPlayer(for: _path)
        {
            DispatchQueue.main.async
            {
                self.mediaType = .audio
                self.audioPlayer = _cachedAudio
                self.isLoading = false
                self.loadError = false
            }
            return
        }
        
        if let _cachedVideo = MediaCache.shared.getVideoPlayer(for: _path)
        {
            DispatchQueue.main.async
            {
                self.mediaType = .video
                self.videoPlayer = _cachedVideo
                self.isLoading = false
                self.loadError = false
            }
            return
        }
        
        // check if cache is currently loading this path
        if MediaCache.shared.isLoading(path: _path)
        {
            // show loading state and wait for cache
            DispatchQueue.main.async
            {
                self.isLoading = true
                self.loadError = false
            }
            
            // poll for cache completion (with timeout)
            Task
            {
                var _attempts = 0
                let _maxAttempts = 10 // 1 second max wait
                
                while _attempts < _maxAttempts
                {
                    // check if cached now
                    if let _cachedImage = MediaCache.shared.getImage(for: _path)
                    {
                        await MainActor.run
                        {
                            self.mediaType = .image
                            self.image = _cachedImage
                            self.isLoading = false
                            self.loadError = false
                        }
                        return
                    }
                    
                    if let _cachedAudio = MediaCache.shared.getAudioPlayer(for: _path)
                    {
                        await MainActor.run
                        {
                            self.mediaType = .audio
                            self.audioPlayer = _cachedAudio
                            self.isLoading = false
                            self.loadError = false
                        }
                        return
                    }
                    
                    if let _cachedVideo = MediaCache.shared.getVideoPlayer(for: _path)
                    {
                        await MainActor.run
                        {
                            self.mediaType = .video
                            self.videoPlayer = _cachedVideo
                            self.isLoading = false
                            self.loadError = false
                        }
                        return
                    }
                    
                    // check if still loading
                    if !MediaCache.shared.isLoading(path: _path)
                    {
                        // cache finished loading but media not found, fall back to async load
                        break
                    }
                    
                    _attempts += 1
                    // wait 100ms between checks
                    do
                    {
                        try await Task.sleep(nanoseconds: 100_000_000)
                    }
                    catch
                    {
                    }
                }
                
                // timeout or cache finished without media, fall back to async load
                await MainActor.run
                {
                    self.detectAndLoadMedia()
                }
            }
            return
        }
        
        // not in cache and not loading, load normally
        detectAndLoadMedia()
    }
    
    private func detectAndLoadMedia()
    {
        guard let path = mediaPath, !path.isEmpty else
        {
            print("[MediaDisplayView] No media path provided")
            return
        }
        
        let fileURL = URL(fileURLWithPath: path)
        
        // Check if file exists
        let fileExists = FileManager.default.fileExists(atPath: path)
        print("[MediaDisplayView] Checking file at path: \(path)")
        print("[MediaDisplayView] File exists: \(fileExists)")
        
        guard fileExists else
        {
            print("[MediaDisplayView] File does not exist, showing error")
            DispatchQueue.main.async
            {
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
        
        // Detect media type from extension
        let imageExtensions = ["png", "jpg", "jpeg", "gif", "heic"]
        let audioExtensions = ["mp3", "m4a", "wav", "aiff"]
        let videoExtensions = ["mp4", "mov", "m4v"]
        
        DispatchQueue.global(qos: .userInitiated).async
        {
            if imageExtensions.contains(fileExtension)
            {
                print("[MediaDisplayView] Detected image type")
                DispatchQueue.main.async
                {
                    self.mediaType = .image
                    self.loadImage(from: fileURL)
                }
            }
            else if audioExtensions.contains(fileExtension)
            {
                print("[MediaDisplayView] Detected audio type")
                DispatchQueue.main.async
                {
                    self.mediaType = .audio
                    self.loadAudio(from: fileURL)
                }
            }
            else if videoExtensions.contains(fileExtension)
            {
                print("[MediaDisplayView] Detected video type")
                DispatchQueue.main.async
                {
                    self.mediaType = .video
                    self.loadVideo(from: fileURL)
                }
            }
            else
            {
                print("[MediaDisplayView] Unknown file type")
                DispatchQueue.main.async
                {
                    self.mediaType = nil
                    self.isLoading = false
                    self.loadError = true
                }
            }
        }
    }
    
    private func loadImage(from url: URL)
    {
        print("[MediaDisplayView] Loading image from: \(url.path)")
        if let img = NSImage(contentsOf: url)
        {
            print("[MediaDisplayView] Image loaded successfully, size: \(img.size)")
            self.image = img
            self.isLoading = false
            self.loadError = false
        }
        else
        {
            print("[MediaDisplayView] Failed to load image")
            self.isLoading = false
            self.loadError = true
        }
    }
    
    private func loadAudio(from url: URL)
    {
        do
        {
            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            self.audioPlayer = player
            self.isLoading = false
            self.loadError = false
        }
        catch
        {
            self.isLoading = false
            self.loadError = true
        }
    }
    
    private func loadVideo(from url: URL)
    {
        let player = AVPlayer(url: url)
        self.videoPlayer = player
        self.isLoading = false
        self.loadError = false
    }
    
    private func toggleAudioPlayback()
    {
        guard let player = audioPlayer else { return }
        
        if isPlaying
        {
            player.pause()
            isPlaying = false
        }
        else
        {
            player.play()
            isPlaying = true
            
            // Check periodically if playback finished (AVAudioPlayer doesn't have a direct notification)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1)
            {
                if !player.isPlaying && self.isPlaying
                {
                    self.isPlaying = false
                }
            }
        }
    }
    
    private func resetMedia()
    {
        print("[MediaDisplayView] Resetting media state")
        audioPlayer?.stop()
        audioPlayer = nil
        videoPlayer?.pause()
        videoPlayer = nil
        image = nil
        mediaType = nil
        isPlaying = false
        showVideoPlayer = false
        // Don't reset isLoading here - let detectAndLoadMedia set it
        loadError = false
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String
    {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

