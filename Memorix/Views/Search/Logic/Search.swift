import SwiftUI
import Foundation

final class Search: ObservableObject
{
    let username: String?

    @Published var query: String = ""
    @Published var isSearching: Bool = false
    @Published var errorMessage: String? = nil
    @Published var results: [SearchHit] = []

    private var indexBuilt: Bool = false
    private var debounceTimer: Timer? = nil

    // constructor
    init(username: String?)
    {
        self.username = username
    }

    // group results by their type
    var groupedResults: [String: [SearchHit]]
    {
        Dictionary(grouping: results) { $0.type }
    }

    // get all folder type results
    var folders: [SearchHit]
    {
        if let _folderResults = groupedResults["folder"]
        {
            return _folderResults
        }
        return []
    }

    // get all set type results
    var sets: [SearchHit]
    {
        if let _setResults = groupedResults["set"]
        {
            return _setResults
        }
        return []
    }

    // get all achievement type results
    var achievements: [SearchHit]
    {
        if let _achievementResults = groupedResults["achievement"]
        {
            return _achievementResults
        }
        return []
    }

    // check if there are any results
    var hasResults: Bool
    {
        !results.isEmpty
    }

    // check if the search query is not empty after trimming
    var hasQuery: Bool
    {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // clear the search state and unfocus the search field
    func clear(isFieldFocused: inout Bool)
    {
        query = ""
        errorMessage = nil
        isSearching = false
        results = []
        isFieldFocused = false
    }

    // debounce the search input to limit search frequency
    func debounceSearch(with raw: String) //OBJECTIVE SR-1.2
    {
        debounceTimer?.invalidate()

        // trim the input string
        let _trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        if _trimmed.isEmpty
        {
            errorMessage = nil
            isSearching = false
            results = []
            debounceTimer = nil
            return
        }

        isSearching = true
        errorMessage = nil

        debounceTimer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: false)
        { _ in
            self.performSearch(for: raw)
        }
    }

    // perform the actual search operation asynchronously
    func performSearch(for raw: String) //OBJECTIVE SR-1.1, SR-1.2
    {
        // trim the query string
        let _query = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        if _query.isEmpty
        {
            isSearching = false
            results = []
            errorMessage = nil
            return
        }

        guard let _username = username
        else
        {
            errorMessage = "You must be signed in to search"
            isSearching = false
            results = []
            return
        }

        isSearching = true
        errorMessage = nil
        results = []

        DispatchQueue.global(qos: .userInitiated).async
        {
            do
            {
                // create a search index for the given username
                let _index = try SearchIndex(username: _username)

                // build the index if it has not been built yet
                if !self.indexBuilt
                {
                    try _index.build()

                    DispatchQueue.main.async
                    {
                        self.indexBuilt = true
                    }
                }

                // perform the search query
                let _rawHits = try _index.search(query: _query)

                var _hits: [SearchHit] = []
                _hits.reserveCapacity(_rawHits.count)

                for (id, type, name, score) in _rawHits
                {
                    _hits.append(SearchHit(id: id, type: type, name: name, score: score))
                }

                DispatchQueue.main.async
                {
                    self.results = _hits
                    self.isSearching = false
                }
            }
            catch
            {
                DispatchQueue.main.async
                {
                    self.errorMessage = error.localizedDescription
                    self.results = []
                    self.isSearching = false
                }
            }
        }
    }

    // return an icon name string based on the type of search hit
    func iconForType(_ type: String) -> String
    {
        switch type
        {
            case "folder":
            return "folder.fill"

            case "set":
            return "rectangle.stack.fill"

            case "achievement":
            return "trophy.fill"

            default:
            return "doc.fill"
        }
    }

    // handle selection of a search hit and clear the search state
    func select(_ hit: SearchHit, onSelect: (SearchHit) -> Void, isFieldFocused: inout Bool)
    {
        SearchNavigationCoordinator.shared.handleSelected(hit)
        onSelect(hit)

        withAnimation(.easeInOut(duration: 0.2))
        {
            query = ""
            results = []
            errorMessage = nil
            isSearching = false
        }

        isFieldFocused = false
    }
}
