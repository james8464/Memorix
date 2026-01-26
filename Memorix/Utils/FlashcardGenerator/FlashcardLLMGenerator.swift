import Foundation
import MLX
import MLXLLM
import MLXLMCommon

// generates flashcards using ai model
@MainActor
class FlashcardLLMGenerator
{
    private let modelConfiguration: ModelConfiguration = LLMRegistry.qwen2_5_7b
    private let generateParameters: GenerateParameters = GenerateParameters(
        maxTokens: 4000,
        temperature: 0.4
    )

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
    
    private init() {}

    // create flashcards from text input
    public func generateFlashcards(from notes: String) async throws -> [(String, String)]
    {
        let _cleanedNotes: String = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        // check for empty input
        guard !_cleanedNotes.isEmpty else
        {
            throw FlashcardGenerationError.emptyInput
        }

        let modelContainer: ModelContainer = try await load()

        let systemPrompt: String = """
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

        let userPrompt: String = """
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

        let chat: [Chat.Message] =
        [
            .system(systemPrompt),
            .user(userPrompt)
        ]

        let userInput: UserInput = UserInput(chat: chat)

        let response: String = try await modelContainer.perform
        {
            (context: ModelContext) -> String in
            try Task.checkCancellation()

            let lmInput: LMInput = try await context.processor.prepare(input: userInput)

            var fullResponse: String = ""

            _ = try MLXLMCommon.generate(
                input: lmInput,
                parameters: generateParameters,
                context: context
            )
            {
                tokens in

                // decode the tokens into text
                let _text: String = context.tokenizer.decode(tokens: tokens)
                fullResponse = _text

                return .more
            }

            return fullResponse
        }

        return try parseFlashcardJSON(response)
    }

    // get loaded model or load if needed
    private func load() async throws -> ModelContainer
    {
        switch loadState
        {
        case .loaded(let container):
            return container

        case .idle:
            let container: ModelContainer = try await loadModel()
            loadState = .loaded(container)
            return container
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

        let container: ModelContainer = try await LLMModelFactory.shared.loadContainer(
            configuration: modelConfiguration
        )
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
        
        return container
    }

    // free model from memory
    func unloadModel()
    {
        guard !isUnloading else { return }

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

    // extract flashcards from json response
    private func parseFlashcardJSON(_ response: String) throws -> [(String, String)]
    {
        var cleaned: String = response.trimmingCharacters(in: .whitespacesAndNewlines)

        if cleaned.contains("```")
        {
            if let codeStart: Range<String.Index> = cleaned.range(of: "```json")
            {
                let afterStart: String = String(cleaned[codeStart.upperBound...])
                if let codeEnd: Range<String.Index> = afterStart.range(of: "```")
                {
                    cleaned = String(afterStart[..<(codeEnd.lowerBound)]).trimmingCharacters(in: .whitespacesAndNewlines)
                }
                else
                {
                    cleaned = afterStart.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            else if let codeStart: Range<String.Index> = cleaned.range(of: "```")
            {
                let afterStart: String = String(cleaned[codeStart.upperBound...])
                if let codeEnd: Range<String.Index> = afterStart.range(of: "```")
                {
                    cleaned = String(afterStart[..<(codeEnd.lowerBound)]).trimmingCharacters(in: .whitespacesAndNewlines)
                }
                else
                {
                    cleaned = afterStart.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }

        guard let jsonStart: Range<String.Index> = cleaned.range(of: "[") else
        {
            throw FlashcardGenerationError.invalidJSON
        }

        cleaned = String(cleaned[jsonStart.lowerBound...])

        var bracketCount: Int = 0
        var braceCount: Int = 0
        var endIndex: String.Index? = nil
        var inString: Bool = false
        var escapeNext: Bool = false

        for index: String.Index in cleaned.indices
        {
            let character: Character = cleaned[index]

            if escapeNext
            {
                escapeNext = false
                continue
            }

            if character == "\\"
            {
                escapeNext = true
                continue
            }

            if character == "\"" && !escapeNext
            {
                inString.toggle()
                continue
            }

            if inString
            {
                continue
            }

            if character == "["
            {
                bracketCount += 1
            }
            else if character == "]"
            {
                bracketCount -= 1
                if bracketCount == 0 && braceCount == 0
                {
                    endIndex = cleaned.index(after: index)
                    break
                }
            }
            else if character == "{"
            {
                braceCount += 1
            }
            else if character == "}"
            {
                braceCount -= 1
            }
        }

        if let end: String.Index = endIndex
        {
            cleaned = String(cleaned[..<(end)])
        }
        else if let jsonEnd: Range<String.Index> = cleaned.range(of: "]", options: .backwards)
        {
            cleaned = String(cleaned[..<(jsonEnd.upperBound)])
        }
        else
        {
            throw FlashcardGenerationError.invalidJSON
        }

        guard let data: Data = cleaned.data(using: .utf8) else
        {
            throw FlashcardGenerationError.invalidJSON
        }

        let parsed: Any
        do
        {
            parsed = try JSONSerialization.jsonObject(with: data)
        }
        catch
        {
            throw FlashcardGenerationError.invalidJSON
        }

        guard let dictArray: [[String: Any]] = parsed as? [[String: Any]] else
        {
            throw FlashcardGenerationError.invalidJSON
        }

        var flashcards: [(String, String)] = []

        for item: [String: Any] in dictArray
        {
            guard let term: String = item["term"] as? String,
                  let definition: String = item["definition"] as? String
            else
            {
                continue
            }

            let trimmedTerm: String = term.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedDef: String = definition.trimmingCharacters(in: .whitespacesAndNewlines)

            if !trimmedTerm.isEmpty && !trimmedDef.isEmpty
            {
                flashcards.append((trimmedTerm, trimmedDef))
            }
        }

        if flashcards.isEmpty
        {
            throw FlashcardGenerationError.noFlashcardsFound
        }

        return flashcards
    }
}
