import Foundation

extension NewSetViewModel
{
    // loads a set from the user folder
    func loadFromExistingSet(_ set: FlashcardSet)
    {
        // resolves the file url
        guard let _setURL = UserSession.getSetURL(for: set.name) else
        {
            return
        }

        // delegates to the url loader
        loadFromSetURL(_setURL, fallbackName: set.name)
    }

    // loads a set from url
    func loadFromSetURL(_ setURL: URL, fallbackName: String) //OBJECTIVE FC-1.7
    {
        // reads the file data
        guard let _data = try? Data(contentsOf: setURL) else
        {
            initialiseDraftIfNeeded()
            return
        }
        // parses the json payload
        guard let _json = try? JSONSerialization.jsonObject(with: _data) as? [String: Any] else
        {
            initialiseDraftIfNeeded()
            return
        }

        // reads the title value
        let _name = (_json["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let _name, !_name.isEmpty
        {
            setTitle = _name
        }
        else
        {
            setTitle = fallbackName
        }

        // loads card drafts
        let _loaded = MarkupParser.loadCardDraftsFromJSON(fileURL: setURL)
        var _finalLoaded = _loaded
        if _loaded.count < 3
        {
            // pads the list to three cards
            let _padding = Array(repeating: CardDraft(term: AttributedString(""), definition: AttributedString("")), count: 3 - _loaded.count)
            _finalLoaded.append(contentsOf: _padding)
        }

        // updates the in-memory drafts
        drafts = _finalLoaded
        savedFileURL = setURL
        isSaved = true

        DispatchQueue.main.async
        {
            // refreshes difficulty info
            self.loadDifficultyLevel()
        }
    }
}
