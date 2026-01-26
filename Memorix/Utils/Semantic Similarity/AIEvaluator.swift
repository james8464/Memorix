
import Foundation
import MLX
import MLXLLM
import MLXLMCommon

// ai verification result
public struct AIVerificationResult
{
    public let isCorrect: Bool
    public let confidence: Double
    public let explanation: String
    public let rawResponse: String
    
    public init(isCorrect: Bool, confidence: Double, explanation: String, rawResponse: String = "")
    {
        self.isCorrect = isCorrect
        self.confidence = confidence
        self.explanation = explanation
        self.rawResponse = rawResponse
    }
}

@Observable
@MainActor
// ai evaluator for semantic similarity
public final class AIEvaluator
{
    private let modelConfiguration = LLMRegistry.qwen2_5_7b
    private let generateParameters = GenerateParameters(maxTokens: 10, temperature: 0.0)
    
    enum LoadState
    {
        case idle
        case loaded(ModelContainer)
    }
    
    private var loadState = LoadState.idle
    public var downloadProgress: Double = 0.0
    public var isDownloading: Bool = false
    public static let shared = AIEvaluator()
    
    private init() {}

    // verify answer using ai
    public func verify(
        userAnswer: String,
        canonicalAnswers: [String]
    ) async -> AIVerificationResult
    {
        // check for canonical answers
        guard !canonicalAnswers.isEmpty else
        {
            return AIVerificationResult(
                isCorrect: false,
                confidence: 0.0,
                explanation: "No canonical answers provided"
            )
        }

        // clean user input
        let userTrimmed = userAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !userTrimmed.isEmpty else
        {
            return AIVerificationResult(
                isCorrect: false,
                confidence: 0.0,
                explanation: "User answer is empty"
            )
        }
        
        let canonicalAnswer = canonicalAnswers[0].trimmingCharacters(in: .whitespacesAndNewlines)
        
        do
        {
            let _isCorrect = try await performVerification(
                userAnswer: userTrimmed,
                canonicalAnswer: canonicalAnswer
            )
            
            let _confidence = _isCorrect ? 0.9 : 0.1
            let _explanation = _isCorrect ?
                "AI verification: Answers have the same meaning" :
                "AI verification: Answers do not have the same meaning"
            
            return AIVerificationResult(
                isCorrect: _isCorrect,
                confidence: _confidence,
                explanation: _explanation
            )
        }
        catch
        {
            return AIVerificationResult(
                isCorrect: false,
                confidence: 0.0,
                explanation: "AI verification failed: \(error.localizedDescription)"
            )
        }
    }

    // load ai model
    private func load() async throws -> ModelContainer
    {
        switch loadState
        {
        case .idle:
            MLX.GPU.set(cacheLimit: 100 * 1024 * 1024)  // 100MB for 7B model
            
            await MainActor.run
            {
                self.downloadProgress = 0.0
                self.isDownloading = true
            }
            
            let _modelContainer = try await LLMModelFactory.shared.loadContainer(
                configuration: modelConfiguration
            )
            {
                _progress in
                Task
                {
                    @MainActor in
                    let _progressValue = _progress.fractionCompleted
                    self.downloadProgress = _progressValue
                }
            }
            
            await MainActor.run
            {
                self.downloadProgress = 1.0
                self.isDownloading = false
            }
            
            loadState = .loaded(_modelContainer)
            return _modelContainer
            
        case .loaded(let _modelContainer):
            await MainActor.run
            {
                self.downloadProgress = 1.0
                self.isDownloading = false
            }
            return _modelContainer
        }
    }

    // perform ai verification
    private func performVerification(
        userAnswer: String,
        canonicalAnswer: String
    ) async throws -> Bool
    {
        let _modelContainer = try await load()

        // setup ai chat prompt
        let _chat: [Chat.Message] =
        [
            .system("You are a semantic equivalence evaluator. You must respond with ONLY 'yes' or 'no' - nothing else. Do not explain or think out loud."),
            .user("Are these two answers semantically equivalent (same meaning)?\n\nAnswer 1: \(canonicalAnswer)\nAnswer 2: \(userAnswer)\n\nRespond with only 'yes' or 'no':")
        ]
        
        let _userInput = UserInput(chat: _chat)
        
        return try await _modelContainer.perform
        {
            (_context: ModelContext) -> Bool in
            let _lmInput = try await _context.processor.prepare(input: _userInput)
            
            let _stream = try MLXLMCommon.generate(
                input: _lmInput,
                parameters: generateParameters,
                context: _context
            )
            
            var _response = ""
            for await _generation in _stream
            {
                if case .chunk(let _chunk) = _generation
                {
                    _response += _chunk
                }
            }
            
            let _cleanResponse = _response.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

            // clean ai response
            let _processedResponse = _cleanResponse
                .replacingOccurrences(of: "<think>", with: "")
                .replacingOccurrences(of: "</think>", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)

            // determine if answers match
            let _isEquivalent: Bool
            if _processedResponse.contains("yes") && !_processedResponse.contains("no")
            {
                _isEquivalent = true
            }
            else if _processedResponse.contains("no") && !_processedResponse.contains("yes")
            {
                _isEquivalent = false
            }
            else if _processedResponse.hasPrefix("yes")
            {
                _isEquivalent = true
            }
            else if _processedResponse.hasPrefix("no")
            {
                _isEquivalent = false
            }
            else
            {
                _isEquivalent = false
            }
            
            return _isEquivalent
        }
    }
}

