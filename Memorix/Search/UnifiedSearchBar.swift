// UnifiedSearchBar.swift
// a single, consistent search bar with inline results used across the app

import SwiftUI
import Foundation
import Speech
import AVFoundation
import AVKit

public struct SearchHit: Identifiable, Hashable
{
    public let id: Int64
    public let type: String // "folder" or "set"
    public let name: String
    public let score: Double

    public init(
        id: Int64,
        type: String,
        name: String,
        score: Double
    )
    {
        self.id = id
        self.type = type
        self.name = name
        self.score = score
    }
}

public struct UnifiedSearchBar: View
{
    public let username: String?
    public var placeholder: String
    public var onSelect: (SearchHit) -> Void

    @State private var query: String = ""
    @State private var isSearching: Bool = false
    @State private var errorMessage: String? = nil
    @State private var indexBuilt: Bool = false
    @State private var results: [SearchHit] = []
    @State private var hoveredId: Int64? = nil
    @State private var debounceWorkItem: DispatchWorkItem? = nil

    @FocusState private var fieldFocused: Bool
    @State private var fieldWidth: CGFloat = 0
    @State private var fieldHeight: CGFloat = 0
    
    // Speech recognition state
    @State private var isRecording: Bool = false
    @State private var speechRecognizer: SFSpeechRecognizer? = nil
    @State private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest? = nil
    @State private var recognitionTask: SFSpeechRecognitionTask? = nil
    @State private var audioEngine: AVAudioEngine? = nil
    @State private var speechAuthStatus: SFSpeechRecognizerAuthorizationStatus = .notDetermined
    @State private var microphoneAuthStatus: AVAuthorizationStatus = .notDetermined

    private var shouldShowDropdown: Bool
    {
        (errorMessage != nil && !(errorMessage ?? "").isEmpty) ||
        isSearching ||
        (!query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
         !results.isEmpty)
    }

    public init(
        username: String?,
        placeholder: String = "Search",
        onSelect: @escaping (SearchHit) -> Void
    )
    {
        self.username = username
        self.placeholder = placeholder
        self.onSelect = onSelect
    }

    public var body: some View
    {
        ZStack(alignment: .topLeading)
        {
            fieldView()
                .overlay(alignment: .topLeading)
                {
                    suggestionsDropdown()
                        .offset(y: fieldHeight + 6)
                }
        }
        .accessibilityLabel(Text("Search"))
        .onAppear
        {
            checkSpeechPermissions()
        }
        .onDisappear
        {
            stopRecording()
        }
    }
}

private extension UnifiedSearchBar
{
    // renders the search field and clear button
    @ViewBuilder
    func fieldView() -> some View
    {
        HStack(spacing: 8)
        {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.white.opacity(0.85))
            TextField(placeholder, text: $query)
                .textFieldStyle(.plain)
                .foregroundStyle(.white)
                .submitLabel(.search)
                .onSubmit
                {
                    if let _first = results.first
                    {
                        select(_first)
                    }
                }
                .onChange(of: query)
                { _, _newValue in
                    debounceSearch(with: _newValue)
                }
                .focused($fieldFocused)
            
            // Microphone button for voice input
            Button(action:
            {
                if isRecording
                {
                    stopRecording()
                }
                else
                {
                    startRecording()
                }
            })
            {
                Image(systemName: isRecording ? "mic.fill" : "mic")
                    .foregroundStyle(isRecording ? Color.red.opacity(0.9) : Color.white.opacity(0.7))
                    .symbolEffect(.pulse, isActive: isRecording)
            }
            .buttonStyle(.plain)
            .disabled(speechAuthStatus != .authorized)
            .accessibilityLabel(isRecording ? "Stop voice input" : "Start voice input")
            .accessibilityHint("Tap to use voice input for search")
            
            if !query.isEmpty
            {
                Button(action:
                {
                    withAnimation(.easeInOut(duration: 0.15))
                    {
                        clear()
                    }
                })
                {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.white.opacity(0.7))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color.clear)
                .glassEffect(
                    .regular.interactive(),
                    in: .rect(cornerRadius: 18)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.10), lineWidth: 1)
        )
        .background(
            GeometryReader
            { _proxy in
                Color.clear
                    .onAppear
                    {
                        fieldWidth = _proxy.size.width
                        fieldHeight = _proxy.size.height
                    }
                    .onChange(of: _proxy.size)
                    { _, _newSize in
                        fieldWidth = _newSize.width
                        fieldHeight = _newSize.height
                    }
            }
        )
    }

    // renders the dropdown with suggestions, errors, or loading
    @ViewBuilder
    func suggestionsDropdown() -> some View
    {
        if shouldShowDropdown && fieldFocused
        {
            Group
            {
                if let _error = errorMessage, !_error.isEmpty
                {
                    HStack(spacing: 8)
                    {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.yellow)
                        Text(_error)
                            .foregroundStyle(.white)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                else if isSearching
                {
                    HStack(spacing: 10)
                    {
                        ProgressView()
                            .controlSize(.small)
                        Text("Searching…")
                            .foregroundStyle(.white.opacity(0.9))
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                else if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                {
                    if results.isEmpty
                    {
                        HStack(spacing: 8)
                        {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(Color.white.opacity(0.75))
                            Text("No results")
                                .foregroundStyle(.white)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    else
                    {
                        VStack(spacing: 0)
                        {
                            ForEach(results)
                            { _hit in
                                Button(action: { select(_hit) })
                                {
                                    UnifiedSearchRow(
                                        hit: _hit,
                                        isHovered: hoveredId == _hit.id
                                    )
                                }
                                .buttonStyle(.plain)
                                .onHover
                                { _hovering in
                                    hoveredId = _hovering
                                        ? _hit.id
                                        : (hoveredId == _hit.id ? nil : hoveredId)
                                }
                                Divider()
                                    .overlay(Color.white.opacity(0.06))
                                    .padding(.leading, 52)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.clear)
                    .glassEffect(
                        .regular.interactive(),
                        in: .rect(cornerRadius: 16)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .frame(width: max(fieldWidth, 240), alignment: .leading)
            .zIndex(1000)
        }
    }

    // clears the search field and results
    func clear()
    {
        stopRecording()
        query = ""
        errorMessage = nil
        isSearching = false
        results = []
    }

    // debounces the search input before performing search
    func debounceSearch(with raw: String)
    {
        debounceWorkItem?.cancel()
        let _trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if _trimmed.isEmpty
        {
            errorMessage = nil
            isSearching = false
            results = []
            return
        }
        else
        {
            isSearching = true
            errorMessage = nil
        }
        let _item = DispatchWorkItem
        {
            performSearch(for: raw)
        }
        debounceWorkItem = _item
        DispatchQueue.main.asyncAfter(
            deadline: .now() + 0.30,
            execute: _item
        )
    }

    // performs the actual search using SearchIndex
    func performSearch(for raw: String)
    {
        let _q = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if _q.isEmpty
        {
            isSearching = false
            results = []
            errorMessage = nil
            return
        }
        guard let username
        else
        {
            errorMessage = "You must be signed in to search"
            isSearching = false
            results = []
            Sound.error()
            return
        }
        isSearching = true
        errorMessage = nil
        results = []
        DispatchQueue.global(qos: .userInitiated).async
        {
            do
            {
                let _idx = try SearchIndex(username: username)
                if !indexBuilt
                {
                    try _idx.build()
                    DispatchQueue.main.async { indexBuilt = true }
                }
                let _rawHits = try _idx.search(query: _q)
                let _hits = _rawHits.map
                { _tuple in
                    SearchHit(
                        id: _tuple.0,
                        type: _tuple.1,
                        name: _tuple.2,
                        score: _tuple.3
                    )
                }
                DispatchQueue.main.async
                {
                    self.results = _hits
                    self.isSearching = false
                }
            }
            catch
            {
                DispatchQueue.main.async
                {
                    self.errorMessage = error.localizedDescription
                    self.results = []
                    Sound.error()
                    self.isSearching = false
                }
            }
        }
    }

    // handles selection of a search result
    func select(_ hit: SearchHit)
    {
        onSelect(hit)
        withAnimation(.easeInOut(duration: 0.15))
        {
            query = ""
            results = []
            errorMessage = nil
            isSearching = false
        }
        fieldFocused = false
    }
    
    // MARK: - Speech Recognition
    
    // Check and request speech recognition permissions
    func checkSpeechPermissions()
    {
        speechAuthStatus = SFSpeechRecognizer.authorizationStatus()
        
        if speechAuthStatus == .notDetermined
        {
            SFSpeechRecognizer.requestAuthorization
            { status in
                DispatchQueue.main.async
                {
                    speechAuthStatus = status
                    if status == .authorized
                    {
                        speechRecognizer = SFSpeechRecognizer(locale: Locale.current)
                    }
                }
            }
        }
        else if speechAuthStatus == .authorized
        {
            speechRecognizer = SFSpeechRecognizer(locale: Locale.current)
        }
        
        // Update microphone status (but don't request yet - needs user gesture on macOS)
        microphoneAuthStatus = AVCaptureDevice.authorizationStatus(for: .audio)
    }
    
    // Start voice recording
    func startRecording()
    {
        // Stop any existing recording first
        if isRecording
        {
            stopRecording()
            return
        }
        
        guard speechAuthStatus == .authorized else
        {
            checkSpeechPermissions()
            errorMessage = "Speech recognition permission is required. Please grant permission when prompted."
            return
        }
        
        guard let recognizer = speechRecognizer, recognizer.isAvailable else
        {
            errorMessage = "Speech recognition is not available"
            return
        }
        
        // Check microphone permission (macOS uses AVCaptureDevice)
        // On macOS, permission requests must be triggered by user gesture
        microphoneAuthStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        
        switch microphoneAuthStatus
        {
        case .authorized:
            startAudioEngine(recognizer: recognizer)
        case .notDetermined:
            // Request microphone permission - this should trigger the system dialog
            // On macOS, the dialog may only appear when we actually try to access the mic
            AVCaptureDevice.requestAccess(for: .audio)
            { granted in
                DispatchQueue.main.async
                {
                    // Update status after request
                    microphoneAuthStatus = AVCaptureDevice.authorizationStatus(for: .audio)
                    
                    if granted
                    {
                        // Permission granted, start recording
                        startAudioEngine(recognizer: recognizer)
                    }
                    else
                    {
                        // Permission denied - try to start engine anyway to trigger dialog
                        // Sometimes macOS only shows dialog when hardware is actually accessed
                        attemptToTriggerMicrophonePermission(recognizer: recognizer)
                    }
                }
            }
            
            // Also try accessing the audio engine immediately - on macOS this often triggers the permission dialog
            // We do this in parallel with requestAccess to ensure the dialog appears
            attemptToTriggerMicrophonePermission(recognizer: recognizer)
        case .denied, .restricted:
            errorMessage = "Microphone access is required for voice input. Please enable it in System Settings → Privacy & Security → Microphone."
        @unknown default:
            errorMessage = "Unable to check microphone permissions"
        }
    }
    
    // Attempt to trigger microphone permission by accessing the audio engine
    // On macOS, sometimes the permission dialog only appears when hardware is accessed
    func attemptToTriggerMicrophonePermission(recognizer: SFSpeechRecognizer)
    {
        // Try to create and access the audio engine - this may trigger permission dialog
        let testEngine = AVAudioEngine()
        let inputNode = testEngine.inputNode
        
        // Access the input format - this touches the hardware and may trigger permission
        _ = inputNode.outputFormat(forBus: 0)
        
        // Try to prepare the engine - this definitely accesses hardware
        testEngine.prepare()
        
        // Check if we now have permission
        let currentStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        if currentStatus == .authorized
        {
            // Permission was granted, start the actual recording
            startAudioEngine(recognizer: recognizer)
        }
        else
        {
            // Still no permission - stop the test engine
            testEngine.stop()
        }
    }
    
    // Start the audio engine for recording (macOS-specific)
    func startAudioEngine(recognizer: SFSpeechRecognizer)
    {
        do
        {
            let engine = AVAudioEngine()
            audioEngine = engine
            
            let inputNode = engine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)
            
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            recognitionRequest = request
            
            recognitionTask = recognizer.recognitionTask(with: request)
            { result, error in
                if let result = result
                {
                    let transcribedText = result.bestTranscription.formattedString
                    DispatchQueue.main.async
                    {
                        query = transcribedText
                    }
                }
                
                if error != nil || result?.isFinal == true
                {
                    stopRecording()
                }
            }
            
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat)
            { buffer, _ in
                request.append(buffer)
            }
            
            engine.prepare()
            try engine.start()
            
            isRecording = true
        }
        catch
        {
            errorMessage = "Failed to start recording: \(error.localizedDescription)"
            stopRecording()
        }
    }
    
    // Stop voice recording
    func stopRecording()
    {
        recognitionTask?.cancel()
        recognitionTask = nil
        
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        
        audioEngine?.stop()
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine = nil
        
        isRecording = false
    }
}

private struct UnifiedSearchRow: View
{
    let hit: SearchHit
    let isHovered: Bool

    var body: some View
    {
        HStack(spacing: 12)
        {
            ZStack
            {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.white.opacity(0.10))
                    .frame(width: 28, height: 28)
                    .glassEffect(
                        .regular.interactive(),
                        in: .rect(cornerRadius: 8)
                    )
                Image(
                    systemName: hit.type == "folder"
                        ? "folder.fill"
                        : "rectangle.stack.fill"
                )
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.white)
            }

            VStack(alignment: .leading, spacing: 2)
            {
                Text(hit.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                HStack(spacing: 6)
                {
                    Text(hit.type.capitalized)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.white.opacity(0.9))
                        .padding(.vertical, 2)
                        .padding(.horizontal, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 5)
                                .fill(Color.white.opacity(0.10))
                        )
                    #if DEBUG
                    Text(String(format: "Score %.2f", hit.score))
                        .monospacedDigit()
                        .font(.caption2)
                        .foregroundStyle(Color.white.opacity(0.65))
                    #endif
                }
            }
            Spacer()
            if hit.type == "set"
            {
                Image(systemName: "arrow.turn.down.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.6))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(isHovered ? 0.10 : 0.0))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    Color.white.opacity(isHovered ? 0.18 : 0.0),
                    lineWidth: 1
                )
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(hit.name))
        .accessibilityHint(Text(hit.type.capitalized))
    }
}
