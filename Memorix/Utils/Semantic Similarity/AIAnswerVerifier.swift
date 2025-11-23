//
//  AIAnswerVerifier.swift
//  Memorix
//
//  On-device AI verification using Core ML embedding model (all-MiniLM-L6-v2)
//  Provides fallback verification when the semantic similarity algorithm marks an answer as incorrect
//  Requires macOS Sequoia (15.0) or later
//

import Foundation
import CoreML

/// Result of AI verification
public struct AIVerificationResult
{
    /// Whether the AI considers the answer correct
    public let isCorrect: Bool
    
    /// Confidence score (0.0 to 1.0)
    public let confidence: Double
    
    /// Brief explanation of the AI's reasoning
    public let explanation: String
    
    public init(isCorrect: Bool, confidence: Double, explanation: String)
    {
        self.isCorrect = isCorrect
        self.confidence = confidence
        self.explanation = explanation
    }
}

/// On-device AI answer verifier using Core ML embedding model
public final class AIAnswerVerifier
{
    /// Threshold for considering an answer correct (0.0 to 1.0)
    /// Higher values require stronger semantic similarity
    /// Adjusted for proper BERT tokenization - may need fine-tuning based on testing
    private static let similarityThreshold: Double = 0.65
    
    /// Lazy-loaded Core ML model
    private static var _model: MLModel? = nil
    private static let modelLock = NSLock()
    
    /// Tokenizer for converting text to model inputs
    private static let tokenizer = CoreMLTokenizer()
    
    /// Loads the Core ML model from the bundle
    private static func loadModel() -> MLModel?
    {
        modelLock.lock()
        defer { modelLock.unlock() }
        
        if let existingModel = _model
        {
            print("[AIAnswerVerifier] Using cached model instance")
            return existingModel
        }
        
        print("[AIAnswerVerifier] Loading Core ML model from bundle...")
        
        // Try multiple locations and extensions
        var modelURL: URL?
        
        // Try 1: .mlmodelc in subdirectory
        if let url = Bundle.main.url(
            forResource: "all-MiniLM-L6-v2",
            withExtension: "mlmodelc",
            subdirectory: "Utils/Semantic Similarity/Resources"
        ) {
            modelURL = url
            print("[AIAnswerVerifier] Found compiled model (.mlmodelc) in subdirectory")
        }
        // Try 2: .mlpackage in subdirectory
        else if let url = Bundle.main.url(
            forResource: "all-MiniLM-L6-v2",
            withExtension: "mlpackage",
            subdirectory: "Utils/Semantic Similarity/Resources"
        ) {
            modelURL = url
            print("[AIAnswerVerifier] Found model package (.mlpackage) in subdirectory")
        }
        // Try 3: .mlmodelc in root resources
        else if let url = Bundle.main.url(
            forResource: "all-MiniLM-L6-v2",
            withExtension: "mlmodelc"
        ) {
            modelURL = url
            print("[AIAnswerVerifier] Found compiled model (.mlmodelc) in root resources")
        }
        // Try 4: .mlpackage in root resources
        else if let url = Bundle.main.url(
            forResource: "all-MiniLM-L6-v2",
            withExtension: "mlpackage"
        ) {
            modelURL = url
            print("[AIAnswerVerifier] Found model package (.mlpackage) in root resources")
        }
        
        guard let modelURL = modelURL else
        {
            print("[AIAnswerVerifier] ERROR: Could not find model file in bundle")
            print("[AIAnswerVerifier] Searching for model in bundle...")
            
            // Try to find the model file
            if let resourcePath = Bundle.main.resourcePath
            {
                print("[AIAnswerVerifier] Resource path: \(resourcePath)")
                let fileManager = FileManager.default
                if let enumerator = fileManager.enumerator(atPath: resourcePath)
                {
                    for case let file as String in enumerator
                    {
                        if file.contains("all-MiniLM") || file.contains("mlpackage") || file.contains("mlmodelc")
                        {
                            print("[AIAnswerVerifier] Found potential model file: \(file)")
                        }
                    }
                }
            }
            return nil
        }
        
        print("[AIAnswerVerifier] Model URL found: \(modelURL.path)")
        
        do
        {
            let config = MLModelConfiguration()
            config.computeUnits = .all // Use all available compute units (CPU, GPU, Neural Engine)
            print("[AIAnswerVerifier] Model configuration: computeUnits = .all")
            print("[AIAnswerVerifier] Loading model (this may take a moment)...")
            
            let startTime = Date()
            _model = try MLModel(contentsOf: modelURL, configuration: config)
            let loadTime = Date().timeIntervalSince(startTime)
            
            print("[AIAnswerVerifier] ✓ Model loaded successfully in \(String(format: "%.3f", loadTime)) seconds")
            print("[AIAnswerVerifier] Model description: \(_model?.modelDescription.description ?? "N/A")")
            
            return _model
        }
        catch
        {
            print("[AIAnswerVerifier] ERROR loading model: \(error)")
            print("[AIAnswerVerifier] Error details: \(error.localizedDescription)")
            return nil
        }
    }
    
    /// Verifies if a user answer is semantically similar to canonical answers using Core ML embedding model
    /// - Parameters:
    ///   - userAnswer: The user's submitted answer
    ///   - canonicalAnswers: Array of acceptable correct answers
    /// - Returns: AIVerificationResult with correctness, confidence, and explanation
    public static func verify(
        userAnswer: String,
        canonicalAnswers: [String]
    ) -> AIVerificationResult
    {
        print("\n[AIAnswerVerifier] ===== Starting AI Verification =====")
        print("[AIAnswerVerifier] User answer: \"\(userAnswer)\"")
        print("[AIAnswerVerifier] Canonical answers: \(canonicalAnswers)")
        
        guard !canonicalAnswers.isEmpty else
        {
            print("[AIAnswerVerifier] ERROR: No canonical answers provided")
            return AIVerificationResult(
                isCorrect: false,
                confidence: 0.0,
                explanation: "No canonical answers provided"
            )
        }
        
        let userAnswerTrimmed = userAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !userAnswerTrimmed.isEmpty else
        {
            print("[AIAnswerVerifier] ERROR: User answer is empty")
            return AIVerificationResult(
                isCorrect: false,
                confidence: 0.0,
                explanation: "User answer is empty"
            )
        }
        
        // Calculate similarity scores for each canonical answer
        var bestSimilarity: Double = 0.0
        var bestCanonical: String = ""
        
        print("[AIAnswerVerifier] Comparing against \(canonicalAnswers.count) canonical answer(s)...")
        
        for canonical in canonicalAnswers
        {
            let canonicalTrimmed = canonical.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !canonicalTrimmed.isEmpty else { continue }
            
            print("[AIAnswerVerifier] Comparing with: \"\(canonicalTrimmed)\"")
            
            // Use Core ML embedding model for semantic comparison
            let similarity = calculateSemanticSimilarity(
                text1: userAnswerTrimmed,
                text2: canonicalTrimmed
            )
            
            print("[AIAnswerVerifier] Similarity score: \(String(format: "%.4f", similarity))")
            
            if similarity > bestSimilarity
            {
                bestSimilarity = similarity
                bestCanonical = canonicalTrimmed
            }
        }
        
        let isCorrect = bestSimilarity >= similarityThreshold
        let confidence = min(bestSimilarity, 1.0)
        
        print("[AIAnswerVerifier] Best similarity: \(String(format: "%.4f", bestSimilarity)) (threshold: \(similarityThreshold))")
        print("[AIAnswerVerifier] Best match: \"\(bestCanonical)\"")
        print("[AIAnswerVerifier] Result: \(isCorrect ? "CORRECT" : "INCORRECT") (confidence: \(String(format: "%.1f", confidence * 100))%)")
        print("[AIAnswerVerifier] ===== Verification Complete =====\n")
        
        let explanation: String
        if isCorrect
        {
            explanation = String(format: "AI verification: Answer is semantically similar (%.0f%% confidence)", confidence * 100)
        }
        else
        {
            explanation = String(format: "AI verification: Answer may not match expected meaning (%.0f%% similarity)", confidence * 100)
        }
        
        return AIVerificationResult(
            isCorrect: isCorrect,
            confidence: confidence,
            explanation: explanation
        )
    }
    
    /// Calculates semantic similarity between two texts using Core ML embedding model
    private static func calculateSemanticSimilarity(text1: String, text2: String) -> Double
    {
        print("[AIAnswerVerifier] Calculating semantic similarity...")
        print("[AIAnswerVerifier] Text 1: \"\(text1)\"")
        print("[AIAnswerVerifier] Text 2: \"\(text2)\"")
        
        guard let model = loadModel() else
        {
            print("[AIAnswerVerifier] ERROR: Model not available, returning 0.0")
            return 0.0
        }
        
        // Tokenize both texts
        print("[AIAnswerVerifier] Tokenizing text 1...")
        let (inputIds1, attentionMask1) = tokenizer.tokenize(text1)
        print("[AIAnswerVerifier] Text 1 tokenized: \(inputIds1.prefix(10).map { String($0) }.joined(separator: ", "))... (total: \(inputIds1.count) tokens)")
        
        print("[AIAnswerVerifier] Tokenizing text 2...")
        let (inputIds2, attentionMask2) = tokenizer.tokenize(text2)
        print("[AIAnswerVerifier] Text 2 tokenized: \(inputIds2.prefix(10).map { String($0) }.joined(separator: ", "))... (total: \(inputIds2.count) tokens)")
        
        // Get embeddings for both texts
        print("[AIAnswerVerifier] Generating embedding for text 1...")
        guard let embedding1 = getEmbedding(model: model, inputIds: inputIds1, attentionMask: attentionMask1) else
        {
            print("[AIAnswerVerifier] ERROR: Failed to generate embedding for text 1")
            return 0.0
        }
        print("[AIAnswerVerifier] Embedding 1 generated: \(embedding1.count) dimensions")
        print("[AIAnswerVerifier] Embedding 1 sample: [\(embedding1.prefix(5).map { String(format: "%.4f", $0) }.joined(separator: ", "))...]")
        
        print("[AIAnswerVerifier] Generating embedding for text 2...")
        guard let embedding2 = getEmbedding(model: model, inputIds: inputIds2, attentionMask: attentionMask2) else
        {
            print("[AIAnswerVerifier] ERROR: Failed to generate embedding for text 2")
            return 0.0
        }
        print("[AIAnswerVerifier] Embedding 2 generated: \(embedding2.count) dimensions")
        print("[AIAnswerVerifier] Embedding 2 sample: [\(embedding2.prefix(5).map { String(format: "%.4f", $0) }.joined(separator: ", "))...]")
        
        // Calculate cosine similarity
        print("[AIAnswerVerifier] Calculating cosine similarity...")
        let similarity = cosineSimilarity(embedding1, embedding2)
        print("[AIAnswerVerifier] Cosine similarity: \(String(format: "%.4f", similarity))")
        
        return similarity
    }
    
    /// Gets embedding vector from Core ML model
    private static func getEmbedding(model: MLModel, inputIds: [Int32], attentionMask: [Int32]) -> [Double]?
    {
        print("[AIAnswerVerifier] Preparing model input...")
        
        // Convert to MLMultiArray format
        guard let inputIdsArray = try? MLMultiArray(shape: [1, 256], dataType: .int32),
              let attentionMaskArray = try? MLMultiArray(shape: [1, 256], dataType: .int32) else
        {
            print("[AIAnswerVerifier] ERROR: Failed to create MLMultiArray")
            return nil
        }
        
        // Fill arrays (2D array: [batch, sequence_length])
        for i in 0..<min(256, inputIds.count)
        {
            let index = i // For shape [1, 256], index is just i
            inputIdsArray[index] = NSNumber(value: inputIds[i])
            attentionMaskArray[index] = NSNumber(value: attentionMask[i])
        }
        
        print("[AIAnswerVerifier] Input arrays created: input_ids shape [1, 256], attention_mask shape [1, 256]")
        
        // Create input
        guard let input = try? MLDictionaryFeatureProvider(dictionary: [
            "input_ids": MLFeatureValue(multiArray: inputIdsArray),
            "attention_mask": MLFeatureValue(multiArray: attentionMaskArray)
        ]) else
        {
            print("[AIAnswerVerifier] ERROR: Failed to create input dictionary")
            return nil
        }
        
        // Run prediction
        print("[AIAnswerVerifier] Running model prediction...")
        let startTime = Date()
        
        do
        {
            let prediction = try model.prediction(from: input)
            let elapsedTime = Date().timeIntervalSince(startTime)
            print("[AIAnswerVerifier] Prediction completed in \(String(format: "%.3f", elapsedTime)) seconds")
            
            // Log available output features
            print("[AIAnswerVerifier] Available output features: \(prediction.featureNames.joined(separator: ", "))")
            
            // Extract output (the model outputs var_483 which is the embedding)
            // The output shape should be [1, 384] for all-MiniLM-L6-v2
            if let output = prediction.featureValue(for: "var_483")?.multiArrayValue
            {
                print("[AIAnswerVerifier] Found output 'var_483'")
                let result = multiArrayToDoubleArray(output)
                print("[AIAnswerVerifier] Extracted embedding: \(result.count) dimensions")
                return result
            }
            else
            {
                // Try alternative output names
                print("[AIAnswerVerifier] 'var_483' not found, trying first available output...")
                if let firstOutput = prediction.featureNames.first
                {
                    print("[AIAnswerVerifier] Using output feature: '\(firstOutput)'")
                    if let outputValue = prediction.featureValue(for: firstOutput)?.multiArrayValue
                    {
                        let result = multiArrayToDoubleArray(outputValue)
                        print("[AIAnswerVerifier] Extracted embedding: \(result.count) dimensions")
                        return result
                    }
                }
                print("[AIAnswerVerifier] ERROR: No valid output found in prediction")
                return nil
            }
        }
        catch
        {
            print("[AIAnswerVerifier] ERROR during prediction: \(error)")
            print("[AIAnswerVerifier] Error details: \(error.localizedDescription)")
            return nil
        }
    }
    
    /// Converts MLMultiArray to [Double]
    /// The model outputs shape [1, 384] for all-MiniLM-L6-v2, we extract the 384-dim embedding
    private static func multiArrayToDoubleArray(_ multiArray: MLMultiArray) -> [Double]
    {
        var result: [Double] = []
        let count = multiArray.count
        
        // Handle 2D output: [batch_size, embedding_dim]
        // For shape [1, 384], we want the 384 values
        if multiArray.shape.count == 2 && multiArray.shape[0].intValue == 1
        {
            // Extract the single batch's embedding
            let embeddingDim = multiArray.shape[1].intValue
            for i in 0..<embeddingDim
            {
                result.append(multiArray[i].doubleValue)
            }
        }
        else
        {
            // Fallback: extract all values
            for i in 0..<count
            {
                result.append(multiArray[i].doubleValue)
            }
        }
        
        return result
    }
    
    /// Calculates cosine similarity between two embedding vectors
    private static func cosineSimilarity(_ vec1: [Double], _ vec2: [Double]) -> Double
    {
        guard vec1.count == vec2.count, !vec1.isEmpty else
        {
            print("[AIAnswerVerifier] ERROR: Vector dimensions don't match or are empty (vec1: \(vec1.count), vec2: \(vec2.count))")
            return 0.0
        }
        
        // Calculate dot product
        var dotProduct = 0.0
        var norm1 = 0.0
        var norm2 = 0.0
        
        for i in 0..<vec1.count
        {
            dotProduct += vec1[i] * vec2[i]
            norm1 += vec1[i] * vec1[i]
            norm2 += vec2[i] * vec2[i]
        }
        
        let magnitude = sqrt(norm1) * sqrt(norm2)
        guard magnitude > 0.0 else
        {
            print("[AIAnswerVerifier] ERROR: Zero magnitude in cosine similarity calculation")
            return 0.0
        }
        
        let similarity = dotProduct / magnitude
        print("[AIAnswerVerifier] Cosine similarity calculation: dotProduct=\(String(format: "%.4f", dotProduct)), magnitude=\(String(format: "%.4f", magnitude)), similarity=\(String(format: "%.4f", similarity))")
        
        return similarity
    }
}

