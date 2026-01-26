import SwiftUI
import Foundation

struct SearchView: SwiftUI.View
{
    let username: String?
    let onSelect: (SearchHit) -> Void

    @StateObject private var model: Search
    @FocusState private var fieldFocused: Bool

    init(username: String?, onSelect: @escaping (SearchHit) -> Void)
    {
        self.username = username
        self.onSelect = onSelect
        _model = StateObject(wrappedValue: Search(username: username))
    }

    var body: some SwiftUI.View
    {
        VStack(spacing: 0)
        {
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

                HStack(spacing: 12)
                {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(AppColors.textOpacity70)
                        .font(.system(size: 16, weight: .medium))

                    TextField("Search flashcards, notes, and study materials", text: $model.query)
                        .textFieldStyle(.plain)
                        .foregroundStyle(AppColors.primaryText)
                        .font(.body)
                        .submitLabel(.search)
                        .onSubmit
                        {
                            if let first = model.results.first
                            {
                                var focused = fieldFocused
                                model.select(first, onSelect: onSelect, isFieldFocused: &focused)
                                fieldFocused = focused
                            }
                        }
                        .onChange(of: model.query)
                        { _, newValue in
                            model.debounceSearch(with: newValue)
                        }
                        .focused($fieldFocused)

                    if !model.query.isEmpty
                    {
                        Button(action:
                        {
                            withAnimation(.easeInOut(duration: 0.2))
                            {
                                var focused = fieldFocused
                                model.clear(isFieldFocused: &focused)
                                fieldFocused = focused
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
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                        .stroke(AppColors.borderColor, lineWidth: 1)
                )
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 20)
            .background(AppColors.background)

            if model.isSearching
            {
                loadingView
            }
            else if let error = model.errorMessage, !error.isEmpty
            {
                errorView(message: error)
            }
            else if model.hasQuery && !model.hasResults
            {
                emptyResultsView
            }
            else if model.hasResults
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

    private var resultsView: some View
    {
        ScrollView
        {
            VStack(alignment: .leading, spacing: 32)
            {
                if !model.folders.isEmpty
                {
                    resultsSection(title: "Folders", icon: "folder.fill", items: model.folders)
                }

                if !model.sets.isEmpty
                {
                    resultsSection(title: "Sets", icon: "rectangle.stack.fill", items: model.sets)
                }

                if !model.achievements.isEmpty
                {
                    resultsSection(title: "Achievements", icon: "trophy.fill", items: model.achievements)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 24)
        }
        .scrollIndicators(.automatic)
    }

    @ViewBuilder
    private func resultsSection(title: String, icon: String, items: [SearchHit]) -> some View
    {
        VStack(alignment: .leading, spacing: 16)
        {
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

    @ViewBuilder
    private func searchResultCard(hit: SearchHit) -> some View
    {
        Button(action:
        {
            var focused = fieldFocused
            model.select(hit, onSelect: onSelect, isFieldFocused: &focused)
            fieldFocused = focused
        })
        {
            HStack(spacing: 16)
            {
                ZStack
                {
                    ConcentricRectangle(corners: .concentric(minimum: 14), isUniform: true)
                        .fill(AppColors.accentColor.opacity(0.15))
                        .frame(width: 48, height: 48)

                    Image(systemName: model.iconForType(hit.type))
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(AppColors.accentColor)
                }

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

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppColors.textOpacity60)
            }
            .padding(16)
            .background(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                ConcentricRectangle(corners: .concentric(minimum: 24), isUniform: true)
                    .stroke(AppColors.borderColor, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
