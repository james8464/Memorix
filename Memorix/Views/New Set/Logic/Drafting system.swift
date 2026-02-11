import Foundation
import UniformTypeIdentifiers

extension NewSetViewModel
{
    // marks the set as changed
    func markDirty()
    {
        isSaved = false
    }

    // adds a draft during continuous entry
    func autoAddIfNeeded()
    {
        if shouldAutoAddCard()
        {
            lastAutoAddTime = Date()
            addDraft()
        }
    }

    // merges imported pairs into drafts
    func importPairs(_ pairs: [(String, String)])
    {
        var _pairIndex: Int = 0

        // fills empty slots first
        for _idx in drafts.indices
        {
            let _termBlank = String(drafts[_idx].term.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            let _defBlank = String(drafts[_idx].definition.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

            if _termBlank && _defBlank && _pairIndex < pairs.count
            {
                let _term = applyEditorDefaults(AttributedString(pairs[_pairIndex].0))
                let _definition = applyEditorDefaults(AttributedString(pairs[_pairIndex].1))
                drafts[_idx].term = _term
                drafts[_idx].definition = _definition
                _pairIndex += 1
            }
        }

        while _pairIndex < pairs.count
        {
            // appends any remaining pairs
            let _term = applyEditorDefaults(AttributedString(pairs[_pairIndex].0))
            let _definition = applyEditorDefaults(AttributedString(pairs[_pairIndex].1))
            drafts.append(CardDraft(term: _term, definition: _definition))
            _pairIndex += 1
        }

        isSaved = false
    }

    // adds a new draft
    func addDraft() //OBJECTIVE FC-1.1
    {
        // appends a blank draft
        drafts.append(.init(term: applyEditorDefaults(AttributedString("")), definition: applyEditorDefaults(AttributedString(""))))
        isSaved = false
    }

    // checks if the auto add rule should trigger
    private func shouldAutoAddCard() -> Bool
    {
        guard drafts.count >= 3 else
        {
            return false
        }

        let _now = Date()
        if _now.timeIntervalSince(lastAutoAddTime) < 1.0
        {
            return false
        }

        // checks that earlier cards are filled
        for _i in 0..<(drafts.count - 1)
        {
            let _draft = drafts[_i]
            if isBlank(_draft.term) && isBlank(_draft.definition)
            {
                return false
            }
        }

        return true
    }

    // removes a draft and any media
    func deleteDraft(at index: Int) //OBJECTIVE FC-1.4
    {
        guard drafts.indices.contains(index), drafts.count > 3 else
        {
            return
        }

        // captures media to clean up
        let _removed = drafts[index]

        if let _path = _removed.termMediaPath, MediaStore.isUnderAppMedia(_path)
        {
            MediaStore.deleteFileIfExists(atPath: _path)
        }

        if let _path = _removed.definitionMediaPath, MediaStore.isUnderAppMedia(_path)
        {
            MediaStore.deleteFileIfExists(atPath: _path)
        }

        drafts.remove(at: index)
        isSaved = false
    }

    // starts a fresh set
    func newSet()
    {
        // clears media owned by the drafts
        for _draft in drafts
        {
            if let _path = _draft.termMediaPath, MediaStore.isUnderAppMedia(_path)
            {
                MediaStore.deleteFileIfExists(atPath: _path)
            }
            if let _path = _draft.definitionMediaPath, MediaStore.isUnderAppMedia(_path)
            {
                MediaStore.deleteFileIfExists(atPath: _path)
            }
        }

        if let _url = draftFileURL
        {
            let _ = try? FileOperations.safeRemoveItem(at: _url)
        }

        // resets state for a new set
        query = ""
        setTitle = "Untitled Set"
        let _emptyTerm = applyEditorDefaults(AttributedString(""))
        let _emptyDefinition = applyEditorDefaults(AttributedString(""))
        let _emptyDraft = CardDraft(term: _emptyTerm, definition: _emptyDefinition)
        drafts = Array(repeating: _emptyDraft, count: 3)
        saveMessage = ""
        showSaveSuccess = false
        showSaveError = false
        savedFileURL = nil
        draftFileURL = nil
        initialiseDraftIfNeeded()
        isSaved = false
    }

    // handles drag and drop reorder
    func handleDrop(providers: [NSItemProvider], targetIndex: Int) -> Bool //OBJECTIVE FC-1.5
    {
        let _typeId = UTType.plainText.identifier

        // finds a supported provider
        guard let _provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(_typeId) }) else
        {
            return false
        }

        _provider.loadItem(forTypeIdentifier: _typeId, options: nil)
        { _item, _ in
            var _text: String? = nil

            // reads the dragged id
            if let _data = _item as? Data
            {
                _text = String(data: _data, encoding: .utf8)
            }
            else if let _str = _item as? String
            {
                _text = _str
            }
            else if let _ns = _item as? NSString
            {
                _text = _ns as String
            }

            guard let _text, let _uuid = UUID(uuidString: _text) else
            {
                return
            }

            DispatchQueue.main.async
            {
                self.moveDraft(withID: _uuid, to: targetIndex)
            }
        }

        return true
    }

    // moves a draft by id
    private func moveDraft(withID id: UUID, to targetIndex: Int)
    {
        // locates the draft to move
        guard let _fromIndex = drafts.firstIndex(where: { $0.id == id }) else
        {
            return
        }

        if _fromIndex == targetIndex
        {
            return
        }

        var _to = targetIndex
        let _item = drafts.remove(at: _fromIndex)

        // corrects the target index when moving down
        if _fromIndex < _to
        {
            _to -= 1
        }

        _to = max(0, min(drafts.count, _to))
        drafts.insert(_item, at: _to)
    }

    // checks if text is empty
    func isBlank(_ a: AttributedString) -> Bool
    {
        return String(a.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // merges generated flashcards
    func handleGeneratedFlashcards(_ flashcards: [(String, String)])
    {
        var _pairIndex: Int = 0

        // fills empty drafts first
        for _idx in drafts.indices
        {
            let _termBlank = String(drafts[_idx].term.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            let _defBlank = String(drafts[_idx].definition.characters).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

            if _termBlank && _defBlank && _pairIndex < flashcards.count
            {
                let _term = applyEditorDefaults(AttributedString(flashcards[_pairIndex].0))
                let _definition = applyEditorDefaults(AttributedString(flashcards[_pairIndex].1))
                drafts[_idx].term = _term
                drafts[_idx].definition = _definition
                _pairIndex += 1
            }
        }

        while _pairIndex < flashcards.count
        {
            // appends remaining cards
            let _term = applyEditorDefaults(AttributedString(flashcards[_pairIndex].0))
            let _definition = applyEditorDefaults(AttributedString(flashcards[_pairIndex].1))
            drafts.append(CardDraft(term: _term, definition: _definition))
            _pairIndex += 1
        }

        isSaved = false
    }

}
