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
        maxTokens: 800,
        temperature: 0.4
    )
    
    enum LoadState
    {
        case idle
        case loaded(ModelContainer)
    }
    
    private var _loadState = LoadState.idle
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
            let _lmInput = try await _context.processor.prepare(input: _userInput)
            
            let _stream = try MLXLMCommon.generate(
                input: _lmInput,
                parameters: _generateParameters,
                context: _context
            )
            
            var _fullResponse = ""
            for await _generation in _stream
            {
                if case .chunk(let _chunk) = _generation
                {
                    _fullResponse += _chunk
                }
            }
            
            print("🔵 [FlashcardLLMGenerator] Raw LLM response length: \(_fullResponse.count)")
            print("🔵 [FlashcardLLMGenerator] Raw LLM response (first 500 chars): \(String(_fullResponse.prefix(500)))")
            
            return _fullResponse
        }
        
        print("🔵 [FlashcardLLMGenerator] Starting JSON parsing...")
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
        MLX.GPU.set(cacheLimit: 100 * 1024 * 1024)  // 100MB for 7B model
        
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
    
    // simple method to release the model and free memory
    func unloadModel()
    {
        _loadState = .idle
    }
    
    private func parseFlashcardJSON(_ response: String) throws -> [(String, String)]
    {
        print("🟡 [parseFlashcardJSON] Input length: \(response.count)")
        
        var _cleaned = response.trimmingCharacters(in: .whitespacesAndNewlines)
        print("🟡 [parseFlashcardJSON] After trim length: \(_cleaned.count)")
        
        // try to extract json from markdown code blocks if present
        if _cleaned.contains("```")
        {
            print("🟡 [parseFlashcardJSON] Found markdown code blocks")
            if let _codeStart = _cleaned.range(of: "```json")
            {
                let _afterStart = String(_cleaned[_codeStart.upperBound...])
                if let _codeEnd = _afterStart.range(of: "```")
                {
                    _cleaned = String(_afterStart[..<_codeEnd.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                    print("🟡 [parseFlashcardJSON] Extracted from ```json block, length: \(_cleaned.count)")
                }
                else
                {
                    // no closing ```, just take everything after ```json
                    _cleaned = _afterStart.trimmingCharacters(in: .whitespacesAndNewlines)
                    print("🟡 [parseFlashcardJSON] No closing ``` found, using rest of content, length: \(_cleaned.count)")
                }
            }
            else if let _codeStart = _cleaned.range(of: "```")
            {
                let _afterStart = String(_cleaned[_codeStart.upperBound...])
                if let _codeEnd = _afterStart.range(of: "```")
                {
                    _cleaned = String(_afterStart[..<_codeEnd.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                    print("🟡 [parseFlashcardJSON] Extracted from ``` block, length: \(_cleaned.count)")
                }
                else
                {
                    // no closing ```, just take everything after ```
                    _cleaned = _afterStart.trimmingCharacters(in: .whitespacesAndNewlines)
                    print("🟡 [parseFlashcardJSON] No closing ``` found, using rest of content, length: \(_cleaned.count)")
                }
            }
        }
        
        // try to find json array boundaries
        guard let _jsonStart = _cleaned.range(of: "[") else
        {
            print("🔴 [parseFlashcardJSON] ERROR: No '[' found in response")
            print("🔴 [parseFlashcardJSON] First 200 chars: \(String(_cleaned.prefix(200)))")
            throw FlashcardGenerationError.invalidJSON
        }
        
        _cleaned = String(_cleaned[_jsonStart.lowerBound...])
        print("🟡 [parseFlashcardJSON] Found '[' at start, length: \(_cleaned.count)")
        
        // find the matching closing bracket by counting brackets and braces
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
            print("🟡 [parseFlashcardJSON] Found matching ']' by bracket counting, length: \(_cleaned.count)")
        }
        else if let _jsonEnd = _cleaned.range(of: "]", options: .backwards)
        {
            _cleaned = String(_cleaned[..<_jsonEnd.upperBound])
            print("🟡 [parseFlashcardJSON] Found ']' at end (fallback), length: \(_cleaned.count)")
        }
        else
        {
            print("🔴 [parseFlashcardJSON] ERROR: No matching ']' found in response")
            print("🔴 [parseFlashcardJSON] Bracket count: \(_bracketCount), Brace count: \(_braceCount)")
            print("🔴 [parseFlashcardJSON] Last 500 chars: \(String(_cleaned.suffix(500)))")
            throw FlashcardGenerationError.invalidJSON
        }
        
        print("🟡 [parseFlashcardJSON] Final cleaned string (first 300 chars): \(String(_cleaned.prefix(300)))")
        
        // fix malformed json where arrays are used instead of objects
        // convert ["term", "definition"] to {"term": "term", "definition": "definition"}
        let _arrayPattern = #"\["([^"]+)",\s*"([^"]+)"\]"#
        var _regex: NSRegularExpression? = nil
        do
        {
            _regex = try NSRegularExpression(pattern: _arrayPattern, options: [])
        }
        catch
        {
        }
        
        if let _regex = _regex
        {
            let _nsString = _cleaned as NSString
            let _range = NSRange(location: 0, length: _nsString.length)
            let _matches = _regex.matches(in: _cleaned, options: [], range: _range)
            
            if _matches.count > 0
            {
                var _fixedJson = _cleaned
                
                // replace from end to start to preserve indices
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
                
                print("🟡 [parseFlashcardJSON] Fixed \(_matches.count) array items to objects")
                _cleaned = _fixedJson
            }
        }
        
        guard let _data = _cleaned.data(using: .utf8) else
        {
            print("🔴 [parseFlashcardJSON] ERROR: Failed to convert to UTF-8 data")
            throw FlashcardGenerationError.invalidJSON
        }
        
        // try parsing json
        var _jsonArray: [Any]? = nil
        var _parseError: String? = nil
        
        do
        {
            let _parsed = try JSONSerialization.jsonObject(with: _data)
            
            if let _dictArray = _parsed as? [[String: Any]]
            {
                _jsonArray = _dictArray
                print("🟢 [parseFlashcardJSON] Successfully parsed JSON as array of dictionaries, found \(_dictArray.count) items")
            }
            else if let _array = _parsed as? [Any]
            {
                _jsonArray = _array
                print("🟡 [parseFlashcardJSON] JSON parsed as array but items may be mixed format, found \(_array.count) items")
            }
            else
            {
                print("🟡 [parseFlashcardJSON] JSON parsed but not an array")
            }
        }
        catch let _error as NSError
        {
            _parseError = _error.localizedDescription
            print("🟡 [parseFlashcardJSON] Initial parse failed: \(_error.localizedDescription)")
        }
        
        if _jsonArray == nil
        {
            // try to fix common json issues
            print("🟡 [parseFlashcardJSON] Attempting to fix JSON...")
            var _fixed = _cleaned
            
            // remove trailing commas before closing brackets
            _fixed = _fixed.replacingOccurrences(
                of: ",\\s*\\]",
                with: "]",
                options: .regularExpression
            )
            
            // remove trailing commas before closing braces
            _fixed = _fixed.replacingOccurrences(
                of: ",\\s*\\}",
                with: "}",
                options: .regularExpression
            )
            
            // fix missing closing quotes - most common case: "definition": "text} -> "definition": "text"}
            // this handles the case where the closing quote is missing before the closing brace
            _fixed = _fixed.replacingOccurrences(
                of: "\"definition\":\\s*\"([^\"]+?)\\}\\s*\\]",
                with: "\"definition\": \"$1\"}\\s*]",
                options: .regularExpression
            )
            
            // fix missing closing quote before closing brace in any string value
            // pattern: "key": "value} -> "key": "value"}
            _fixed = _fixed.replacingOccurrences(
                of: "\"([^\"]+)\":\\s*\"([^\"]+?)\\}\\s*\"",
                with: "\"$1\": \"$2\"}\\s*\"",
                options: .regularExpression
            )
            
            // fix missing closing quote at the very end before closing bracket
            // pattern: text}] -> text"}]
            _fixed = _fixed.replacingOccurrences(
                of: "([^\"\\]\\}\"])\\}\\s*\\]\\s*$",
                with: "$1\"}\\s*]",
                options: .regularExpression
            )
            
            // fix missing closing quote before closing brace when followed by bracket
            // pattern: "text}] -> "text"}]
            _fixed = _fixed.replacingOccurrences(
                of: "\"([^\"]+?)\\}\\s*\\]",
                with: "\"$1\"}\\s*]",
                options: .regularExpression
            )
            
            // fix missing closing quote in definition value at end of array
            // pattern: "definition": "text}] -> "definition": "text"}]
            // this is the specific case from the error - missing quote before }]
            _fixed = _fixed.replacingOccurrences(
                of: "\"definition\":\\s*\"([^\"]+?)\\}\\s*\\]\\s*$",
                with: "\"definition\": \"$1\"}\\s*]",
                options: .regularExpression
            )
            
            // fix missing closing quote before closing brace (more general)
            // pattern: "key": "value} -> "key": "value"}
            _fixed = _fixed.replacingOccurrences(
                of: "\"([^\"]+)\":\\s*\"([^\"]+?)\\}\\s*\"",
                with: "\"$1\": \"$2\"}\\s*\"",
                options: .regularExpression
            )
            
            // fix missing closing quote before closing bracket at end
            // pattern: "text}] -> "text"}]
            _fixed = _fixed.replacingOccurrences(
                of: "\"([^\"]+?)\\}\\s*\\]\\s*$",
                with: "\"$1\"}\\s*]",
                options: .regularExpression
            )
            
            print("🟡 [parseFlashcardJSON] Fixed string (first 300 chars): \(String(_fixed.prefix(300)))")
            
            if let _fixedData = _fixed.data(using: .utf8)
            {
                do
                {
                    let _parsed = try JSONSerialization.jsonObject(with: _fixedData)
                    
                    if let _dictArray = _parsed as? [[String: Any]]
                    {
                        _jsonArray = _dictArray
                        print("🟢 [parseFlashcardJSON] Successfully parsed fixed JSON as array of dictionaries, found \(_dictArray.count) items")
                    }
                    else if let _array = _parsed as? [Any]
                    {
                        _jsonArray = _array
                        print("🟡 [parseFlashcardJSON] Fixed JSON parsed as array but items may be mixed format, found \(_array.count) items")
                    }
                }
                catch let _error as NSError
                {
                    print("🔴 [parseFlashcardJSON] Fixed parse also failed: \(_error.localizedDescription)")
                    _parseError = _error.localizedDescription
                }
            }
        }
        
        guard let _jsonArray = _jsonArray else
        {
            print("🔴 [parseFlashcardJSON] ERROR: All parsing attempts failed")
            if let _error = _parseError
            {
                print("🔴 [parseFlashcardJSON] Last error: \(_error)")
            }
            print("🔴 [parseFlashcardJSON] Full cleaned response: \(_cleaned)")
            throw FlashcardGenerationError.invalidJSON
        }
        
        var _flashcards: [(String, String)] = []
        
        print("🟡 [parseFlashcardJSON] Processing \(_jsonArray.count) JSON items")
        
        for (_index, _item) in _jsonArray.enumerated()
        {
            var _term: String? = nil
            var _definition: String? = nil
            
            // try to get term and definition from object
            if let _dict = _item as? [String: Any],
               let _termStr = _dict["term"] as? String,
               let _defStr = _dict["definition"] as? String
            {
                _term = _termStr
                _definition = _defStr
            }
            // handle case where item is actually an array [term, definition]
            else if let _array = _item as? [Any],
                    _array.count >= 2
            {
                if let _termStr = _array[0] as? String,
                   let _defStr = _array[1] as? String
                {
                    print("🟡 [parseFlashcardJSON] Item \(_index) is array format, converting to object")
                    _term = _termStr
                    _definition = _defStr
                }
            }
            else
            {
                print("🟡 [parseFlashcardJSON] Item \(_index) missing term or definition, skipping. Item type: \(type(of: _item))")
                continue
            }
            
            guard let _finalTerm = _term,
                  let _finalDef = _definition else
            {
                continue
            }
            
            let _trimmedTerm = _finalTerm.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
            let _trimmedDef = _finalDef.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
            
            if !_trimmedTerm.isEmpty && !_trimmedDef.isEmpty
            {
                _flashcards.append((_trimmedTerm, _trimmedDef))
                print("🟢 [parseFlashcardJSON] Added flashcard \(_flashcards.count): '\(_trimmedTerm.prefix(30))...'")
            }
            else
            {
                print("🟡 [parseFlashcardJSON] Item \(_index) has empty term or definition after trimming")
            }
        }
        
        if _flashcards.isEmpty
        {
            print("🔴 [parseFlashcardJSON] ERROR: No valid flashcards extracted from JSON array")
            throw FlashcardGenerationError.noFlashcardsFound
        }
        
        print("🟢 [parseFlashcardJSON] Successfully extracted \(_flashcards.count) flashcards")
        return _flashcards
    }
}

enum FlashcardGenerationError: Error
{
    case emptyInput
    case invalidJSON
    case noFlashcardsFound
    
    var localizedDescription: String
    {
        switch self
        {
        case .emptyInput:
            return "Input notes are empty."
        case .invalidJSON:
            return "Failed to parse flashcard data. Please try again - the model response format may vary."
        case .noFlashcardsFound:
            return "No flashcards could be extracted from the notes."
        }
    }
}

