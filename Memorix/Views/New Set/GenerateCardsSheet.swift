// humanised

import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct GenerateCardsSheet: View
{
    @Binding var isPresented: Bool
    var onGenerate: ([(String, String)]) -> Void
    
    // max document size: 50,000 characters (~10-15 pages)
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
                        .foregroundStyle(AppColors.primaryText)
                    
                    Text("Generate Flashcards")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(AppColors.primaryText)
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
                                    .tint(AppColors.accentColor)
                                    .frame(width: 400)
                                
                                HStack
                                {
                                    Text("Downloading AI model")
                                        .font(.subheadline)
                                        .foregroundStyle(AppColors.secondaryText)
                                    Spacer()
                                    Text("\(Int(modelDownloadProgress * 100))%")
                                        .font(.subheadline.monospacedDigit())
                                        .foregroundStyle(AppColors.textOpacity80)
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
                                .foregroundStyle(AppColors.textOpacity80)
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
                        .foregroundStyle(AppColors.errorColor)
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
                    .fill(AppColors.popupBackground)
            )
            .overlay(
                Group
                {
                    if isProcessing
                    {
                        ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                            .stroke(
                                AngularGradient(
                                    gradient: Gradient(colors:
                                    [
                                        Color.accentColor,
                                        Color.blue,
                                        Color.purple,
                                        Color.pink,
                                        Color.accentColor
                                    ]),
                                    center: .center,
                                    angle: .degrees(glowPhase)
                                ),
                                lineWidth: 3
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
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                            .stroke(
                                AngularGradient(
                                    gradient: Gradient(colors:
                                    [
                                        Color.accentColor.opacity(0.9),
                                        Color.blue.opacity(0.9),
                                        Color.purple.opacity(0.9),
                                        Color.pink.opacity(0.9),
                                        Color.accentColor.opacity(0.9)
                                    ]),
                                    center: .center,
                                    angle: .degrees(glowPhase)
                                ),
                                lineWidth: 1.2
                            )
                    }
                    else
                    {
                        ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                            .stroke(AppColors.borderColor, lineWidth: 1)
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
                    .foregroundStyle(AppColors.primaryText)
                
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
                            .fill(AppColors.cardBackgroundLight)
                    )
                    .overlay(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                            .stroke(AppColors.borderColor, lineWidth: 1)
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
                    .foregroundStyle(AppColors.textOpacity80)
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
                        .foregroundStyle(AppColors.errorColor)
                }
            }
            .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 4)
            {
                Text(document.fileName)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.primaryText)
                    .lineLimit(1)
                
                if document.extractionStatus == .success,
                   let text = document.extractedText
                {
                    Text("\(text.count) characters extracted")
                        .font(.caption2)
                        .foregroundStyle(AppColors.textOpacity80)
                }
                else if document.extractionStatus == .failed
                {
                    Text(document.errorMessage ?? getUserFriendlyErrorMessage(document.extractionError ?? DocumentExtractionError.extractionFailed))
                        .font(.caption2)
                        .foregroundStyle(AppColors.errorColor)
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
                    .foregroundStyle(AppColors.textOpacity80)
            }
            .buttonStyle(.plain)
            .disabled(isExtracting || isProcessing)
        }
        .padding(12)
        .background(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                .fill(document.extractionStatus == .failed ? AppColors.errorColor.opacity(0.1) : AppColors.cardBackground)
        )
        .overlay(
            ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                .stroke(document.extractionStatus == .failed ? AppColors.errorColor : AppColors.borderColor, lineWidth: document.extractionStatus == .failed ? 2 : 1)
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
                    .foregroundStyle(AppColors.primaryText)
                
                TextEditor(text: $pastedText)
                    .font(.system(size: 14))
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 200)
                    .padding(12)
                    .background(
                        ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                            .fill(AppColors.cardBackground)
                            .overlay(
                                ConcentricRectangle(corners: .concentric(minimum: 20), isUniform: true)
                                    .stroke(AppColors.borderColor, lineWidth: 1)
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
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        
        if #available(macOS 12.0, *)
        {
            var contentTypes: [UTType] =
            [
                UTType.pdf
            ]
            if let docxType = UTType(filenameExtension: "docx")
            {
                contentTypes.append(docxType)
            }
            panel.allowedContentTypes = contentTypes
        }
        else
        {
            panel.allowedFileTypes =
            [
                "pdf",
                "docx"
            ]
        }
        
        panel.title = "Choose documents to extract text from"
        
        panel.begin
        { response in
            if response == .OK
            {
                let selectedURLs = panel.urls
                addDocuments(selectedURLs)
            }
        }
    }
    
    private func addDocuments(_ urls: [URL])
    {
        guard let url = urls.first else { return }
        
        let fileName = url.lastPathComponent
        let document = UploadedDocument(
            url: url,
            fileName: fileName,
            extractedText: nil,
            extractionError: nil,
            extractionStatus: .pending,
            errorMessage: nil
        )
        
        uploadedDocuments = [document]
        extractTextFromDocuments()
    }
    
    private func removeDocument(_ id: UUID)
    {
        uploadedDocuments.removeAll { $0.id == id }
    }
    
    private func getUserFriendlyErrorMessage(_ error: Error) -> String
    {
        // handles DocumentExtractionError directly
        if let docError = error as? DocumentExtractionError
        {
            return docError.localizedDescription
        }
        
        // checks if it's an NSError wrapping our error
        let nsError = error as NSError
        let errorDomain = nsError.domain
        if errorDomain.contains("DocumentExtractionError") || errorDomain.contains("Memorix")
            {
                let description = error.localizedDescription
                // provides better message for generic NSError format
                if description.contains("The operation couldn't be completed") ||
                   description.contains("error 0") ||
                   description.contains("error 1") ||
                   description.contains("error 2")
                {
                    let formattedSize = Self.maxDocumentSize.formatted(.number.grouping(.automatic))
                    return "The file is too large. Maximum size is \(formattedSize) characters."
                }
                
                return description
            }
        
        return error.localizedDescription
    }
    
    private func extractTextFromDocuments()
    {
        isExtracting = true
        
        Task
        {
            for index in uploadedDocuments.indices
            {
                let document = uploadedDocuments[index]
                
                // only processes documents that are still pending
                guard document.extractionStatus == .pending else
                {
                    continue
                }
                
                do
                {
                    let extractedText = try await DocumentExtractor.extractText(from: document.url)
                    let trimmedText = extractedText.trimmingCharacters(in: .whitespacesAndNewlines)
                    
                    await MainActor.run
                    {
                        if trimmedText.isEmpty
                        {
                            uploadedDocuments[index].extractionStatus = .failed
                            uploadedDocuments[index].extractionError = DocumentExtractionError.extractionFailed
                            uploadedDocuments[index].errorMessage = DocumentExtractionError.extractionFailed.localizedDescription
                        }
                        else if extractedText.count > Self.maxDocumentSize
                        {
                            // document exceeds size limit
                            let error = DocumentExtractionError.documentTooLarge(maxSize: Self.maxDocumentSize)
                            uploadedDocuments[index].extractionStatus = .failed
                            uploadedDocuments[index].extractionError = error
                            uploadedDocuments[index].errorMessage = error.localizedDescription
                        }
                        else
                        {
                            uploadedDocuments[index].extractedText = extractedText
                            uploadedDocuments[index].extractionStatus = .success
                            uploadedDocuments[index].errorMessage = nil
                        }
                    }
                }
                catch
                {
                    await MainActor.run
                    {
                        uploadedDocuments[index].extractionStatus = .failed
                        uploadedDocuments[index].extractionError = error
                        
                        // stores user-friendly error message for display
                        if let docError = error as? DocumentExtractionError
                        {
                            uploadedDocuments[index].errorMessage = docError.localizedDescription
                        }
                        else
                        {
                            uploadedDocuments[index].errorMessage = getUserFriendlyErrorMessage(error)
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
                .foregroundStyle(AppColors.primaryText)
            
            ScrollView
            {
                VStack(spacing: 8)
                {
                    ForEach(Array(generatedFlashcards.enumerated()), id: \.offset)
                    { _index, _flashcard in
                        let _currentFlashcard = _flashcard
                        FlashcardPreviewCard(
                            flashcard: _currentFlashcard,
                            onTermChanged:
                                { _newTerm in
                                    generatedFlashcards[_index] = FlashcardWithQuality(
                                        term: _newTerm,
                                        definition: _currentFlashcard.definition,
                                        quality: _currentFlashcard.quality
                                    )
                                },
                            onDefinitionChanged:
                                { _newDef in
                                    generatedFlashcards[_index] = FlashcardWithQuality(
                                        term: _currentFlashcard.term,
                                        definition: _newDef,
                                        quality: _currentFlashcard.quality
                                    )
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
                var allFlashcards: [FlashcardWithQuality] = []
                
                // filters to only successfully extracted documents
                let documentsToProcess = uploadedDocuments.filter
                { document in
                    document.extractionStatus == .success &&
                    !(document.extractedText?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
                }
                
                let trimmedManualText = pastedText.trimmingCharacters(in: .whitespacesAndNewlines)
                let hasManualText = !trimmedManualText.isEmpty
                
                let totalItems = documentsToProcess.count + (hasManualText ? 1 : 0)
                
                guard totalItems > 0 else
                {
                    throw FlashcardGenerationError.emptyInput
                }
                
                // processes each document individually
                for (index, document) in documentsToProcess.enumerated()
                {
                    if Task.isCancelled || isCancelled
                    {
                        throw CancellationError()
                    }
                    
                    guard let text = document.extractedText,
                          !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    else
                    {
                        continue
                    }
                    
                    let currentItem = index + 1
                    await MainActor.run
                    {
                        if !isCancelled
                        {
                            progressMessage = "Processing document \(currentItem) of \(totalItems): \(document.fileName)"
                        }
                    }
                    
                    let flashcards = try await FlashcardGenerator.generate(
                        from: text,
                        onProgress:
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
                            }
                    )
                    
                    if Task.isCancelled || isCancelled
                    {
                        throw CancellationError()
                    }
                    
                    allFlashcards.append(contentsOf: flashcards)
                }
                
                // processes manual text input separately
                if hasManualText && !Task.isCancelled && !isCancelled
                {
                    let currentItem = documentsToProcess.count + 1
                    await MainActor.run
                    {
                        if !isCancelled
                        {
                            progressMessage = "Processing manual notes (\(currentItem) of \(totalItems))"
                        }
                    }
                    
                    let flashcards = try await FlashcardGenerator.generate(
                        from: trimmedManualText,
                        onProgress:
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
                            }
                    )
                    
                    allFlashcards.append(contentsOf: flashcards)
                }
                
                if Task.isCancelled || isCancelled
                {
                    throw CancellationError()
                }
                
                await MainActor.run
                {
                    if !isCancelled
                    {
                        generatedFlashcards = allFlashcards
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
                
                let processingComplete = !isProcessing
                let downloadComplete = !_generator.isDownloading && _generator.downloadProgress >= 1.0
                
                if processingComplete || downloadComplete
                {
                    modelDownloadProgress = _generator.downloadProgress
                    isDownloadingModel = _generator.isDownloading
                    break
                }
            }
        }
    }
}

