import Contacts

enum ContactsService {
    static func requestAccess() async -> Bool {
        do {
            return try await CNContactStore().requestAccess(for: .contacts)
        } catch {
            print("Contacts access error: \(error)")
            return false
        }
    }

    nonisolated static func search(query: String) -> [(name: String, phone: String)] {
        let store = CNContactStore()
        let keys: [CNKeyDescriptor] = [
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor
        ]
        let request = CNContactFetchRequest(keysToFetch: keys)
        var results: [(name: String, phone: String)] = []
        let queryLower = query.lowercased()

        do {
            try store.enumerateContacts(with: request) { contact, _ in
                let fullName = [contact.givenName, contact.familyName]
                    .filter { !$0.isEmpty }.joined(separator: " ")
                let nameLower = fullName.lowercased()

                if nameLower.contains(queryLower) ||
                   contact.givenName.lowercased().hasPrefix(queryLower) ||
                   contact.familyName.lowercased().hasPrefix(queryLower) {
                    results.append(contentsOf: contact.phoneNumbers.map {
                        (name: fullName, phone: $0.value.stringValue)
                    })
                }
            }
        } catch {
            print("Contact search error: \(error)")
        }
        return results
    }
}
