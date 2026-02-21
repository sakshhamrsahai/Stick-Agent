import SwiftUI

struct MemoriesView: View {
    @Bindable var manager: ConversationManager
    @State private var isLoading = false

    private var grouped: [(category: String, items: [[String: Any]])] {
        let categories = Dictionary(grouping: manager.memories) {
            $0["category"] as? String ?? "general"
        }
        return categories
            .sorted { $0.key < $1.key }
            .map { (category: $0.key, items: $0.value) }
    }

    var body: some View {
        Group {
            if isLoading {
                ProgressView("Loading memories...")
            } else if manager.memories.isEmpty {
                ContentUnavailableView(
                    "No Memories",
                    systemImage: "brain",
                    description: Text("Stick will save things you ask it to remember.")
                )
            } else {
                List {
                    ForEach(grouped, id: \.category) { group in
                        Section(group.category.capitalized) {
                            ForEach(group.items.indices, id: \.self) { index in
                                let memory = group.items[index]
                                Text(memory["content"] as? String ?? "")
                            }
                            .onDelete { offsets in
                                deleteMemories(from: group.category, at: offsets)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Memories")
        .task {
            isLoading = true
            await manager.refreshMemories()
            isLoading = false
        }
        .refreshable {
            await manager.refreshMemories()
        }
    }

    private func deleteMemories(from category: String, at offsets: IndexSet) {
        let items = grouped.first { $0.category == category }?.items ?? []
        for index in offsets {
            guard let id = items[index]["id"] as? String else { continue }
            Task {
                try? await SupabaseService.shared.delete(from: "memories", column: "id", value: id)
                await manager.refreshMemories()
            }
        }
    }
}
