import AVFAudio
import SwiftUI

@main
struct Stick_AgentApp: App {
    @State private var manager = ConversationManager()
    @State private var location = LocationService()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            TabView {
                Tab("Chat", systemImage: "message.fill") {
                    ConversationView(manager: manager)
                        .callTransferAlert(call: manager.activeCall)
                }

                Tab("Settings", systemImage: "gear") {
                    SettingsView(manager: manager, location: location)
                }
            }
            .task {
                let micGranted = await AVAudioApplication.requestRecordPermission()
                if !micGranted { print("Microphone permission denied") }

                let contactsGranted = await ContactsService.requestAccess()
                if !contactsGranted { print("Contacts permission denied") }

                let notificationsGranted = await NotificationService.requestAccess()
                if !notificationsGranted { print("Notifications permission denied") }

                await EventKitService.requestAccess()

                location.requestPermission()
                manager.userProfile.latitude = location.latitude
                manager.userProfile.longitude = location.longitude
                manager.userProfile.address = location.address
                await manager.startSession()
            }
            .onChange(of: location.address) {
                manager.userProfile.latitude = location.latitude
                manager.userProfile.longitude = location.longitude
                manager.userProfile.address = location.address
            }
            .onChange(of: scenePhase) { _, newPhase in
                switch newPhase {
                case .background:
                    manager.appDidEnterBackground()
                case .active:
                    manager.appDidBecomeActive()
                default:
                    break
                }
            }
        }
    }
}
