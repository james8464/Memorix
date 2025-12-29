// humanised

import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct GenerateCardsSheet: View
{
    @Binding var isPresented: Bool
    var onGenerate: ([(String, String)]) -> Void
    
    @State private var pastedText: String = ""
    @State private var selectedFileURL: URL? = nil
    @State private var isProcessing = false
    @State private var progressMessage = ""
    @State private var generatedFlashcards: [FlashcardWithQuality] = []
    @State private var showPreview = false
    @State private var errorMessage: String? = nil
    @State private var modelDownloadProgress: Double = 0.0
    @State private var isDownloadingModel: Bool = false
    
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
                        isPresented = false
                        // release the model to free memory
                        Task { @MainActor in
                            FlashcardLLMGenerator.shared.unloadModel()
                        }
                    }
                }
            
            VStack(spacing: 24)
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
                    inputSection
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
                    Button("Cancel")
                    {
                        isPresented = false
                        // release the model to free memory
                        Task { @MainActor in
                            FlashcardLLMGenerator.shared.unloadModel()
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(isProcessing)
                    
                    if showPreview && !generatedFlashcards.isEmpty
                    {
                        Button("Add to Set")
                        {
                            let _simpleFlashcards = generatedFlashcards.map { ($0.term, $0.definition) }
                            onGenerate(_simpleFlashcards)
                            isPresented = false
                            // release the model to free memory
                            Task { @MainActor in
                                FlashcardLLMGenerator.shared.unloadModel()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    else
                    {
                        Button("Generate")
                        {
                            startGeneration()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(pastedText.isEmpty && selectedFileURL == nil)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 24)
            }
            .frame(width: 600, height: 600)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
            .onDisappear
            {
                // release the model when sheet closes to free memory
                Task { @MainActor in
                    FlashcardLLMGenerator.shared.unloadModel()
                }
            }
        }
    }
    
    private var inputSection: some View
    {
        VStack(spacing: 20)
        {
            VStack(alignment: .leading, spacing: 8)
            {
                Text("Paste your notes or upload a document")
                    .font(.headline)
                    .foregroundStyle(AppColors.primaryText)
                
                TextEditor(text: $pastedText)
                    .font(.system(size: 14))
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 200)
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(AppColors.cardBackground)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(AppColors.borderColor, lineWidth: 1)
                            )
                    )
            }
            
            Button(action: selectFile)
            {
                HStack(spacing: 8)
                {
                    Image(systemName: "doc.fill")
                    Text(selectedFileURL == nil ? "Upload Word Document" : selectedFileURL!.lastPathComponent)
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppColors.primaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(AppColors.cardBackgroundLight)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(AppColors.borderColor, lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 32)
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
                        FlashcardPreviewCard(
                            flashcard: _flashcard,
                            onTermChanged:
                                { _newTerm in
                                    generatedFlashcards[_index] = FlashcardWithQuality(
                                        term: _newTerm,
                                        definition: _flashcard.definition,
                                        quality: _flashcard.quality
                                    )
                                },
                            onDefinitionChanged:
                                { _newDef in
                                    generatedFlashcards[_index] = FlashcardWithQuality(
                                        term: _flashcard.term,
                                        definition: _newDef,
                                        quality: _flashcard.quality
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
    
    private func selectFile()
    {
        let _panel = NSOpenPanel()
        _panel.allowedContentTypes =
        [
            UTType(filenameExtension: "docx")!,
            UTType(filenameExtension: "doc")!
        ]
        _panel.allowsMultipleSelection = false
        _panel.canChooseDirectories = false
        _panel.canChooseFiles = true
        
        if _panel.runModal() == .OK
        {
            selectedFileURL = _panel.url
            pastedText = ""
        }
    }
    
    private func startGeneration()
    {
        isProcessing = true
        errorMessage = nil
        showPreview = false
        generatedFlashcards = []
        modelDownloadProgress = 0.0
        isDownloadingModel = false
        
        // start observing model download progress
        startObservingModelDownload()
        
        Task
        {
            do
            {
                let _flashcards: [FlashcardWithQuality]
                
                if let _fileURL = selectedFileURL
                {
                    _flashcards = try await FlashcardGenerator.generate(
                        from: _fileURL,
                        onProgress:
                            { _message in
                                Task { @MainActor in
                                    progressMessage = _message
                                }
                            }
                    )
                }
                else
                {
                    _flashcards = try await FlashcardGenerator.generate(
                        from: pastedText,
                        onProgress:
                            { _message in
                                Task { @MainActor in
                                    progressMessage = _message
                                }
                            }
                    )
                }
                
                await MainActor.run
                {
                    generatedFlashcards = _flashcards
                    showPreview = true
                    isProcessing = false
                }
            }
            catch
            {
                print("🔴 [GenerateCardsSheet] Generation failed: \(error)")
                print("🔴 [GenerateCardsSheet] Error type: \(type(of: error))")
                if let _nsError = error as NSError?
                {
                    print("🔴 [GenerateCardsSheet] NSError domain: \(_nsError.domain), code: \(_nsError.code)")
                    print("🔴 [GenerateCardsSheet] NSError userInfo: \(_nsError.userInfo)")
                }
                await MainActor.run
                {
                    errorMessage = error.localizedDescription
                    isProcessing = false
                    isDownloadingModel = false
                }
            }
        }
    }
    
    private func startObservingModelDownload()
    {
        Task
        {
            @MainActor in
            let _generator = FlashcardLLMGenerator.shared
            
            // check initial state immediately
            modelDownloadProgress = _generator.downloadProgress
            isDownloadingModel = _generator.isDownloading
            
            // only observe if actually downloading
            if !_generator.isDownloading && _generator.downloadProgress >= 1.0
            {
                return
            }
            
            while isProcessing
            {
                // update progress from generator
                modelDownloadProgress = _generator.downloadProgress
                isDownloadingModel = _generator.isDownloading
                
                // check every 50ms for progress updates
                do
                {
                    try await Task.sleep(nanoseconds: 50_000_000)
                }
                catch
                {
                }
                
                // stop observing if processing is complete
                let processingComplete = !isProcessing
                let downloadComplete = !_generator.isDownloading && _generator.downloadProgress >= 1.0
                
                if processingComplete || downloadComplete
                {
                    // final update
                    modelDownloadProgress = _generator.downloadProgress
                    isDownloadingModel = _generator.isDownloading
                    break
                }
            }
        }
    }
}

struct FlashcardPreviewCard: View
{
    let flashcard: FlashcardWithQuality
    var onTermChanged: (String) -> Void
    var onDefinitionChanged: (String) -> Void
    
    @State private var editingTerm: String = ""
    @State private var editingDefinition: String = ""
    @State private var isEditingTerm: Bool = false
    @State private var isEditingDefinition: Bool = false
    
    var body: some View
    {
        ZStack(alignment: .topTrailing)
        {
            VStack(alignment: .leading, spacing: 8)
            {
                if isEditingTerm
                {
                    TextField("Term", text: $editingTerm)
                        .textFieldStyle(.plain)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.primaryText)
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(AppColors.cardBackgroundLight)
                        )
                        .onSubmit
                        {
                            onTermChanged(editingTerm)
                            isEditingTerm = false
                        }
                }
                else
                {
                    Text(flashcard.term)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.primaryText)
                        .onTapGesture
                        {
                            editingTerm = flashcard.term
                            isEditingTerm = true
                        }
                }
                
                if isEditingDefinition
                {
                    TextField("Definition", text: $editingDefinition, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.caption)
                        .foregroundStyle(AppColors.textOpacity80)
                        .lineLimit(3...6)
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(AppColors.cardBackgroundLight)
                        )
                        .onSubmit
                        {
                            onDefinitionChanged(editingDefinition)
                            isEditingDefinition = false
                        }
                }
                else
                {
                    Text(flashcard.definition)
                        .font(.caption)
                        .foregroundStyle(AppColors.textOpacity80)
                        .onTapGesture
                        {
                            editingDefinition = flashcard.definition
                            isEditingDefinition = true
                        }
                }
                
                if let _issue = flashcard.quality.primaryIssue, _issue != "Good"
                {
                    HStack(spacing: 4)
                    {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(Color.yellow)
                        Text(getIssueMessage(_issue))
                            .font(.caption2)
                            .foregroundStyle(Color.yellow)
                    }
                    .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(AppColors.cardBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(AppColors.borderColor, lineWidth: 1)
                    )
            )
            
            if let _issue = flashcard.quality.primaryIssue, _issue != "Good"
            {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(Color.yellow)
                    .padding(8)
            }
        }
        .onAppear
        {
            editingTerm = flashcard.term
            editingDefinition = flashcard.definition
        }
    }
    
    private func getIssueMessage(_ issue: String) -> String
    {
        switch issue
        {
        case "TooLong":
            return "Too long"
        case "TermRepetition":
            return "Term repetition"
        default:
            return "Quality issue"
        }
    }
}

