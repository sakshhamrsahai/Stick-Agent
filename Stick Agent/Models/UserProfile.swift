import Foundation

struct UserProfile: Sendable {
    var name: String = ""
    var phone: String = ""
    var latitude: Double = 0
    var longitude: Double = 0
    var address: String = ""

    static func loadSaved() -> UserProfile {
        var profile = UserProfile()
        profile.name = UserDefaults.standard.string(forKey: "userProfile.name") ?? ""
        profile.phone = UserDefaults.standard.string(forKey: "userProfile.phone") ?? ""
        return profile
    }

    func save() {
        UserDefaults.standard.set(name, forKey: "userProfile.name")
        UserDefaults.standard.set(phone, forKey: "userProfile.phone")
    }
}
