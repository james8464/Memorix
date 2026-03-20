import Foundation
import MLX
import MLXLLM
import MLXLMCommon

// generates flashcards using ai model
@MainActor
class FlashcardLLMGenerator //OBJECTIVE FC-3.5
{
    private let modelConfiguration: ModelConfiguration = LLMRegistry.qwen2_5_7b
    private let generateParameters: GenerateParameters = GenerateParameters(maxTokens: 4000, temperature: 0.4)

    // tracks model loading state
    enum LoadState
    {
        case idle
        case loaded(ModelContainer)
    }

    private var loadState: LoadState = LoadState.idle
    private var isUnloading: Bool = false
    public var downloadProgress: Double = 0.0
    public var isDownloading: Bool = false
    public static let shared = FlashcardLLMGenerator()

    // constructor
    private init() {}

    // create flashcards from text input
    public func generateFlashcards(from notes: String) async throws -> [(String, String)] //OBJECTIVE FC-3.1, FC-3.5
    {
        let _cleanedNotes: String = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        // check for empty input

        let _systemPrompt: String = """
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
        4) You MUST return ONLY a valid, well-formed JSON array. The response must be parseable by standard JSON parsers.
           - Start with [ and end with ]
           - EVERY item MUST be an object with exactly two keys: "term" and "definition"
           - Format: [{"term": "...", "definition": "..."}, {"term": "...", "definition": "..."}, ...]
           - All strings MUST be properly quoted with double quotes
           - All commas MUST be present and correctly placed
           - NO trailing commas
           - NO markdown code blocks (no ```json or ```)
           - NO explanatory text before or after the JSON
           - Escape special characters in strings (quotes, backslashes, newlines)
           - NEVER use arrays like ["term", "definition"] - always use objects
           - The JSON must be valid and parseable without any modifications
        5) Generate as many flashcards as possible, using only the information given.
        """

        let _userPrompt: String = """
        Extract as many concise flashcards as you can from these notes below. The term side of the flashcard should be phrased as a question or statement, using varied question formats that best fit each concept. The definition side should be as concise as possible, not using full sentences. Generate as many flashcards from the information given as possible, covering every aspect of information mentioned, ensuring that each term has an associated definition.

        \(_cleanedNotes)

        CRITICAL JSON FORMAT REQUIREMENTS:
        - Return ONLY a valid JSON array, nothing else
        - Start with [ and end with ]
        - Every item MUST be an object: {"term": "...", "definition": "..."}
        - All strings must be properly quoted with double quotes
        - All commas must be present and correctly placed
        - NO trailing commas before ] or }
        - NO markdown code blocks (do not wrap in ```json or ```)
        - NO explanatory text, comments, or additional content
        - Escape special characters: use \\" for quotes inside strings, \\\\ for backslashes, \\n for newlines
        - The JSON must be valid and parseable by standard JSON parsers without any modifications

        CORRECT FORMAT example:
        [{"term": "What is transmission error?", "definition": "Electrical interference or power surges"}, {"term": "How do parity bits work?", "definition": "Error detection using odd/even bit counting"}, {"term": "What are the disadvantages of parity bits?", "definition": "Cannot detect even-numbered bit errors or correct errors"}]

        WRONG FORMATS (DO NOT USE):
        - [["What are parity bits?", "Error detection method"]] (array format)
        - ```json\n[...]\n``` (markdown code blocks)
        - Here are the flashcards: [...] (explanatory text)
        - [{"term": "...", "definition": "..."},] (trailing comma)
        - [{"term": "...", definition: "..."}] (unquoted key)

        Return ONLY the JSON array, nothing else.
        """

        let response: String = try await generateResponse(systemPrompt: _systemPrompt, userPrompt: _userPrompt)
        return try parseFlashcardJSON(response)
    }

    // generates raw structured text from custom prompts
    public func generateStructuredText(systemPrompt: String, userPrompt: String) async throws -> String
    {
        return try await generateResponse(systemPrompt: systemPrompt, userPrompt: userPrompt)
    }

    // runs one prompt against the loaded model
    private func generateResponse(systemPrompt: String, userPrompt: String) async throws -> String
    {
        let _modelContainer: ModelContainer = try await load()
        let _chat: [Chat.Message] = [.system(systemPrompt), .user(userPrompt)]
        let _userInput: UserInput = UserInput(chat: _chat)

        let _response: String = try await _modelContainer.perform
        {
            (context: ModelContext) -> String in
            try Task.checkCancellation()

            let _lmInput: LMInput = try await context.processor.prepare(input: _userInput)
            var _fullResponse: String = ""

            _ = try MLXLMCommon.generate(input: _lmInput, parameters: generateParameters, context: context)
            {
                _tokens in

                // decode the tokens into text
                let _text: String = context.tokenizer.decode(tokens: _tokens)
                _fullResponse = _text
                return .more
            }

            return _fullResponse
        }

        return _response
    }

    // get loaded model or load if needed
    private func load() async throws -> ModelContainer
    {
        switch loadState
        {
        case .loaded(let container):
            return container

        case .idle:
            let _container: ModelContainer = try await loadModel()
            loadState = .loaded(_container)
            return _container
        }
    }

    // download and load ai model
    private func loadModel() async throws -> ModelContainer
    {
        MLX.GPU.set(cacheLimit: 100 * 1024 * 1024)

        await MainActor.run
        {
            self.downloadProgress = 0.0
            self.isDownloading = true
        }


        let _container: ModelContainer = try await LLMModelFactory.shared.loadContainer(configuration: modelConfiguration)
        {
            (progress: Progress) in
            Task
            {
                @MainActor in
                self.downloadProgress = progress.fractionCompleted
            }
        }

        await MainActor.run
        {
            self.downloadProgress = 1.0
            self.isDownloading = false
        }

        return _container
    }

    // free model from memory
    func unloadModel()
    {

        isUnloading = true
        defer { isUnloading = false }

        switch loadState
        {
        case .idle:
            return

        case .loaded:
            loadState = .idle

            autoreleasepool
            {
            }
        }
    }

    // gets the folder used for the downloaded llm
    func downloadedModelFolderURL() -> URL
    {
        return modelConfiguration.modelDirectory(hub: defaultHubApi)
    }

    // deletes the downloaded llm files
    func deleteDownloadedModelFiles() throws
    {
        unloadModel()

        let _folderURL = downloadedModelFolderURL()
        if FileManager.default.fileExists(atPath: _folderURL.path)
        {
            try FileManager.default.removeItem(at: _folderURL)
        }
    }

    // extract flashcards from json response
    private func parseFlashcardJSON(_ response: String) throws -> [(String, String)]
    {
        var _cleaned: String = response.trimmingCharacters(in: .whitespacesAndNewlines)

        if _cleaned.contains("```")
        {
            if let _codeStart: Range<String.Index> = _cleaned.range(of: "```json")
            {
                let _afterStart: String = String(_cleaned[_codeStart.upperBound...])
                if let _codeEnd: Range<String.Index> = _afterStart.range(of: "```")
                {
                    _cleaned = String(_afterStart[..<(_codeEnd.lowerBound)]).trimmingCharacters(in: .whitespacesAndNewlines)
                }
                else
                {
                    _cleaned = _afterStart.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            else if let _codeStart: Range<String.Index> = _cleaned.range(of: "```")
            {
                let _afterStart: String = String(_cleaned[_codeStart.upperBound...])
                if let _codeEnd: Range<String.Index> = _afterStart.range(of: "```")
                {
                    _cleaned = String(_afterStart[..<(_codeEnd.lowerBound)]).trimmingCharacters(in: .whitespacesAndNewlines)
                }
                else
                {
                    _cleaned = _afterStart.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }

        guard let _jsonStart: Range<String.Index> = _cleaned.range(of: "[")
        else
        {
            throw FlashcardGenerationError.invalidJSON
        }

        _cleaned = String(_cleaned[_jsonStart.lowerBound...])

        var _bracketCount: Int = 0
        var _braceCount: Int = 0
        var _endIndex: String.Index? = nil
        var _inString: Bool = false
        var _escapeNext: Bool = false

        for index: String.Index in _cleaned.indices where _endIndex == nil
        {
            let _character: Character = _cleaned[index]

            if _escapeNext
            {
                _escapeNext = false
                continue
            }

            if _character == "\\"
            {
                _escapeNext = true
                continue
            }

            if _character == "\"" && !_escapeNext
            {
                _inString.toggle()
                continue
            }

            if _inString {continue}

            if _character == "["
            {
                _bracketCount += 1
            }
            else if _character == "]"
            {
                _bracketCount -= 1
                if _bracketCount == 0 && _braceCount == 0
                {
                    _endIndex = _cleaned.index(after: index)
                }
            }
            else if _character == "{"
            {
                _braceCount += 1
            }
            else if _character == "}"
            {
                _braceCount -= 1
            }
        }

        if let _end: String.Index = _endIndex
        {
            _cleaned = String(_cleaned[..<(_end)])
        }
        else if let _jsonEnd: Range<String.Index> = _cleaned.range(of: "]", options: .backwards)
        {
            _cleaned = String(_cleaned[..<(_jsonEnd.upperBound)])
        }
        else
        {
            throw FlashcardGenerationError.invalidJSON
        }


        guard let _data: Data = _cleaned.data(using: .utf8)
        else
        {
            throw FlashcardGenerationError.invalidJSON
        }

        let _parsed: Any
        do {
            _parsed = try JSONSerialization.jsonObject(with: _data)
        }
        catch {
            throw FlashcardGenerationError.invalidJSON
        }
        guard let _dictArray: [[String: Any]] = _parsed as? [[String: Any]]
        else
        {
            throw FlashcardGenerationError.invalidJSON
        }

        var _flashcards: [(String, String)] = []

        for item: [String: Any] in _dictArray
        {
            guard let _term: String = item["term"] as? String,
                  let _definition: String = item["definition"] as? String
            else
            {
                continue
            }

            let _trimmedTerm: String = _term.trimmingCharacters(in: .whitespacesAndNewlines)
            let _trimmedDef: String = _definition.trimmingCharacters(in: .whitespacesAndNewlines)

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
