//
//  CoreMLTokenizer.swift
//  Memorix
//
//  BERT tokenizer for all-MiniLM-L6-v2 model
//  Uses actual BERT vocabulary file for proper tokenization
//

import Foundation

/// BERT tokenizer that converts text to input_ids and attention_mask using the actual vocabulary
final class CoreMLTokenizer
{
    private let maxLength: Int = 256
    private let padTokenId: Int32 = 0
    private let clsTokenId: Int32 = 101  // [CLS] token
    private let sepTokenId: Int32 = 102  // [SEP] token
    private let unkTokenId: Int32 = 100  // [UNK] token
    
    // Vocabulary: maps token string to token ID
    private var vocabulary: [String: Int32] = [:]
    private var vocabularyLoaded: Bool = false
    
    init()
    {
        loadVocabulary()
    }
    
    /// Loads the BERT vocabulary from vocab.txt file
    private func loadVocabulary()
    {
        guard let vocabPath = Bundle.main.path(
            forResource: "vocab",
            ofType: "txt",
            inDirectory: "Utils/Semantic Similarity/Resources"
        ) else
        {
            print("[CoreMLTokenizer] WARNING: Could not find vocab.txt, using fallback tokenization")
            return
        }
        
        do
        {
            let vocabContent = try String(contentsOfFile: vocabPath, encoding: .utf8)
            let lines = vocabContent.components(separatedBy: .newlines)
            
            for (index, token) in lines.enumerated()
            {
                if !token.isEmpty
                {
                    vocabulary[token] = Int32(index)
                }
            }
            
            vocabularyLoaded = true
            print("[CoreMLTokenizer] Loaded vocabulary: \(vocabulary.count) tokens")
        }
        catch
        {
            print("[CoreMLTokenizer] ERROR loading vocabulary: \(error)")
        }
    }
    
    /// Tokenizes text into input_ids and attention_mask arrays using BERT WordPiece tokenization
    /// - Parameter text: Input text to tokenize
    /// - Returns: Tuple of (input_ids, attention_mask) as [Int32] arrays
    func tokenize(_ text: String) -> (inputIds: [Int32], attentionMask: [Int32])
    {
        var inputIds: [Int32] = []
        inputIds.append(clsTokenId) // [CLS] token at start
        
        // Basic tokenization: split on whitespace and punctuation
        let words = basicTokenize(text)
        
        // Convert words to BERT tokens using WordPiece
        for word in words
        {
            let wordPieceTokens = wordPieceTokenize(word)
            for token in wordPieceTokens
            {
                if inputIds.count >= maxLength - 1 // Reserve space for [SEP]
                {
                    break
                }
                let tokenId = tokenToId(token)
                inputIds.append(tokenId)
            }
        }
        
        inputIds.append(sepTokenId) // [SEP] token at end
        
        // Pad to maxLength
        while inputIds.count < maxLength
        {
            inputIds.append(padTokenId)
        }
        
        // Truncate if too long
        if inputIds.count > maxLength
        {
            inputIds = Array(inputIds.prefix(maxLength))
            inputIds[maxLength - 1] = sepTokenId // Ensure [SEP] at end
        }
        
        // Create attention mask (1 for real tokens, 0 for padding)
        let realTokenCount = min(inputIds.count, maxLength)
        var attentionMask = Array(repeating: Int32(1), count: realTokenCount)
        // Find where padding starts
        if let firstPadIndex = inputIds.firstIndex(of: padTokenId)
        {
            attentionMask = Array(repeating: Int32(1), count: firstPadIndex)
            attentionMask += Array(repeating: Int32(0), count: maxLength - firstPadIndex)
        }
        else
        {
            attentionMask = Array(repeating: Int32(1), count: realTokenCount)
            if realTokenCount < maxLength
            {
                attentionMask += Array(repeating: Int32(0), count: maxLength - realTokenCount)
            }
        }
        
        return (inputIds, attentionMask)
    }
    
    /// Basic tokenization: splits text into words
    private func basicTokenize(_ text: String) -> [String]
    {
        // Lowercase and split on whitespace
        let lowercased = text.lowercased()
        var words: [String] = []
        var currentWord = ""
        
        for char in lowercased
        {
            if char.isWhitespace || char.isNewline
            {
                if !currentWord.isEmpty
                {
                    words.append(currentWord)
                    currentWord = ""
                }
            }
            else if char.isLetter || char.isNumber
            {
                currentWord.append(char)
            }
            else
            {
                // Punctuation - add current word if any, then add punctuation as separate token
                if !currentWord.isEmpty
                {
                    words.append(currentWord)
                    currentWord = ""
                }
                words.append(String(char))
            }
        }
        
        if !currentWord.isEmpty
        {
            words.append(currentWord)
        }
        
        return words.filter { !$0.isEmpty }
    }
    
    /// WordPiece tokenization: splits words into subwords
    private func wordPieceTokenize(_ word: String) -> [String]
    {
        // If word is in vocabulary, return it as-is
        if vocabularyLoaded && vocabulary[word] != nil
        {
            return [word]
        }
        
            // Try to split into subwords (WordPiece algorithm)
            // This is a simplified version - full WordPiece is more complex
            var tokens: [String] = []
            let remaining = word
            var start = 0
        
        while start < remaining.count
        {
            var found = false
            var end = remaining.count
            
            // Try to find longest matching subword from vocabulary
            while end > start
            {
                let subword = String(remaining[remaining.index(remaining.startIndex, offsetBy: start)..<remaining.index(remaining.startIndex, offsetBy: end)])
                let subwordWithPrefix = "##" + subword
                
                if vocabularyLoaded
                {
                    if start == 0 && vocabulary[subword] != nil
                    {
                        tokens.append(subword)
                        start = end
                        found = true
                        break
                    }
                    else if start > 0 && vocabulary[subwordWithPrefix] != nil
                    {
                        tokens.append(subwordWithPrefix)
                        start = end
                        found = true
                        break
                    }
                }
                
                end -= 1
            }
            
            if !found
            {
                // No match found, use character-level or UNK
                if vocabularyLoaded
                {
                    tokens.append("[UNK]")
                }
                else
                {
                    // Fallback: split into characters
                    let char = String(remaining[remaining.index(remaining.startIndex, offsetBy: start)])
                    tokens.append(char)
                }
                start += 1
            }
        }
        
        return tokens.isEmpty ? [word] : tokens
    }
    
    /// Converts a token string to its token ID
    private func tokenToId(_ token: String) -> Int32
    {
        if vocabularyLoaded
        {
            return vocabulary[token] ?? unkTokenId
        }
        else
        {
            // Fallback: use hash-based mapping (not ideal but better than nothing)
            let hash = abs(token.hashValue)
            return Int32((hash % 20000) + 1000)
        }
    }
}

