import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct GenerateCardsSheet: View //OBJECTIVE FC-3.1, FC-3.2
{
    @Binding var isPresented: Bool
    var onGenerate: ([(String, String)]) -> Void
    private static let maxDocumentSize: Int = 50_000
    @State private var pastedText: String = ""
    @State private var isProcessing = false
    @State private var progressMessage = ""
    @State private var generatedFlashcards: [FlashcardWithQuality] = []
    @State private var showPreview = false
    @State private var errorMessage: String? = nil
    @State private var modelDownloadProgress: Double = 0.0
    @State private var isDownloadingModel: Bool = false
    @State private var uploadedDocuments: [UploadedDocument] = []
    @State private var isExtracting: Bool = false
    @State private var glowPhase: Double = 0
    @State private var generationTask: Task<Void, Never>? = nil
    @State private var isCancelled: Bool = false
    @State private var isUnloading: Bool = false
    
    var body: some View
    {
        ZStack
        {
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture
                {
                    if !isProcessing
                    {
                        cleanupAndDismiss()
                    }
                }
            
            VStack(spacing: 16)
            {
                VStack(spacing: 8)
                {
                    Image(systemName: "sparkles")
                        .font(.system(size: 32, weight: .medium))
                        .foregroundStyle(AppColours.primaryText)
                    
                    Text("Generate Flashcards")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(AppColours.primaryText)
                }
                .padding(.top, 32)
                
                if isProcessing
                {
                    VStack(spacing: 20)
                    {
                        if isDownloadingModel && modelDownloadProgress < 1.0
                        {
                            VStack(spacing: 12)
                            {
                                ProgressView(value: modelDownloadProgress)
                                    .progressViewStyle(.linear)
                                    .tint(AppColours.accentColor)
                                    .frame(width: 400)
                                
                                HStack
                                {
                                    Text("Downloading AI model")
                                        .font(.subheadline)
                                        .foregroundStyle(AppColours.secondaryText)
                                    Spacer()
                                    Text("\(Int(modelDownloadProgress * 100))%")
                                        .font(.subheadline.monospacedDigit())
                                        .foregroundStyle(AppColours.textOpacity80)
                                }
                                .frame(width: 400)
                            }
                            .padding(.horizontal, 4)
                        }
                        else
                        {
                            ProgressView()
                                .scaleEffect(1.1)
                            
                            Text(progressMessage)
                                .font(.subheadline)
                                .foregroundStyle(AppColours.textOpacity80)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 200)
                }
                else if showPreview && !generatedFlashcards.isEmpty
                {
                    previewSection
                }
                else
                {
                    ScrollView
                    {
                        VStack(spacing: 16)
                        {
                            documentUploadSection
                            inputSection
                        }
                    }
                }
                
                if let _error = errorMessage
                {
                    Text(_error)
                        .font(.caption)
                        .foregroundStyle(AppColours.errorColor)
                        .padding(.horizontal, 32)
                }
                
                Spacer()
                
                HStack(spacing: 12)
                {
                    if isProcessing
                    {
                        Spacer()
                        Button("Cancel")
                        {
                            cancelGeneration()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                    }
                    else
                    {
                        Button("Cancel")
                        {
                            cleanupAndDismiss()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                        
                        if showPreview && !generatedFlashcards.isEmpty
                        {
                            Button("Add to Set")
                            {
                                let _simpleFlashcards = generatedFlashcards.map { ($0.term, $0.definition) }
                                onGenerate(_simpleFlashcards)
                                cleanupAndDismiss()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                        }
                        else
                        {
                            Button("Generate")
                            {
                                startGeneration()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                            .disabled(isGenerateButtonDisabled)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, 32)
                .padding(.bottom, 24)
            }
            .frame(width: 600, height: 600)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .fill(AppColours.popupBackground)
            )
            .overlay(
                Group
                {
                    if isProcessing
                    {
                        ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                            .stroke(AngularGradient( gradient: Gradient(colors: [ Color.accentColor, Color.blue, Color.purple, Color.pink, Color.accentColor ]), center: .center, angle: .degrees(glowPhase)), lineWidth: 3
                            )
                            .blur(radius: 12)
                            .opacity(0.7)
                    }
                }
            )
            .overlay(
                Group
                {
                    if isProcessing
                    {
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                            .stroke(AngularGradient( gradient: Gradient(colors: [ Color.accentColor.opacity(0.9), Color.blue.opacity(0.9), Color.purple.opacity(0.9), Color.pink.opacity(0.9), Color.accentColor.opacity(0.9) ]), center: .center, angle: .degrees(glowPhase)), lineWidth: 1.2
                            )
                    }
                    else
                    {
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                            .stroke(AppColours.borderColor, lineWidth: 1)
                    }
                }
            )
            .shadow(color: isProcessing ? Color.accentColor.opacity(0.3) : Color.clear, radius: 20, x: 0, y: 8)
            .onChange(of: isProcessing)
            { _, processing in
                if processing
                {
                    glowPhase = 0
                    withAnimation(.linear(duration: 4).repeatForever(autoreverses: false))
                    {
                        glowPhase = 360
                    }
                }
                else
                {
                    glowPhase = 0
                }
            }
            .onChange(of: isPresented)
            { _, newValue in
                if !newValue && !isCancelled
                {
                    cancelGeneration()
                }
            }
            .onDisappear
            {
                if !isCancelled
                {
                    cancelGeneration()
                }
            }
        }
    }
    
    private var documentUploadSection: some View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            HStack
            {
                Text("Upload Documents")
                    .font(.headline)
                    .foregroundStyle(AppColours.primaryText)
                
                Spacer()
                
                Button
                {
                    openFilePicker()
                }
                label:
                {
                    HStack(spacing: 6)
                    {
                        Image(systemName: uploadedDocuments.isEmpty ? "doc.badge.plus" : "arrow.triangle.2.circlepath")
                            .font(.system(size: 12, weight: .medium))
                        Text(uploadedDocuments.isEmpty ? "Add Files" : "Replace file")
                            .font(.subheadline)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                            .fill(AppColours.cardBackgroundLight)
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                            .stroke(AppColours.borderColor, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .disabled(isExtracting || isProcessing)
            }
            
            if !uploadedDocuments.isEmpty
            {
                VStack(spacing: 8)
                {
                    ForEach(uploadedDocuments)
                    { document in
                        documentRow(document)
                    }
                }
            }
            else
            {
                Text("No documents uploaded")
                    .font(.caption)
                    .foregroundStyle(AppColours.textOpacity80)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            }
        }
        .padding(.horizontal, 32)
    }
    
    private func documentRow(_ document: UploadedDocument) -> some View
    {
        HStack(spacing: 12)
        {
            Group
            {
                switch document.extractionStatus
                {
                case .pending:
                    ProgressView()
                        .scaleEffect(0.7)
                        
                case .success:
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.green)
                        
                case .failed:
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(AppColours.errorColor)
                }
            }
            .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 4)
            {
                Text(document.fileName)
                    .font(.subheadline)
                    .foregroundStyle(AppColours.primaryText)
                    .lineLimit(1)
                
                if document.extractionStatus == .success, let text = document.extractedText
                {
                    Text("\(text.count) characters extracted")
                        .font(.caption2)
                        .foregroundStyle(AppColours.textOpacity80)
                }
                else if document.extractionStatus == .failed
                {
                    Text(document.errorMessage ?? getUserFriendlyErrorMessage(document.extractionError ?? DocumentExtractionError.extractionFailed))
                        .font(.caption2)
                        .foregroundStyle(AppColours.errorColor)
                }
            }
            
            Spacer()
            
            Button
            {
                removeDocument(document.id)
            }
            label:
            {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(AppColours.textOpacity80)
            }
            .buttonStyle(.plain)
            .disabled(isExtracting || isProcessing)
        }
        .padding(12)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                .fill(document.extractionStatus == .failed ? AppColours.errorColor.opacity(0.1) : AppColours.cardBackground)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                .stroke(document.extractionStatus == .failed ? AppColours.errorColor : AppColours.borderColor, lineWidth: document.extractionStatus == .failed ? 2 : 1)
        )
    }
    
    private var inputSection: some View
    {
        VStack(spacing: 16)
        {
            VStack(alignment: .leading, spacing: 8)
            {
                Text("Paste your notes")
                    .font(.headline)
                    .foregroundStyle(AppColours.primaryText)
                
                TextEditor(text: $pastedText)
                    .font(.system(size: 14))
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 200)
                    .padding(12)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                            .fill(AppColours.cardBackground)
                            .overlay(
                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                    .stroke(AppColours.borderColor, lineWidth: 1)
                            )
                    )
            }
        }
        .padding(.horizontal, 32)
    }
    
    private var isGenerateButtonDisabled: Bool
    {
        if isExtracting
        {
            return true
        }
        
        let hasManualText = !pastedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        
        let hasDocumentText = uploadedDocuments.contains
        { document in
            document.extractionStatus == .success && !(document.extractedText?.isEmpty ?? true)
        }
        
        let hasFailedExtractions = uploadedDocuments.contains
        { document in
            document.extractionStatus == .failed
        }
        
        return !(hasManualText || hasDocumentText) || hasFailedExtractions
    }
    
    private func openFilePicker()
    {
        let _panel = NSOpenPanel()
        _panel.canChooseFiles = true
        _panel.canChooseDirectories = false
        _panel.allowsMultipleSelection = false
        
        if #available(macOS 12.0, *)
        {
            var _contentTypes: [UTType] =
            [UTType.pdf]
            if let _docxType = UTType(filenameExtension: "docx")
            {
                _contentTypes.append(_docxType)
            }
            _panel.allowedContentTypes = _contentTypes
        }
        else
        {
            _panel.allowedFileTypes =
            ["pdf", "docx"]
        }
        
        _panel.title = "Choose documents to extract text from"
        
        _panel.begin
        { response in
            if response == .OK
            {
                let _selectedURLs = _panel.urls
                addDocuments(_selectedURLs)
            }
        }
    }
    
    private func addDocuments(_ urls: [URL])
    {
        guard let _url = urls.first else { return }
        
        let _fileName = _url.lastPathComponent
        let _document = UploadedDocument(url: _url, fileName: _fileName, extractedText: nil, extractionError: nil, extractionStatus: .pending, errorMessage: nil)
        
        uploadedDocuments = [_document]
        extractTextFromDocuments()
    }
    
    private func removeDocument(_ id: UUID)
    {
        uploadedDocuments.removeAll { $0.id == id }
    }
    
    private func getUserFriendlyErrorMessage(_ error: Error) -> String
    {
        // handles DocumentExtractionError directly
        if let _docError = error as? DocumentExtractionError
        {
            return _docError.localizedDescription
        }
        
        // checks if it's an NSError wrapping our error
        let _nsError = error as NSError
        let _errorDomain = _nsError.domain
        if _errorDomain.contains("DocumentExtractionError") || _errorDomain.contains("Memorix")
            {
                let _description = error.localizedDescription
                // provides better message for generic NSError format
                if _description.contains("The operation couldn't be completed") ||
                   _description.contains("error 0") ||
                   _description.contains("error 1") ||
                   _description.contains("error 2")
                {
                    let _formattedSize = Self.maxDocumentSize.formatted(.number.grouping(.automatic))
                    return "The file is too large. Maximum size is \(_formattedSize) characters."
                }
                
                return _description
            }
        
        return error.localizedDescription
    }
    
    private func extractTextFromDocuments()
    {
        isExtracting = true
        
        Task
        {
            for _index in uploadedDocuments.indices
            {
                let _document = uploadedDocuments[_index]
                
                // only processes documents that are still pending
                guard _document.extractionStatus == .pending else
                {
                    continue
                }
                
                do
                {
                    let _extractedText = try await DocumentExtractor.extractText(from: _document.url)
                    let _trimmedText = _extractedText.trimmingCharacters(in: .whitespacesAndNewlines)
                    
                    await MainActor.run
                    {
                        if _trimmedText.isEmpty
                        {
                            uploadedDocuments[_index].extractionStatus = .failed
                            uploadedDocuments[_index].extractionError = DocumentExtractionError.extractionFailed
                            uploadedDocuments[_index].errorMessage = DocumentExtractionError.extractionFailed.localizedDescription
                        }
                        else if _extractedText.count > Self.maxDocumentSize
                        {
                            // document exceeds size limit
                            let _error = DocumentExtractionError.documentTooLarge(maxSize: Self.maxDocumentSize)
                            uploadedDocuments[_index].extractionStatus = .failed
                            uploadedDocuments[_index].extractionError = _error
                            uploadedDocuments[_index].errorMessage = _error.localizedDescription
                        }
                        else
                        {
                            uploadedDocuments[_index].extractedText = _extractedText
                            uploadedDocuments[_index].extractionStatus = .success
                            uploadedDocuments[_index].errorMessage = nil
                        }
                    }
                }
                catch let _error
                {
                    await MainActor.run
                    {
                        uploadedDocuments[_index].extractionStatus = .failed
                        uploadedDocuments[_index].extractionError = _error
                        
                        // stores user-friendly error message for display
                        if let _docError = _error as? DocumentExtractionError
                        {
                            uploadedDocuments[_index].errorMessage = _docError.localizedDescription
                        }
                        else
                        {
                            uploadedDocuments[_index].errorMessage = getUserFriendlyErrorMessage(_error)
                        }
                    }
                }
            }
            
            await MainActor.run
            {
                isExtracting = false
            }
        }
    }
    
    private var previewSection: some View
    {
        VStack(alignment: .leading, spacing: 12)
        {
            Text("Generated \(generatedFlashcards.count) flashcards")
                .font(.headline)
                .foregroundStyle(AppColours.primaryText)
            
            ScrollView
            {
                VStack(spacing: 8)
                {
                    ForEach(Array(generatedFlashcards.enumerated()), id: \.offset)
                    { _index, _flashcard in
                        let _currentFlashcard = _flashcard
                        FlashcardPreviewCard(flashcard: _currentFlashcard, onTermChanged: { _newTerm in generatedFlashcards[_index] = FlashcardWithQuality( term: _newTerm, definition: _currentFlashcard.definition, quality: _currentFlashcard.quality)
                                }, onDefinitionChanged:
                                { _newDef in
                                    generatedFlashcards[_index] = FlashcardWithQuality(term: _currentFlashcard.term, definition: _newDef, quality: _currentFlashcard.quality)
                                }
                        )
                    }
                }
            }
            .frame(maxHeight: 300)
        }
        .padding(.horizontal, 32)
    }
    
    private func startGeneration()
    {
        isProcessing = true
        isCancelled = false
        isUnloading = false
        errorMessage = nil
        showPreview = false
        generatedFlashcards = []
        modelDownloadProgress = 0.0
        isDownloadingModel = false
        
        generationTask?.cancel()
        startObservingModelDownload()
        
        generationTask = Task
        {
            do
            {
                var _allFlashcards: [FlashcardWithQuality] = []
                
                // filters to only successfully extracted documents
                let _documentsToProcess = uploadedDocuments.filter
                { document in
                    document.extractionStatus == .success &&
                    !(document.extractedText?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
                }
                
                let _trimmedManualText = pastedText.trimmingCharacters(in: .whitespacesAndNewlines)
                let _hasManualText = !_trimmedManualText.isEmpty
                
                let _totalItems = _documentsToProcess.count + (_hasManualText ? 1 : 0)
                
                guard _totalItems > 0 else
                {
                    throw FlashcardGenerationError.emptyInput
                }
                
                // processes each document individually
                for (index, document) in _documentsToProcess.enumerated()
                {
                    if Task.isCancelled || isCancelled
                    {
                        throw CancellationError()
                    }
                    
                    guard let _text = document.extractedText, !_text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    else
                    {
                        continue
                    }
                    
                    let _currentItem = index + 1
                    await MainActor.run
                    {
                        if !isCancelled
                        {
                                progressMessage = "Processing document \(_currentItem) of \(_totalItems): \(document.fileName)"
                        }
                    }
                    
                    let _flashcards = try await FlashcardGenerator.generate(from: _text, onProgress:
                    { _message in
                        if Task.isCancelled || isCancelled
                        {
                            throw CancellationError()
                        }
                        
                        Task { @MainActor in
                            if !isCancelled
                            {
                                progressMessage = "\(document.fileName): \(_message)"
                            }
                        }
                    })
                    
                    if Task.isCancelled || isCancelled
                    {
                        throw CancellationError()
                    }
                    
                    _allFlashcards.append(contentsOf: _flashcards)
                }
                
                // processes manual text input separately
                if _hasManualText && !Task.isCancelled && !isCancelled
                {
                    let _currentItem = _documentsToProcess.count + 1
                    await MainActor.run
                    {
                        if !isCancelled
                        {
                            progressMessage = "Processing manual notes (\(_currentItem) of \(_totalItems))"
                        }
                    }
                    
                    let _flashcards = try await FlashcardGenerator.generate(from: _trimmedManualText, onProgress:
                    { _message in
                        if Task.isCancelled || isCancelled
                        {
                            throw CancellationError()
                        }
                        
                        Task { @MainActor in
                            if !isCancelled
                            {
                                progressMessage = "Manual notes: \(_message)"
                            }
                        }
                    })
                    
                    _allFlashcards.append(contentsOf: _flashcards)
                }
                
                if Task.isCancelled || isCancelled
                {
                    throw CancellationError()
                }
                
                await MainActor.run
                {
                    if !isCancelled
                    {
                        generatedFlashcards = _allFlashcards
                        showPreview = true
                        isProcessing = false
                    }
                }
            }
            catch is CancellationError
            {
                await MainActor.run
                {
                    isProcessing = false
                    isDownloadingModel = false
                    // don't call cleanupAndDismiss here - it will be called by cancelGeneration
                }
            }
            catch
            {
                await MainActor.run
                {
                    if !isCancelled
                    {
                        errorMessage = error.localizedDescription
                        isProcessing = false
                        isDownloadingModel = false
                        
                        // only unload if not already unloading
                        if !isUnloading
                        {
                            isUnloading = true
                            FlashcardLLMGenerator.shared.unloadModel()
                            isUnloading = false
                        }
                    }
                }
            }
        }
    }
    
    private func cancelGeneration()
    {
        // prevents multiple calls
        guard !isCancelled else { return }
        
        isCancelled = true
        generationTask?.cancel()
        
        Task { @MainActor in
            // only unload if not already unloading
            if !isUnloading
            {
                isUnloading = true
                FlashcardLLMGenerator.shared.unloadModel()
                isUnloading = false
            }
            
            isProcessing = false
            isDownloadingModel = false
            
            autoreleasepool
            {
                // helps force memory cleanup
            }
        }
    }
    
    private func cleanupAndDismiss()
    {
        cancelGeneration()
        isPresented = false
    }
    
    private func startObservingModelDownload()
    {
        Task
        {
            @MainActor in
            let _generator = FlashcardLLMGenerator.shared
            
            modelDownloadProgress = _generator.downloadProgress
            isDownloadingModel = _generator.isDownloading
            
            if !_generator.isDownloading && _generator.downloadProgress >= 1.0
            {
                return
            }
            
            while isProcessing
            {
                modelDownloadProgress = _generator.downloadProgress
                isDownloadingModel = _generator.isDownloading
                
                do
                {
                    try await Task.sleep(nanoseconds: 50_000_000)
                }
                catch
                {
                    // sleep was cancelled, break out of loop
                    break
                }
                
                let _processingComplete = !isProcessing
                let _downloadComplete = !_generator.isDownloading && _generator.downloadProgress >= 1.0
                
                if _processingComplete || _downloadComplete
                {
                    modelDownloadProgress = _generator.downloadProgress
                    isDownloadingModel = _generator.isDownloading
                    break
                }
            }
        }
    }
}
