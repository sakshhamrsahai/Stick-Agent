import SwiftUI

struct SettingsView: View {
    @Bindable var manager: ConversationManager
    var location: LocationService

    var body: some View {
        NavigationStack {
            Form {
                Section("Profile") {
                    TextField("Name", text: $manager.userProfile.name)
                    TextField("Phone Number", text: $manager.userProfile.phone)
                        .keyboardType(.phonePad)
                }

                Section("Location") {
                    if location.address.isEmpty {
                        Button("Detect Location") {
                            location.requestPermission()
                        }
                    } else {
                        LabeledContent("Address", value: location.address)
                        LabeledContent("Coordinates", value: String(
                            format: "%.4f, %.4f",
                            location.latitude,
                            location.longitude
                        ))
                    }
                }

                Section("Email") {
                    if GmailAuthService.shared.isSignedIn {
                        LabeledContent("Account", value: GmailAuthService.shared.email)
                        Button("Disconnect Gmail", role: .destructive) {
                            GmailAuthService.shared.signOut()
                        }
                    } else {
                        Button {
                            Task {
                                _ = try? await GmailAuthService.shared.signIn()
                            }
                        } label: {
                            Label("Connect Gmail", systemImage: "envelope.badge")
                        }
                    }
                }

                Section("Memories") {
                    NavigationLink("Manage Memories") {
                        MemoriesView(manager: manager)
                    }
                }

                Section("Conversation") {
                    Button("Clear Conversation History", role: .destructive) {
                        manager.clearConversation()
                    }
                }
            }
            .navigationTitle("Settings")
            .onDisappear {
                manager.userProfile.save()
            }
        }
    }
}
