import Foundation

struct ImportCardsParser
{
    // parses this section
    static func parse(text: String, termSeparator: String, cardSeparator: String) -> [(String, String)] //OBJECTIVE FC-2.1, FC-2.2, FC-2.3, FC-2.4, FC-2.5, FC-2.6
    {
        // initialise array to hold pairs of terms and definitions
        var _pairs: [(String, String)] = []
        
        // replace any escaped newline characters in the card separator with actual newlines
        let _actualCardSeparator: String = cardSeparator.replacingOccurrences(of: "\\n", with: "\n")
        
        // split the input text into individual cards using the card separator
        let _cards: [String] = text.components(separatedBy: _actualCardSeparator)
        
        for _card in _cards
        {
            // split each card into parts using the term separator
            let _parts: [String] = _card.components(separatedBy: termSeparator)
            
            if _parts.count >= 2
            {
                // trim whitespace and newlines from the first part to get the term
                let _term: String = _parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
                
                // start building the definition by trimming the second part
                var _definition: String = _parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
                
                // append remaining parts to the definition separated by the term separator
                if _parts.count > 2
                {
                    for _i in 2..<_parts.count
                    {
                        _definition += termSeparator + _parts[_i]
                    }
                    
                    // trim whitespace and newlines from the complete definition
                    _definition = _definition.trimmingCharacters(in: .whitespacesAndNewlines)
                }
                
                // add the pair only if both term and definition are not empty
                if !_term.isEmpty && !_definition.isEmpty
                {
                    _pairs.append((_term, _definition))
                }
            }
        }
        
        return _pairs
    }
}
