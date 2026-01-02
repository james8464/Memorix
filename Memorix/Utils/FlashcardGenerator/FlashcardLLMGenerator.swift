// humanised

import Foundation
import MLX
import MLXLLM
import MLXLMCommon

@MainActor
class FlashcardLLMGenerator
{
    private let _modelConfiguration = LLMRegistry.qwen2_5_7b
    private let _generateParameters = GenerateParameters(
        maxTokens: 4000,
        temperature: 0.4
    )
    
    enum LoadState
    {
        case idle
        case loaded(ModelContainer)
    }
    
    private var _loadState = LoadState.idle
    private var _isUnloading = false
    public var downloadProgress: Double = 0.0
    public var isDownloading: Bool = false
    public static let shared = FlashcardLLMGenerator()
    
    private init() {}
    
    public func generateFlashcards(from notes: String) async throws -> [(String, String)]
    {
        let _cleanedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !_cleanedNotes.isEmpty else
        {
            throw FlashcardGenerationError.emptyInput
        }
        
        let _modelContainer = try await load()
        
        let _systemPrompt = """
        You are a flashcard extraction assistant.
        
        CRITICAL RULES:
        1) Extract ALL key concepts from the notes - create separate flashcards for each distinct topic, 
           method, advantage, disadvantage, or important detail. Do NOT combine multiple concepts into 
           one flashcard.
        2) Every term MUST be formatted as a question or statement. Use varied question structures based on 
           what makes sense for each concept. Examples:
           - "What is/are..." (for definitions)
           - "How does/do..." (for processes or methods)
           - "Why..." (for reasons or explanations)
           - "When..." (for timing or conditions)
           - "Where..." (for locations or contexts)
           - "List..." (for multiple items)
           - "True or false:..." (for statements to verify)
           - "Explain..." (for concepts needing explanation)
           - "Define..." (for terms)
           - "What are the advantages/disadvantages of..." (for pros/cons)
           - "Which..." (for choices or comparisons)
           - "Name..." (for identification)
           Mix up the question formats - don't use the same structure for every flashcard. Choose the format 
           that best fits each concept. Never use plain noun phrases.
        3) Every definition MUST be concise. Aim for 1 sentence long
           Definitions shouldn't be in full sentences - use fragments, keywords, or short phrases. 
           Never write paragraphs. It should be snappy. 
        4) You MUST return a valid JSON array where EVERY item is an object with exactly two keys: 
           "term" and "definition". Format: [{"term": "...", "definition": "..."}, ...]. 
           NEVER use arrays like ["term", "definition"] - always use objects.
        5) Generate as many flashcards as possible, using only the information given. 
        """
        
        let _userPrompt = """
        Extract as many concise flashcards as you can from these notes below. The term side of the flashcard should be phrased as a question or statement, using varied question formats that best fit each concept. The definition side should be as concise as possible, not using full sentences. Generate as many flashcards from the information given as possible, covering every aspect of information mentioned, ensuring that each term has an associated definition. 
        
        \(_cleanedNotes)
        
        NOTE:
        1. Return ONLY a valid JSON array. EVERY item MUST be an object: {"term": "...", "definition": "..."}
        2. Vary your question formats - use different structures like "What is/are", "How does", "Why", "When", "List", "True or false:", "Explain", "Define", "Which", "Name", etc. Choose the format that best fits each concept.
        
        CORRECT FORMAT example (note the varied question structures):
        [
          {"term": "What is transmission error?", "definition": "Electrical interference or power surges"},
          {"term": "How do parity bits work?", "definition": "Error detection using odd/even bit counting"},
          {"term": "What are the disadvantages of parity bits?", "definition": "Cannot detect even-numbered bit errors or correct errors"},
          {"term": "Explain majority voting", "definition": "Sending each bit three times for error detection"},
          {"term": "When is checksum used?", "definition": "Sum of all bytes calculated and sent with data"},
          {"term": "True or false: Check digits can correct errors", "definition": "False - they only detect errors"},
          {"term": "List the error detection methods", "definition": "Parity bits, majority voting, checksum, check digit"}
        ]
        
        WRONG FORMAT (DO NOT USE):
        [["What are parity bits?", "Error detection method"]]
        
        Return ONLY the JSON array, nothing else.
        """
        
        let _chat: [Chat.Message] =
        [
            .system(_systemPrompt),
            .user(_userPrompt)
        ]
        
        let _userInput = UserInput(chat: _chat)
        
        let _response = try await _modelContainer.perform
        {
            (_context: ModelContext) -> String in
            try Task.checkCancellation()
            
            let _lmInput = try await _context.processor.prepare(input: _userInput)
            
            try Task.checkCancellation()
            
            let _stream = try MLXLMCommon.generate(
                input: _lmInput,
                parameters: _generateParameters,
                context: _context
            )
            
            var _fullResponse = ""
            for await _generation in _stream
            {
                try Task.checkCancellation()
                
                if case .chunk(let _chunk) = _generation
                {
                    _fullResponse += _chunk
                    try Task.checkCancellation()
                }
            }
            
            return _fullResponse
        }
        
        return try parseFlashcardJSON(_response)
    }
    
    private func load() async throws -> ModelContainer
    {
        switch _loadState
        {
        case .loaded(let _container):
            return _container
            
        case .idle:
            let _container = try await loadModel()
            _loadState = .loaded(_container)
            return _container
        }
    }
    
    private func loadModel() async throws -> ModelContainer
    {
        MLX.GPU.set(cacheLimit: 100 * 1024 * 1024)
        
        await MainActor.run
        {
            self.downloadProgress = 0.0
            self.isDownloading = true
        }
        
        let _container = try await LLMModelFactory.shared.loadContainer(
            configuration: _modelConfiguration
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
        
        return _container
    }
    
    func unloadModel()
    {
        // prevents multiple simultaneous unload calls
        guard !_isUnloading else { return }
        
        _isUnloading = true
        defer { _isUnloading = false }
        
        switch _loadState
        {
        case .idle:
            // already unloaded, nothing to do
            return
            
        case .loaded:
            _loadState = .idle
            
            autoreleasepool
            {
                // helps force memory cleanup
            }
        }
    }
    
    private func parseFlashcardJSON(_ response: String) throws -> [(String, String)]
    {
        var _cleaned = response.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if _cleaned.contains("```")
        {
            if let _codeStart = _cleaned.range(of: "```json")
            {
                let _afterStart = String(_cleaned[_codeStart.upperBound...])
                if let _codeEnd = _afterStart.range(of: "```")
                {
                    _cleaned = String(_afterStart[..<_codeEnd.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                }
                else
                {
                    _cleaned = _afterStart.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            else if let _codeStart = _cleaned.range(of: "```")
            {
                let _afterStart = String(_cleaned[_codeStart.upperBound...])
                if let _codeEnd = _afterStart.range(of: "```")
                {
                    _cleaned = String(_afterStart[..<_codeEnd.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                }
                else
                {
                    _cleaned = _afterStart.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }
        
        guard let _jsonStart = _cleaned.range(of: "[") else
        {
            throw FlashcardGenerationError.invalidJSON
        }
        
        _cleaned = String(_cleaned[_jsonStart.lowerBound...])
        
        var _bracketCount = 0
        var _braceCount = 0
        var _endIndex: String.Index? = nil
        var _inString = false
        var _escapeNext = false
        
        for _index in _cleaned.indices
        {
            let _char = _cleaned[_index]
            
            if _escapeNext
            {
                _escapeNext = false
                continue
            }
            
            if _char == "\\"
            {
                _escapeNext = true
                continue
            }
            
            if _char == "\"" && !_escapeNext
            {
                _inString.toggle()
                continue
            }
            
            if _inString
            {
                continue
            }
            
            if _char == "["
            {
                _bracketCount += 1
            }
            else if _char == "]"
            {
                _bracketCount -= 1
                if _bracketCount == 0 && _braceCount == 0
                {
                    _endIndex = _cleaned.index(after: _index)
                    break
                }
            }
            else if _char == "{"
            {
                _braceCount += 1
            }
            else if _char == "}"
            {
                _braceCount -= 1
            }
        }
        
        if let _end = _endIndex
        {
            _cleaned = String(_cleaned[..<_end])
        }
        else if let _jsonEnd = _cleaned.range(of: "]", options: .backwards)
        {
            _cleaned = String(_cleaned[..<_jsonEnd.upperBound])
        }
        else
        {
            // response may be truncated, try to extract complete objects
            var _extractedObjects: [String] = []
            var _currentObject = ""
            var _objectBraceCount = 0
            var _inString = false
            var _escapeNext = false
            
            for _char in _cleaned
            {
                if _escapeNext
                {
                    _currentObject.append(_char)
                    _escapeNext = false
                    continue
                }
                
                if _char == "\\"
                {
                    _currentObject.append(_char)
                    _escapeNext = true
                    continue
                }
                
                if _char == "\"" && !_escapeNext
                {
                    _inString.toggle()
                    _currentObject.append(_char)
                    continue
                }
                
                if _inString
                {
                    _currentObject.append(_char)
                    continue
                }
                
                if _char == "{"
                {
                    if _objectBraceCount == 0
                    {
                        _currentObject = "{"
                    }
                    else
                    {
                        _currentObject.append(_char)
                    }
                    _objectBraceCount += 1
                }
                else if _char == "}"
                {
                    _currentObject.append(_char)
                    _objectBraceCount -= 1
                    
                    if _objectBraceCount == 0
                    {
                        if _currentObject.contains("\"term\"") && _currentObject.contains("\"definition\"")
                        {
                            _extractedObjects.append(_currentObject)
                        }
                        _currentObject = ""
                    }
                }
                else if _objectBraceCount > 0
                {
                    _currentObject.append(_char)
                }
            }
            
            if _extractedObjects.count > 0
            {
                let _reconstructedJSON = "[" + _extractedObjects.joined(separator: ", ") + "]"
                _cleaned = _reconstructedJSON
            }
            else
            {
                throw FlashcardGenerationError.invalidJSON
            }
        }
        
        // converts array format ["term", "definition"] to object format
        let _arrayPattern = #"\["([^"]+)",\s*"([^"]+)"\]"#
        var _regex: NSRegularExpression?
        
        do
        {
            _regex = try NSRegularExpression(pattern: _arrayPattern, options: [])
        }
        catch
        {
            // pattern is hardcoded so shouldn't fail, but handle it anyway
        }
        
        if let _regex = _regex
        {
            let _nsString = _cleaned as NSString
            let _range = NSRange(location: 0, length: _nsString.length)
            let _matches = _regex.matches(in: _cleaned, options: [], range: _range)
            
            if _matches.count > 0
            {
                var _fixedJson = _cleaned
                
                for _match in _matches.reversed()
                {
                    if _match.numberOfRanges == 3
                    {
                        let _term = _nsString.substring(with: _match.range(at: 1))
                        let _def = _nsString.substring(with: _match.range(at: 2))
                        let _replacement = "{\"term\": \"\(_term)\", \"definition\": \"\(_def)\"}"
                        _fixedJson = (_fixedJson as NSString).replacingCharacters(in: _match.range, with: _replacement)
                    }
                }
                
                _cleaned = _fixedJson
            }
        }
        
        guard let _data = _cleaned.data(using: .utf8) else
        {
            throw FlashcardGenerationError.invalidJSON
        }
        
        var _jsonArray: [Any]?
        
        do
        {
            let _parsed = try JSONSerialization.jsonObject(with: _data)
            
            if let _dictArray = _parsed as? [[String: Any]]
            {
                _jsonArray = _dictArray
            }
            else if let _array = _parsed as? [Any]
            {
                _jsonArray = _array
            }
        }
        catch
        {
            // parse error occurred, will be handled by nil check below
        }
        
        if _jsonArray == nil
        {
            var _fixed = _cleaned
            
            // removes trailing commas before brackets/braces
            _fixed = _fixed.replacingOccurrences(
                of: ",\\s*\\]",
                with: "]",
                options: .regularExpression
            )
            _fixed = _fixed.replacingOccurrences(
                of: ",\\s*\\}",
                with: "}",
                options: .regularExpression
            )
            
            // fixes missing closing quotes - LLM sometimes forgets them
            _fixed = _fixed.replacingOccurrences(
                of: "\"definition\":\\s*\"([^\"]+?)\\}\\s*\\]",
                with: "\"definition\": \"$1\"}\\s*]",
                options: .regularExpression
            )
            _fixed = _fixed.replacingOccurrences(
                of: "\"([^\"]+)\":\\s*\"([^\"]+?)\\}\\s*\"",
                with: "\"$1\": \"$2\"}\\s*\"",
                options: .regularExpression
            )
            _fixed = _fixed.replacingOccurrences(
                of: "([^\"\\]\\}\"])\\}\\s*\\]\\s*$",
                with: "$1\"}\\s*]",
                options: .regularExpression
            )
            _fixed = _fixed.replacingOccurrences(
                of: "\"([^\"]+?)\\}\\s*\\]",
                with: "\"$1\"}\\s*]",
                options: .regularExpression
            )
            _fixed = _fixed.replacingOccurrences(
                of: "\"definition\":\\s*\"([^\"]+?)\\}\\s*\\]\\s*$",
                with: "\"definition\": \"$1\"}\\s*]",
                options: .regularExpression
            )
            _fixed = _fixed.replacingOccurrences(
                of: "\"([^\"]+?)\\}\\s*\\]\\s*$",
                with: "\"$1\"}\\s*]",
                options: .regularExpression
            )
            
            if let _fixedData = _fixed.data(using: .utf8)
            {
                do
                {
                    let _parsed = try JSONSerialization.jsonObject(with: _fixedData)
                    
                    if let _dictArray = _parsed as? [[String: Any]]
                    {
                        _jsonArray = _dictArray
                    }
                    else if let _array = _parsed as? [Any]
                    {
                        _jsonArray = _array
                    }
                }
                catch
                {
                    // parse error occurred, will be handled by nil check below
                }
            }
        }
        
        guard let _jsonArray = _jsonArray else
        {
            throw FlashcardGenerationError.invalidJSON
        }
        
        var _flashcards: [(String, String)] = []
        
        for (_, _item) in _jsonArray.enumerated()
        {
            var _term: String? = nil
            var _definition: String? = nil
            
            // tries object format first
            if let _dict = _item as? [String: Any]
            {
                _term = _dict["term"] as? String
                _definition = _dict["definition"] as? String
            }
            // falls back to array format if needed
            else if let _array = _item as? [Any], _array.count >= 2
            {
                _term = _array[0] as? String
                _definition = _array[1] as? String
            }
            
            guard let _finalTerm = _term, let _finalDef = _definition else
            {
                continue
            }
            
            let _trimmedTerm = _finalTerm.trimmingCharacters(in: .whitespacesAndNewlines)
            let _trimmedDef = _finalDef.trimmingCharacters(in: .whitespacesAndNewlines)
            
            if !_trimmedTerm.isEmpty && !_trimmedDef.isEmpty
            {
                _flashcards.append((_trimmedTerm, _trimmedDef))
            }
        }
        
        if _flashcards.isEmpty
        {
            throw FlashcardGenerationError.noFlashcardsFound
        }
        
        return _flashcards
    }
}

