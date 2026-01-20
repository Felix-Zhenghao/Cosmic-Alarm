//
//  ArchiveView.swift
//  Cosmic Alarm
//

import SwiftUI

struct ArchiveView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @State private var selectedTab = 0
    @State private var entries: [CosmosEntry] = []
    @State private var favorites: Set<String> = []
    @State private var isLoading = false
    @State private var selectedEntry: CosmosEntry?

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Tab bar
                tabBar

                // Content
                if isLoading {
                    Spacer()
                    ProgressView()
                        .tint(CosmicTheme.Colors.accent)
                    Spacer()
                } else if filteredEntries.isEmpty {
                    emptyState
                } else {
                    entryList
                }
            }
            .background(CosmicTheme.Colors.background.ignoresSafeArea())
            .navigationTitle("Archive")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundColor(CosmicTheme.Colors.textSecondary)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            loadEntries()
        }
        .sheet(item: $selectedEntry) { entry in
            ArchiveDetailView(entry: entry, isFavorite: favorites.contains(entry.id ?? ""))
        }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            tabButton("All History", index: 0)
            tabButton("Favorites", index: 1)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }

    private func tabButton(_ title: String, index: Int) -> some View {
        Button {
            withAnimation {
                selectedTab = index
            }
        } label: {
            VStack(spacing: 8) {
                Text(title)
                    .font(CosmicTheme.Typography.bodyMedium())
                    .foregroundColor(selectedTab == index ? CosmicTheme.Colors.textPrimary : CosmicTheme.Colors.textSecondary)

                Rectangle()
                    .fill(selectedTab == index ? CosmicTheme.Colors.textPrimary : Color.clear)
                    .frame(height: 2)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var filteredEntries: [CosmosEntry] {
        if selectedTab == 1 {
            return entries.filter { favorites.contains($0.id ?? "") }
        }
        return entries
    }

    private var entryList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(filteredEntries) { entry in
                    ArchiveEntryRow(
                        entry: entry,
                        isFavorite: favorites.contains(entry.id ?? ""),
                        onFavoriteToggle: { toggleFavorite(entry) },
                        onTap: { selectedEntry = entry }
                    )

                    if entry.id != filteredEntries.last?.id {
                        Divider()
                            .background(CosmicTheme.Colors.cardBackgroundLight)
                            .padding(.leading, 90)
                    }
                }

                // End of history
                VStack(spacing: 8) {
                    Image(systemName: "infinity")
                        .font(.system(size: 24))
                        .foregroundColor(CosmicTheme.Colors.textMuted)

                    Text("END OF HISTORY")
                        .font(CosmicTheme.Typography.caption())
                        .foregroundColor(CosmicTheme.Colors.textMuted)
                        .tracking(2)
                }
                .padding(.vertical, 32)
            }
            .padding(.top, 8)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: selectedTab == 1 ? "star.slash" : "photo.stack")
                .font(.system(size: 48))
                .foregroundColor(CosmicTheme.Colors.textMuted)

            Text(selectedTab == 1 ? "No favorites yet" : "No cosmos entries yet")
                .font(CosmicTheme.Typography.body())
                .foregroundColor(CosmicTheme.Colors.textSecondary)

            if selectedTab == 0 {
                Text("Your partner will curate cosmos images for you")
                    .font(CosmicTheme.Typography.caption())
                    .foregroundColor(CosmicTheme.Colors.textMuted)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func loadEntries() {
        guard let userId = appState.currentUser?.id else { return }

        isLoading = true

        Task {
            do {
                // Get all coupling IDs where the user was ever a maintainer or user
                // This includes past partnerships, so no history entries are discarded
                let couplingIds = try await appState.firestoreService.getAllCouplingIds(userId: userId)

                entries = try await appState.firestoreService.getArchivedEntries(couplingIds: couplingIds)
                let favoriteIds = try await appState.firestoreService.getFavorites(userId: userId)
                favorites = Set(favoriteIds)
            } catch {
                print("Failed to load entries: \(error)")
            }
            isLoading = false
        }
    }

    private func toggleFavorite(_ entry: CosmosEntry) {
        guard let entryId = entry.id,
              let userId = appState.currentUser?.id else { return }

        Task {
            do {
                if favorites.contains(entryId) {
                    try await appState.firestoreService.removeFavorite(userId: userId, cosmosEntryId: entryId)
                    favorites.remove(entryId)
                } else {
                    try await appState.firestoreService.addFavorite(userId: userId, cosmosEntryId: entryId)
                    favorites.insert(entryId)
                }
            } catch {
                print("Failed to toggle favorite: \(error)")
            }
        }
    }
}

struct ArchiveEntryRow: View {
    let entry: CosmosEntry
    let isFavorite: Bool
    let onFavoriteToggle: () -> Void
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Thumbnail - use sparkles placeholder for missing cosmos images
                AsyncImageView(url: entry.effectiveImageUrl, placeholder: "sparkles")
                    .frame(width: 60, height: 60)
                    .background(
                        Circle()
                            .fill(CosmicTheme.Colors.cardBackground)
                    )
                    .clipShape(Circle())

                // Content
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(formatDate(entry.uploadedAt))
                            .font(CosmicTheme.Typography.bodyMedium())
                            .foregroundColor(CosmicTheme.Colors.textPrimary)

                        Spacer()

                        Text(formatTime(entry.uploadedAt))
                            .font(CosmicTheme.Typography.caption())
                            .foregroundColor(CosmicTheme.Colors.textMuted)
                    }

                    Text(entry.description)
                        .font(CosmicTheme.Typography.body(14))
                        .foregroundColor(CosmicTheme.Colors.textSecondary)
                        .lineLimit(1)
                }

                // Favorite button
                Button(action: onFavoriteToggle) {
                    Image(systemName: isFavorite ? "star.fill" : "star")
                        .font(.system(size: 20))
                        .foregroundColor(isFavorite ? CosmicTheme.Colors.starYellow : CosmicTheme.Colors.textMuted)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
    }

    private func formatDate(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "MMM d"
            return formatter.string(from: date)
        }
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter.string(from: date)
    }
}

struct ArchiveDetailView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    let entry: CosmosEntry
    let isFavorite: Bool

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    // Image
                    AsyncImageView(url: entry.effectiveImageUrl)
                        .frame(width: geometry.size.width, height: geometry.size.height * 0.55)
                        .clipped()

                    // Content
                    VStack(alignment: .leading, spacing: 16) {
                        // Date
                        Text(formatFullDate(entry.uploadedAt))
                            .font(CosmicTheme.Typography.caption())
                            .foregroundColor(CosmicTheme.Colors.textMuted)
                            .tracking(1)

                        // Description
                        Text(entry.description)
                            .font(CosmicTheme.Typography.body(18))
                            .foregroundColor(CosmicTheme.Colors.textPrimary)
                            .lineSpacing(6)

                        // Maintainer name
                        if let partner = appState.partner {
                            Text("- \(partner.displayName.uppercased())")
                                .font(CosmicTheme.Typography.label(12))
                                .foregroundColor(CosmicTheme.Colors.textSecondary)
                                .tracking(2)
                        }
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .background(CosmicTheme.Colors.background.ignoresSafeArea())
        .overlay(alignment: .topTrailing) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)
                    .background(Color.black.opacity(0.5))
                    .clipShape(Circle())
            }
            .padding(16)
        }
    }

    private func formatFullDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM d, yyyy • h:mm a"
        return formatter.string(from: date)
    }
}

#Preview {
    ArchiveView()
        .environmentObject(AppState())
}
