// humanised

import SwiftUI
import Foundation

struct Search: View
{
    let username: String?
    let onSelect: (SearchHit) -> Void
    
    @State private var query: String = ""
    @State private var isSearching: Bool = false
    @State private var errorMessage: String? = nil
    @State private var indexBuilt: Bool = false
    @State private var results: [SearchHit] = []
    @State private var debounceTimer: Timer? = nil
    @FocusState private var fieldFocused: Bool
    
    private var groupedResults: [String: [SearchHit]]
    {
        Dictionary(grouping: results) { $0.type }
    }
    
    private var folders: [SearchHit]
    {
        groupedResults["folder"] ?? []
    }
    
    private var sets: [SearchHit]
    {
        groupedResults["set"] ?? []
    }
    
    private var achievements: [SearchHit]
    {
        groupedResults["achievement"] ?? []
    }
    
    private var hasResults: Bool
    {
        !results.isEmpty
    }
    
    private var hasQuery: Bool
    {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var body: some View
    {
        VStack(spacing: 0)
        {
            // header with search bar
            VStack(alignment: .leading, spacing: 16)
            {
                VStack(alignment: .leading, spacing: 8)
                {
                    Text("Search")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .foregroundStyle(AppColors.primaryText)
                    
                    Text("Find flashcards, sets, achievements, and study materials")
                        .font(.subheadline)
                        .foregroundStyle(AppColors.textOpacity70)
                }
                
                // search bar
                HStack(spacing: 12)
                {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(AppColors.textOpacity70)
                        .font(.system(size: 16, weight: .medium))
                    
                    TextField("Search flashcards, notes, and study materials", text: $query)
                        .textFieldStyle(.plain)
                        .foregroundStyle(AppColors.primaryText)
                        .font(.body)
                        .submitLabel(.search)
                        .onSubmit
                        {
                            if let first = results.first
                            {
                                select(first)
                            }
                        }
                        .onChange(of: query)
                        {
                            _, newValue in
                            debounceSearch(with: newValue)
                        }
                        .focused($fieldFocused)
                    
                    if !query.isEmpty
                    {
                        Button(action:
                        {
                            withAnimation(.easeInOut(duration: 0.2))
                            {
                                clear()
                            }
                        })
                        {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(AppColors.textOpacity60)
                                .font(.system(size: 16))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 16)
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 20)
            .background(AppColors.background)
            
            // Results area - uses full remaining screen space
            if isSearching
            {
                loadingView
            }
            else if let error = errorMessage, !error.isEmpty
            {
                errorView(message: error)
            }
            else if hasQuery && !hasResults
            {
                emptyResultsView
            }
            else if hasResults
            {
                resultsView
            }
            else
            {
                emptyStateView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(AppColors.background)
        .ignoresSafeArea(.container, edges: .top)
    }
    
    // Loading state
    private var loadingView: some View
    {
        VStack(spacing: 16)
        {
            ProgressView()
                .controlSize(.large)
                .tint(AppColors.accentColor)
            
            Text("Searching…")
                .font(.body)
                .foregroundStyle(AppColors.textOpacity70)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // Error state
    private func errorView(message: String) -> some View
    {
        VStack(spacing: 16)
        {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(.orange)
            
            Text("Search Error")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundStyle(AppColors.primaryText)
            
            Text(message)
                .font(.body)
                .foregroundStyle(AppColors.textOpacity70)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // Empty results state
    private var emptyResultsView: some View
    {
        VStack(spacing: 16)
        {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(AppColors.textOpacity60)
            
            Text("No Results")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundStyle(AppColors.primaryText)
            
            Text("Try different search terms")
                .font(.body)
                .foregroundStyle(AppColors.textOpacity70)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // Initial empty state
    private var emptyStateView: some View
    {
        VStack(spacing: 16)
        {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(AppColors.textOpacity60)
            
            Text("Start Searching")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundStyle(AppColors.primaryText)
            
            Text("Enter a search term to find flashcards, sets, achievements, and study materials")
                .font(.body)
                .foregroundStyle(AppColors.textOpacity70)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .offset(y: -40)
    }
    
    // Results view - full screen scrollable layout
    private var resultsView: some View
    {
        ScrollView
        {
            VStack(alignment: .leading, spacing: 32)
            {
                // Folders section
                if !folders.isEmpty
                {
                    resultsSection(
                        title: "Folders",
                        icon: "folder.fill",
                        items: folders
                    )
                }
                
                // Sets section
                if !sets.isEmpty
                {
                    resultsSection(
                        title: "Sets",
                        icon: "rectangle.stack.fill",
                        items: sets
                    )
                }
                
                // Achievements section
                if !achievements.isEmpty
                {
                    resultsSection(
                        title: "Achievements",
                        icon: "trophy.fill",
                        items: achievements
                    )
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 24)
        }
        .scrollIndicators(.automatic)
    }
    
    // Results section with grouped items
    @ViewBuilder
    private func resultsSection(title: String, icon: String, items: [SearchHit]) -> some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
            // Section header
            HStack(spacing: 8)
            {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppColors.accentColor)
                
                Text(title)
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundStyle(AppColors.primaryText)
                
                Text("\(items.count)")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textOpacity70)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(AppColors.primaryText.opacity(0.2))
                    )
            }
            
            // Results grid - responsive layout
            LazyVGrid(
                columns: [
                    GridItem(.adaptive(minimum: 280, maximum: 400), spacing: 16)
                ],
                spacing: 16
            )
            {
                ForEach(items)
                { hit in
                    searchResultCard(hit: hit)
                }
            }
        }
    }
    
    // Individual search result card
    @ViewBuilder
    private func searchResultCard(hit: SearchHit) -> some View
    {
        Button(action:
        {
            select(hit)
        })
        {
            HStack(spacing: 16)
            {
                // Icon
                ZStack
                {
                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)                        .fill(AppColors.accentColor.opacity(0.15))
                        .frame(width: 48, height: 48)
                    
                    Image(systemName: iconForType(hit.type))
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(AppColors.accentColor)
                }
                
                // Content
                VStack(alignment: .leading, spacing: 6)
                {
                    Text(hit.name)
                        .font(.body)
                        .fontWeight(.semibold)
                        .foregroundStyle(AppColors.primaryText)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    
                    HStack(spacing: 8)
                    {
                        Text(hit.type.capitalized)
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundStyle(AppColors.textOpacity70)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(AppColors.primaryText.opacity(0.2))
                            )
                    }
                }
                
                Spacer()
                
                // Chevron
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppColors.textOpacity60)
            }
            .padding(16)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .fill(.ultraThinMaterial)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
    
    // Clear search
    private func clear()
    {
        query = ""
        errorMessage = nil
        isSearching = false
        results = []
        fieldFocused = false // Dismiss keyboard on macOS (HIG requirement)
    }
    
    // Debounce search input
    private func debounceSearch(with raw: String)
    {
        if let timer = debounceTimer
        {
            timer.invalidate()
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty
        {
            errorMessage = nil
            isSearching = false
            results = []
            debounceTimer = nil
            return
        }
        else
        {
            isSearching = true
            errorMessage = nil
        }
        debounceTimer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: false)
        { _ in
            self.performSearch(for: raw)
        }
    }
    
    // Perform search
    private func performSearch(for raw: String)
    {
        let q = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty
        {
            isSearching = false
            results = []
            errorMessage = nil
            return
        }
        guard let username = username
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
                let index = try SearchIndex(username: username)
                if !indexBuilt
                {
                    try index.build()
                    DispatchQueue.main.async
                    {
                        indexBuilt = true
                    }
                }
                let rawHits = try index.search(query: q)
                var hits: [SearchHit] = []
                for tuple in rawHits
                {
                    let hit = SearchHit(
                        id: tuple.0,
                        type: tuple.1,
                        name: tuple.2,
                        score: tuple.3
                    )
                    hits.append(hit)
                }
                DispatchQueue.main.async
                {
                    self.results = hits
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
    
    // Get icon for search hit type
    private func iconForType(_ type: String) -> String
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
    
    // Handle selection
    private func select(_ hit: SearchHit)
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
        fieldFocused = false
    }
}

