
## Prompt 1: Tabular Classification Model (Structural Issues)



**PROMPT FOR CHATGPT:**

I need you to generate a comprehensive training dataset in CSV format for training a tabular classification machine learning model. This model will assess whether flashcard definitions are appropriately brief (as required) or too long/verbose.

**Dataset Requirements:**
- Generate approximately 5000 rows of training data
- **CRITICAL:** Every single row must be unique - no duplicates whatsoever
- Include diverse examples across both categories
- Ensure balanced distribution (approximately 50% "Good", 50% "TooLong")
- Include realistic flashcard examples from a WIDE variety of educational topics:
  - Science: biology, chemistry, physics, astronomy, geology, ecology, anatomy, physiology
  - Mathematics: algebra, geometry, calculus, statistics, trigonometry
  - History: world history, ancient history, modern history, political history, cultural history
  - Language: vocabulary, grammar, literature, linguistics, etymology
  - Geography: countries, capitals, physical geography, human geography, climate
  - Technology: computer science, programming, networking, hardware, software
  - Medicine: anatomy, diseases, treatments, medical procedures, pharmacology
  - Arts: music theory, art history, literature, theater, film
  - Social Sciences: psychology, sociology, economics, political science, anthropology
  - And many more diverse topics
- Vary the complexity, length, and style of both terms and definitions
- Include edge cases and borderline examples

**CSV Format:**
The CSV must have the following columns in this exact order:

1. `term_length` - Integer: Character count of the term/question (including spaces and punctuation)
2. `term_word_count` - Integer: Number of words in the term (split by whitespace, filter out empty strings)
3. `definition_length` - Integer: Character count of the definition/answer (including spaces and punctuation)
4. `definition_word_count` - Integer: Number of words in the definition (split by whitespace, filter out empty strings)
5. `term_definition_ratio` - Double: Ratio of term_length to definition_length (term_length / definition_length). If definition_length is 0, use 999.0
6. `has_question_mark` - Integer (0 or 1): 1 if term contains "?", 0 otherwise
7. `has_vague_words` - Integer (0 or 1): 1 if definition contains vague words like "thing", "stuff", "something", "various", "many", "some", 0 otherwise
8. `avg_word_length_term` - Double: Average character length of words in term. Calculate as: (total characters in all words) / (word count). If word count is 0, use 0.0
9. `avg_word_length_definition` - Double: Average character length of words in definition. Calculate as: (total characters in all words) / (word count). If word count is 0, use 0.0
10. `has_special_chars` - Integer (0 or 1): 1 if term or definition contains special characters (!@#$%^&*()[]{}|;:'",.<>?/~`), 0 otherwise. Note: Question marks and periods are common and acceptable, so only flag if there are unusual special characters
11. `definition_sentence_count` - Integer: Number of sentences in definition. Count periods, exclamation marks, and question marks. If definition has no sentence endings but has content, count as 1 sentence
12. `term_capitalization_ratio` - Double: Ratio of uppercase letters to total letters in term (uppercase_count / total_letter_count). If there are no letters, use 0.0
13. `quality_issue` - String: The target label with one of these values:
    - "Good" - Definition is appropriately brief (1 sentence or fragments, concise)
    - "TooLong" - Definition is too verbose (multiple sentences, paragraphs, violates brief requirement)

**Category Guidelines:**

**"Good" Examples:**
- Definitions that are 1 sentence or less
- Concise phrases, fragments, or keywords
- Brief explanations that get to the point
- Examples:
  - "Process by which plants convert sunlight into energy"
  - "Force that attracts objects with mass"
  - "Error detection using odd/even bit counting"
  - "Sum of all bytes calculated and sent with data"
- Word count: Typically 5-20 words
- Sentence count: 1 sentence
- Definition length: Typically 20-150 characters

**"TooLong" Examples:**
- Definitions with 2 or more sentences
- Paragraph-length definitions
- Overly verbose explanations
- Multiple concepts combined
- Examples:
  - "The process by which plants convert sunlight into energy. This occurs in chloroplasts and involves multiple steps including light-dependent and light-independent reactions. The process is essential for plant growth and produces oxygen as a byproduct."
  - "A force that attracts objects with mass toward each other. This was first described by Isaac Newton in his law of universal gravitation. The strength of the force depends on the mass of the objects and the distance between them."
  - "Error detection methods include parity bits, majority voting, checksums, and check digits. Each method has advantages and disadvantages. Parity bits are simple but cannot correct errors."
- Word count: Typically 30+ words
- Sentence count: 2 or more sentences
- Definition length: Typically 200+ characters

**Important Calculation Notes:**
- For `avg_word_length_term` and `avg_word_length_definition`: Join all words together and count total characters, then divide by word count. Do NOT count spaces between words.
- For `term_definition_ratio`: If definition_length is 0, use 999.0 to indicate invalid ratio
- For `term_capitalization_ratio`: Only count letters (a-z, A-Z), ignore numbers, spaces, punctuation
- For `definition_sentence_count`: Count sentence-ending punctuation (. ! ?). If definition has no sentence endings but contains text, assume 1 sentence
- For `has_special_chars`: Focus on unusual special characters. Question marks in terms and periods in definitions are normal and should not trigger this flag unless there are other unusual characters

**Output Format:**
Provide the complete CSV file with header row and all data rows. Start with the header, then provide all data rows. Make sure the CSV is properly formatted with commas as delimiters.

**Example of what I need:**
```csv
term_length,term_word_count,definition_length,definition_word_count,term_definition_ratio,has_question_mark,has_vague_words,avg_word_length_term,avg_word_length_definition,has_special_chars,definition_sentence_count,term_capitalization_ratio,quality_issue
31,5,67,12,0.46,1,0,6.2,5.58,0,1,0.16,Good
25,4,245,38,0.10,1,0,6.25,6.45,0,3,0.12,TooLong
18,3,45,8,0.40,1,0,6.0,5.63,0,1,0.17,Good
...
```

Generate the complete dataset now with approximately 5000 unique rows covering both categories with realistic educational flashcard examples. Ensure every row is completely unique and covers diverse topics. Give it to me in the form of a CSV downloadable file.

---

## Prompt 2: Text Classification Model (Pattern-Based Issues)



**PROMPT FOR CHATGPT:**

I need you to generate a comprehensive training dataset in JSON format for training a text classification machine learning model in CreateML. This model will detect pattern-based quality issues in flashcards that can be identified through text patterns (not requiring deep semantic understanding).

**Dataset Requirements:**
- Generate approximately 5000 entries of training data
- **CRITICAL:** Every single entry must be unique - no duplicates whatsoever
- Include diverse examples across all categories
- Ensure balanced distribution across categories (approximately equal numbers for each: ~2500 "Good", ~2500 "TermRepetition")
- Include realistic flashcard examples from a WIDE variety of educational topics:
  - Science: biology, chemistry, physics, astronomy, geology, ecology, anatomy, physiology, microbiology, genetics
  - Mathematics: algebra, geometry, calculus, statistics, trigonometry, number theory, discrete math
  - History: world history, ancient history, medieval history, modern history, political history, cultural history, military history
  - Language: vocabulary, grammar, literature, linguistics, etymology, foreign languages, writing
  - Geography: countries, capitals, physical geography, human geography, climate, cartography
  - Technology: computer science, programming, networking, hardware, software, cybersecurity, AI/ML
  - Medicine: anatomy, diseases, treatments, medical procedures, pharmacology, pathology
  - Arts: music theory, art history, literature, theater, film, design
  - Social Sciences: psychology, sociology, economics, political science, anthropology, philosophy
  - Business: finance, marketing, management, entrepreneurship, accounting
  - Law: legal terms, court procedures, constitutional law, criminal law
  - And many more diverse topics
- Vary the complexity, length, and style of both terms and definitions
- Include edge cases and borderline examples that are challenging to classify
- For "Good" examples, include many where definitions share words with terms but are still informative

**JSON Format:**
CreateML requires a JSON array where each entry is an object with exactly two keys:

1. `text` - String: Combined text of term and definition, separated by " | " (space, pipe, space)
   - Format: "{term} | {definition}"
   - Example: "What is photosynthesis? | Process by which plants convert sunlight into energy"
   - Include all punctuation, capitalization, etc. from both term and definition

2. `label` - String: The target category with one of these values:
   - "Good" - High quality flashcard with no pattern-based issues
   - "TermRepetition" - Definition repeats the term with minimal variation, providing no new information

**Important:** The `text` field must combine both term and definition with " | " as the separator. This allows the model to see both pieces of information together.

**Category Guidelines with Examples:**

**"Good" Examples:**
- Definitions that provide meaningful information
- Clear, concise explanations
- No circular references or mere repetition
- **IMPORTANT:** Definitions CAN share words with the term as long as they provide NEW information
- Examples:
  - Term: "What is photosynthesis?" Definition: "Process by which plants convert sunlight into energy using chlorophyll"
  - Term: "How do parity bits work?" Definition: "Error detection using odd/even bit counting" (shares "bit" but provides new info)
  - Term: "What is gravity?" Definition: "Force that attracts objects with mass toward each other"
  - Term: "Define DNA" Definition: "Molecule that carries genetic instructions in living organisms"
  - Term: "What is a cell?" Definition: "Basic structural and functional unit of all living organisms"
  - Term: "How does the heart pump blood?" Definition: "Contracts to push blood through arteries and veins" (shares "blood" but explains HOW)
  - Term: "What is the nucleus?" Definition: "Control center of the cell containing DNA" (shares "cell" but explains function)
  - Term: "What is DNA replication?" Definition: "Process of copying DNA before cell division" (shares "DNA" but explains the process)
  - Term: "How does the nervous system work?" Definition: "Network of neurons that transmit signals throughout the body" (shares "nervous" concept but explains mechanism)
  - Term: "What is a protein?" Definition: "Large molecule made of amino acids that performs various functions" (clear and informative)
  - Term: "What is a molecule?" Definition: "Group of atoms bonded together" (shares concept but explains structure)
  - Term: "What is an ecosystem?" Definition: "Community of living organisms and their environment" (shares concept but explains composition)
  - Term: "Define homeostasis" Definition: "Maintenance of stable internal conditions" (shares concept but explains function)

**"TermRepetition" Examples:**
- Definition repeats the term with minimal variation
- **CRITICAL:** Provides NO new information beyond restating the term
- The definition must be essentially circular or redundant, not just sharing words
- Examples:
  - Term: "What is photosynthesis?" Definition: "Photosynthesis is the process of photosynthesis" (no new info)
  - Term: "How does DNA work?" Definition: "DNA works by using DNA" (no explanation)
  - Term: "What is gravity?" Definition: "Gravity is when gravity happens" (no explanation)
  - Term: "Define mitosis" Definition: "Mitosis is the process of mitosis" (redundant)
  - Term: "What is a cell?" Definition: "A cell is a type of cell" (no information added)
  - Term: "How does respiration work?" Definition: "Respiration works through the process of respiration" (no explanation)
  - Term: "What is evolution?" Definition: "Evolution is the process of evolution" (redundant)
  - Term: "What is DNA?" Definition: "DNA is DNA" (no new info)
  - Term: "What is photosynthesis?" Definition: "Photosynthesis is photosynthesis" (no new info)
- Key pattern: Term appears multiple times in definition, definition adds NO meaningful information
- **DO NOT flag as TermRepetition if:**
  - The definition explains HOW something works (e.g., "How does X work?" | "X works by doing Y" where Y is informative)
  - The definition provides context or mechanism (e.g., "What is X?" | "X is Y that does Z" where Y and Z are informative)
  - Words overlap but the definition adds meaningful information
  - The definition explains structure, composition, or function (e.g., "What is a molecule?" | "Group of atoms bonded together")

**Important Notes:**
- Include actual text examples, not just statistics
- Focus on pattern-based detection (things that can be identified by looking at the text structure)
- Examples should demonstrate clear differences between categories
- Include diverse educational topics
- Balance categories appropriately (aim for roughly equal distribution)
- For "Good" examples, ensure definitions are brief and concise (as per flashcard requirements)
- For issue categories, make sure the pattern is clear and detectable
- **CRITICAL:** Include many "Good" examples where the definition shares words with the term but still provides meaningful information (this will help reduce false positives)
- **CRITICAL:** Only flag TermRepetition when the definition truly adds NO information, not just when words overlap

**Output Format:**
Provide a valid JSON array where each entry is an object with `text` and `label` keys. The JSON should be properly formatted and valid.

**Example of what I need:**
```json
[
  { "text": "What is photosynthesis? | Process by which plants convert sunlight into energy using chlorophyll", "label": "Good" },
  { "text": "What is DNA? | DNA is DNA", "label": "TermRepetition" },
  { "text": "What is photosynthesis? | Photosynthesis is the process of photosynthesis", "label": "TermRepetition" },
  { "text": "How do parity bits work? | Error detection using odd/even bit counting", "label": "Good" },
  { "text": "What is gravity? | Gravity is gravity", "label": "TermRepetition" },
  { "text": "How does DNA work? | DNA works by using DNA", "label": "TermRepetition" }
]
```

**Critical Requirements:**
- Each object must have exactly two keys: `text` and `label`
- The `text` field must combine term and definition with " | " separator (space, pipe character, space)
- The `label` field must be one of: "Good" or "TermRepetition"
- JSON must be valid and properly formatted
- Use double quotes for all strings
- No trailing commas

Generate the complete JSON array now with approximately 5000 unique entries covering both categories (Good, TermRepetition) with realistic educational flashcard examples from diverse topics. Ensure every entry is completely unique and covers a wide variety of subjects. Make sure to include many "Good" examples where definitions share words with terms but are still informative (to help the model distinguish between true repetition and informative overlap). Give it to me in the form of a downloadable file.

---

## Model Names and CreateML Settings

### Model 1: Tabular Classification (Structural Issues)

**Model Name:** `FlashcardStructuralModel`

**CreateML Settings:**

**Settings Tab:**
- **Training Data**: Select your CSV file with all 13 feature columns
- **Validation Data**: Choose "Automatically split from training data" (recommended 80/20 split)
- **Testing Data**: Select "None" (or use a separate test set if available)
- **Target**: Select `quality_issue` column (this is your output/label column)
- **Features**: Select all 12 feature columns (everything except `quality_issue`):
  - `term_length`
  - `term_word_count`
  - `definition_length`
  - `definition_word_count`
  - `term_definition_ratio`
  - `has_question_mark`
  - `has_vague_words`
  - `avg_word_length_term`
  - `avg_word_length_definition`
  - `has_special_chars`
  - `definition_sentence_count`
  - `term_capitalization_ratio`
- **Algorithm**: Start with "Automatic" (CreateML will choose best algorithm, usually Random Forest)

**Training Tab:**
- Monitor training progress
- Review accuracy metrics
- Should achieve high accuracy (>90%) since this is a binary classification task

**Evaluation Tab:**
- Check confusion matrix
- Review precision/recall for "Good" vs "TooLong"
- Ensure balanced performance

**Output Tab:**
- Export the trained `.mlmodel` file
- Save as `FlashcardStructuralModel.mlmodel`
- Add to Xcode project in `Memorix/Utils/FlashcardGenerator/` folder

---

### Model 2: Text Classification (Pattern-Based Issues)

**Model Name:** `FlashcardContentModel`

**CreateML Settings:**

**Settings Tab:**
- **Training Data**: Select your JSON file with the array of objects containing `text` and `label` keys
- **Validation Data**: Choose "Automatically split from training data" (recommended 80/20 split)
- **Testing Data**: Select "None" (or use a separate test set if available)
- **Target**: Select `label` column (this is your output/category column)
- **Features**: Select `text` column (this is your input text feature - it contains the combined term and definition)
- **Algorithm**: Choose one of the following:
  - **Recommended: "Maximum Entropy"** - Good for pattern-based detection, faster training, works well for detecting circular definitions, acronym-only, and term repetition patterns
  - **Alternative: "Transfer Learning: BERT Embedding"** - Better accuracy and semantic understanding, may reduce false positives, but slower to train
    - **Iterations**: For 500-800 training examples, use **3-5 iterations** (epochs). Start with 3 iterations and increase to 5 if accuracy is still improving. More than 5 iterations may cause overfitting with this dataset size.
  - **Alternative: "Conditional Random Field"** - Good for sequential patterns, can be useful if you want to consider word order more carefully

**Important Notes:**
- CreateML text classification requires JSON format, not CSV
- The `text` field should contain the combined term and definition separated by " | "
- The `label` field contains the category (Good, TermRepetition)
- CreateML will automatically handle text preprocessing and tokenization

**Training Tab:**
- Monitor training progress
- Text classification may take longer than tabular
- Review accuracy metrics
- Target accuracy: >85% (multi-class classification is more challenging)

**Evaluation Tab:**
- Check confusion matrix
- Review precision/recall for each class:
  - "Good"
  - "TermRepetition"
- Ensure no class is consistently misclassified

**Output Tab:**
- Export the trained `.mlmodel` file
- Save as `FlashcardContentModel.mlmodel`
- Add to Xcode project in `Memorix/Utils/FlashcardGenerator/` folder

---

## Notes for Using These Prompts

1. **Tabular Model Prompt**: Focuses on statistical/structural features. The model will learn patterns in word counts, sentence counts, and ratios to detect overly long definitions.

2. **Text Classification Model Prompt**: Focuses on actual text content. The model will learn to detect patterns like circular definitions, acronym-only expansions, and term repetition by reading the actual text.

3. **After Generation**: 
   - Review the datasets to ensure they match the requirements
   - Check that categories are balanced
   - Verify feature calculations are correct (for tabular model)
   - Import into CreateML and train the models using the settings above

4. **Model Integration**:
   - Both models will be loaded in `FlashcardQualityAssessor`
   - Tabular model runs first (structural issues)
   - Text classification model runs second (pattern-based issues)
   - Results are combined with structural issues taking priority

