//
//  AIEvaluator.swift
//  Memorix
//
//  MLX Swift implementation for AI answer verification
//  Based on patterns from mlx-swift-examples
//

import Foundation
import MLX
import MLXLLM
import MLXLMCommon

/// Result structure for AI verification
public struct AIVerificationResult {
    public let isCorrect: Bool
    public let confidence: Double
    public let explanation: String
    public let rawResponse: String
    
    public init(isCorrect: Bool, confidence: Double, explanation: String, rawResponse: String = "") {
        self.isCorrect = isCorrect
        self.confidence = confidence
        self.explanation = explanation
        self.rawResponse = rawResponse
    }
}

@Observable
@MainActor
public final class AIEvaluator {
    
    /// Model configuration - using model without thinking mode for cleaner responses
    private let modelConfiguration = LLMRegistry.qwen2_5_1_5b
    
    /// Generation parameters optimized for yes/no responses
    private let generateParameters = GenerateParameters(maxTokens: 10, temperature: 0.0)
    
    /// Loading state management
    enum LoadState {
        case idle
        case loaded(ModelContainer)
    }
    
    private var loadState = LoadState.idle
    
    /// Download progress (0.0 to 1.0) - published for UI updates
    public var downloadProgress: Double = 0.0
    
    /// Whether the model is currently being downloaded
    public var isDownloading: Bool = false
    
    /// Singleton instance for model reuse
    public static let shared = AIEvaluator()
    
    private init() {}
    
    /// Main verification function
    /// - Parameters:
    ///   - userAnswer: The user's answer to verify
    ///   - canonicalAnswers: Array of correct answers to compare against
    /// - Returns: AIVerificationResult with correctness, confidence, and explanation
    public func verify(
        userAnswer: String,
        canonicalAnswers: [String]
    ) async -> AIVerificationResult {
        guard !canonicalAnswers.isEmpty else {
            return AIVerificationResult(
                isCorrect: false,
                confidence: 0.0,
                explanation: "No canonical answers provided"
            )
        }
        
        let userTrimmed = userAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !userTrimmed.isEmpty else {
            return AIVerificationResult(
                isCorrect: false,
                confidence: 0.0,
                explanation: "User answer is empty"
            )
        }
        
        // Use the first canonical answer for comparison
        let canonicalAnswer = canonicalAnswers[0].trimmingCharacters(in: .whitespacesAndNewlines)
        
        do {
            let isCorrect = try await performVerification(
                userAnswer: userTrimmed,
                canonicalAnswer: canonicalAnswer
            )
            
            return AIVerificationResult(
                isCorrect: isCorrect,
                confidence: isCorrect ? 0.9 : 0.1,
                explanation: isCorrect ? 
                    "AI verification: Answers have the same meaning" : 
                    "AI verification: Answers do not have the same meaning"
            )
        } catch {
            return AIVerificationResult(
                isCorrect: false,
                confidence: 0.0,
                explanation: "AI verification failed: \(error.localizedDescription)"
            )
        }
    }
    
    /// Load and return the model container - can be called multiple times
    /// Subsequent calls return the cached model
    private func load() async throws -> ModelContainer {
        switch loadState {
        case .idle:
            // Set GPU cache limit to manage memory usage (from example)
            MLX.GPU.set(cacheLimit: 20 * 1024 * 1024)
            
            // Reset progress and set downloading state
            await MainActor.run {
                self.downloadProgress = 0.0
                self.isDownloading = true
            }
            
            let modelContainer = try await LLMModelFactory.shared.loadContainer(
                configuration: modelConfiguration
            ) { progress in
                // Update UI progress
                Task { @MainActor in
                    let progressValue = progress.fractionCompleted
                    self.downloadProgress = progressValue
                    print("[AIEvaluator] Loading model: \(Int(progressValue * 100))%")
                }
            }
            
            // Download complete
            await MainActor.run {
                self.downloadProgress = 1.0
                self.isDownloading = false
            }
            
            print("[AIEvaluator] Model loaded: \(modelConfiguration.name)")
            loadState = .loaded(modelContainer)
            return modelContainer
            
        case .loaded(let modelContainer):
            // Model already loaded, ensure progress is complete
            await MainActor.run {
                self.downloadProgress = 1.0
                self.isDownloading = false
            }
            return modelContainer
        }
    }
    
    /// Perform the actual LLM verification using MLXLMCommon
    /// - Parameters:
    ///   - userAnswer: User's answer
    ///   - canonicalAnswer: Correct answer to compare against
    /// - Returns: Boolean indicating if answers are semantically equivalent
    private func performVerification(
        userAnswer: String,
        canonicalAnswer: String
    ) async throws -> Bool {
        let modelContainer = try await load()
        
        // Create chat messages for semantic equivalence evaluation
        let chat: [Chat.Message] = [
            .system("You are a semantic equivalence evaluator. You must respond with ONLY 'yes' or 'no' - nothing else. Do not explain or think out loud."),
            .user("Are these two answers semantically equivalent (same meaning)?\n\nAnswer 1: \(canonicalAnswer)\nAnswer 2: \(userAnswer)\n\nRespond with only 'yes' or 'no':")
        ]
        
        let userInput = UserInput(chat: chat)
        
        // Perform inference using the model container
        return try await modelContainer.perform { (context: ModelContext) -> Bool in
            let lmInput = try await context.processor.prepare(input: userInput)
            
            let stream = try MLXLMCommon.generate(
                input: lmInput, 
                parameters: generateParameters, 
                context: context
            )
            
            var response = ""
            for await generation in stream {
                if case .chunk(let chunk) = generation {
                    response += chunk
                }
            }
            
            // Parse response - look for "yes" or "no" anywhere in the response
            let cleanResponse = response.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            
            // Remove any thinking tags or extra content
            let processedResponse = cleanResponse
                .replacingOccurrences(of: "<think>", with: "")
                .replacingOccurrences(of: "</think>", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            
            // Look for yes/no in the response
            let isEquivalent: Bool
            if processedResponse.contains("yes") && !processedResponse.contains("no") {
                isEquivalent = true
            } else if processedResponse.contains("no") && !processedResponse.contains("yes") {
                isEquivalent = false
            } else if processedResponse.hasPrefix("yes") {
                isEquivalent = true
            } else if processedResponse.hasPrefix("no") {
                isEquivalent = false
            } else {
                // Default to false if unclear
                isEquivalent = false
            }
            
            print("[AIEvaluator] Raw response: '\(response)'")
            print("[AIEvaluator] Processed: '\(processedResponse)' -> \(isEquivalent)")
            
            return isEquivalent
        }
    }
}
