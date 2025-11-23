//
//  AIAnswerVerifier.swift
//  Memorix
//
//  Uses Core ML to verify answers when the main algorithm gets it wrong
//  Model: all-MiniLM-L6-v2 (embedding model, not a chat model)
//

import Foundation
import CoreML

public struct AIVerificationResult
{
    public let isCorrect: Bool
    public let confidence: Double
    public let explanation: String
    
    public init(isCorrect: Bool, confidence: Double, explanation: String)
    {
        self.isCorrect = isCorrect
        self.confidence = confidence
        self.explanation = explanation
    }
}

public final class AIAnswerVerifier
{
    // Threshold for what counts as "correct" - might need to tweak this
    private static let similarityThreshold: Double = 0.65
    
    // Cache the model so we don't reload it every time
    private static var _model: MLModel? = nil
    private static let modelLock = NSLock()
    
    private static let tokenizer = CoreMLTokenizer()
    
    // Load model from bundle - tries a few different locations
    private static func loadModel() -> MLModel?
    {
        modelLock.lock()
        defer { modelLock.unlock() }
        
        if let existingModel = _model
        {
            return existingModel
        }
        
        var modelURL: URL?
        
        if let url = Bundle.main.url(
            forResource: "all-MiniLM-L6-v2",
            withExtension: "mlmodelc",
            subdirectory: "Utils/Semantic Similarity/Resources"
        ) {
            modelURL = url
        }
        else if let url = Bundle.main.url(
            forResource: "all-MiniLM-L6-v2",
            withExtension: "mlpackage",
            subdirectory: "Utils/Semantic Similarity/Resources"
        ) {
            modelURL = url
        }
        else if let url = Bundle.main.url(
            forResource: "all-MiniLM-L6-v2",
            withExtension: "mlmodelc"
        ) {
            modelURL = url
        }
        else if let url = Bundle.main.url(
            forResource: "all-MiniLM-L6-v2",
            withExtension: "mlpackage"
        ) {
            modelURL = url
        }
        
        guard let modelURL = modelURL else
        {
            return nil
        }
        
        do
        {
            let config = MLModelConfiguration()
            config.computeUnits = .all
            _model = try MLModel(contentsOf: modelURL, configuration: config)
            return _model
        }
        catch
        {
            return nil
        }
    }
    
    public static func verify(
        userAnswer: String,
        canonicalAnswers: [String]
    ) -> AIVerificationResult
    {
        guard !canonicalAnswers.isEmpty else
        {
            return AIVerificationResult(
                isCorrect: false,
                confidence: 0.0,
                explanation: "No canonical answers provided"
            )
        }
        
        let userTrimmed = userAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !userTrimmed.isEmpty else
        {
            return AIVerificationResult(
                isCorrect: false,
                confidence: 0.0,
                explanation: "User answer is empty"
            )
        }
        
        var bestScore: Double = 0.0
        
        for canonical in canonicalAnswers
        {
            let canonTrimmed = canonical.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !canonTrimmed.isEmpty else { continue }
            
            let score = calculateSemanticSimilarity(text1: userTrimmed, text2: canonTrimmed)
            
            if score > bestScore
            {
                bestScore = score
            }
        }
        
        let isCorrect = bestScore >= similarityThreshold
        let confidence = min(bestScore, 1.0)
        
        let explanation = isCorrect
            ? String(format: "AI verification: Answer is semantically similar (%.0f%% confidence)", confidence * 100)
            : String(format: "AI verification: Answer may not match expected meaning (%.0f%% similarity)", confidence * 100)
        
        return AIVerificationResult(
            isCorrect: isCorrect,
            confidence: confidence,
            explanation: explanation
        )
    }
    
    // Get embeddings for both texts and compare them
    private static func calculateSemanticSimilarity(text1: String, text2: String) -> Double
    {
        guard let model = loadModel() else
        {
            return 0.0
        }
        
        let (ids1, mask1) = tokenizer.tokenize(text1)
        let (ids2, mask2) = tokenizer.tokenize(text2)
        
        guard let emb1 = getEmbedding(model: model, inputIds: ids1, attentionMask: mask1),
              let emb2 = getEmbedding(model: model, inputIds: ids2, attentionMask: mask2) else
        {
            return 0.0
        }
        
        return cosineSimilarity(emb1, emb2)
    }
    
    // Run the model to get an embedding vector
    private static func getEmbedding(model: MLModel, inputIds: [Int32], attentionMask: [Int32]) -> [Double]?
    {
        guard let idsArray = try? MLMultiArray(shape: [1, 256], dataType: .int32),
              let maskArray = try? MLMultiArray(shape: [1, 256], dataType: .int32) else
        {
            return nil
        }
        
        // Fill the arrays
        for i in 0..<min(256, inputIds.count)
        {
            idsArray[i] = NSNumber(value: inputIds[i])
            maskArray[i] = NSNumber(value: attentionMask[i])
        }
        
        guard let input = try? MLDictionaryFeatureProvider(dictionary: [
            "input_ids": MLFeatureValue(multiArray: idsArray),
            "attention_mask": MLFeatureValue(multiArray: maskArray)
        ]) else
        {
            return nil
        }
        
        do
        {
            let prediction = try model.prediction(from: input)
            
            // The model outputs "var_483" - not sure why that name but it works
            if let output = prediction.featureValue(for: "var_483")?.multiArrayValue
            {
                return multiArrayToDoubleArray(output)
            }
            // Fallback: try the first output if var_483 doesn't exist
            else if let firstOutput = prediction.featureNames.first,
                    let outputValue = prediction.featureValue(for: firstOutput)?.multiArrayValue
            {
                return multiArrayToDoubleArray(outputValue)
            }
        }
        catch
        {
            return nil
        }
        
        return nil
    }
    
    // Convert MLMultiArray to regular array
    // Model outputs [1, 384] so we just take the 384 values
    private static func multiArrayToDoubleArray(_ multiArray: MLMultiArray) -> [Double]
    {
        var result: [Double] = []
        
        if multiArray.shape.count == 2 && multiArray.shape[0].intValue == 1
        {
            let dim = multiArray.shape[1].intValue
            for i in 0..<dim
            {
                result.append(multiArray[i].doubleValue)
            }
        }
        else
        {
            // Just grab everything if shape is unexpected
            for i in 0..<multiArray.count
            {
                result.append(multiArray[i].doubleValue)
            }
        }
        
        return result
    }
    
    // Cosine similarity - standard way to compare embedding vectors
    private static func cosineSimilarity(_ vec1: [Double], _ vec2: [Double]) -> Double
    {
        guard vec1.count == vec2.count, !vec1.isEmpty else { return 0.0 }
        
        var dot = 0.0
        var norm1 = 0.0
        var norm2 = 0.0
        
        for i in 0..<vec1.count
        {
            dot += vec1[i] * vec2[i]
            norm1 += vec1[i] * vec1[i]
            norm2 += vec2[i] * vec2[i]
        }
        
        let mag = sqrt(norm1) * sqrt(norm2)
        guard mag > 0.0 else { return 0.0 }
        
        return dot / mag
    }
}

