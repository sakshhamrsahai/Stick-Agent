import Foundation

enum RichContent: Codable, Sendable {
    case calendarEvent(CalendarEventData)
    case reminder(ReminderData)
    case contacts([ContactData])
    case link(LinkData)
    case timer(TimerData)
    case memory(MemoryData)
    case callInitiated(CallData)
    case location(LocationData)
    case calendarView(CalendarViewData)
    case placeDetails(PlaceDetailsData)
    case placeList(PlaceListData)
    case routeMap(RouteMapData)
    case emailList(EmailListData)
    case emailDetail(EmailDetailData)

    private enum CodingKeys: String, CodingKey {
        case type
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)

        let single = try decoder.singleValueContainer()
        switch type {
        case "calendarEvent": self = .calendarEvent(try single.decode(CalendarEventData.self))
        case "reminder": self = .reminder(try single.decode(ReminderData.self))
        case "contacts": self = .contacts(try single.decode(ContactsWrapper.self).items)
        case "link": self = .link(try single.decode(LinkData.self))
        case "timer": self = .timer(try single.decode(TimerData.self))
        case "memory": self = .memory(try single.decode(MemoryData.self))
        case "callInitiated": self = .callInitiated(try single.decode(CallData.self))
        case "location": self = .location(try single.decode(LocationData.self))
        case "calendarView": self = .calendarView(try single.decode(CalendarViewData.self))
        case "placeDetails": self = .placeDetails(try single.decode(PlaceDetailsData.self))
        case "placeList": self = .placeList(try single.decode(PlaceListData.self))
        case "routeMap": self = .routeMap(try single.decode(RouteMapData.self))
        case "emailList": self = .emailList(try single.decode(EmailListData.self))
        case "emailDetail": self = .emailDetail(try single.decode(EmailDetailData.self))
        default: throw DecodingError.dataCorruptedError(forKey: .type, in: container, debugDescription: "Unknown type: \(type)")
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .calendarEvent(let d):
            try container.encode("calendarEvent", forKey: .type)
            try d.encode(to: encoder)
        case .reminder(let d):
            try container.encode("reminder", forKey: .type)
            try d.encode(to: encoder)
        case .contacts(let items):
            try container.encode("contacts", forKey: .type)
            try ContactsWrapper(items: items).encode(to: encoder)
        case .link(let d):
            try container.encode("link", forKey: .type)
            try d.encode(to: encoder)
        case .timer(let d):
            try container.encode("timer", forKey: .type)
            try d.encode(to: encoder)
        case .memory(let d):
            try container.encode("memory", forKey: .type)
            try d.encode(to: encoder)
        case .callInitiated(let d):
            try container.encode("callInitiated", forKey: .type)
            try d.encode(to: encoder)
        case .location(let d):
            try container.encode("location", forKey: .type)
            try d.encode(to: encoder)
        case .calendarView(let d):
            try container.encode("calendarView", forKey: .type)
            try d.encode(to: encoder)
        case .placeDetails(let d):
            try container.encode("placeDetails", forKey: .type)
            try d.encode(to: encoder)
        case .placeList(let d):
            try container.encode("placeList", forKey: .type)
            try d.encode(to: encoder)
        case .routeMap(let d):
            try container.encode("routeMap", forKey: .type)
            try d.encode(to: encoder)
        case .emailList(let d):
            try container.encode("emailList", forKey: .type)
            try d.encode(to: encoder)
        case .emailDetail(let d):
            try container.encode("emailDetail", forKey: .type)
            try d.encode(to: encoder)
        }
    }
}

private struct ContactsWrapper: Codable, Sendable {
    let type: String
    let items: [ContactData]

    init(items: [ContactData]) {
        self.type = "contacts"
        self.items = items
    }
}

struct CalendarEventData: Codable, Sendable {
    let type: String
    let title: String
    let startDate: Date
    let endDate: Date?
    let location: String?
    let notes: String?

    init(title: String, startDate: Date, endDate: Date? = nil, location: String? = nil, notes: String? = nil) {
        self.type = "calendarEvent"
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.location = location
        self.notes = notes
    }
}

struct ReminderData: Codable, Sendable {
    let type: String
    let title: String
    let dueDate: Date?
    let notes: String?
    let list: String?

    init(title: String, dueDate: Date? = nil, notes: String? = nil, list: String? = nil) {
        self.type = "reminder"
        self.title = title
        self.dueDate = dueDate
        self.notes = notes
        self.list = list
    }
}

struct ContactData: Codable, Sendable {
    let name: String
    let phone: String
}

struct LinkData: Codable, Sendable {
    let type: String
    let url: String
    let title: String?

    init(url: String, title: String? = nil) {
        self.type = "link"
        self.url = url
        self.title = title
    }
}

struct TimerData: Codable, Sendable {
    let type: String
    let minutes: Int
    let label: String
    let scheduledAt: Date

    init(minutes: Int, label: String, scheduledAt: Date = Date()) {
        self.type = "timer"
        self.minutes = minutes
        self.label = label
        self.scheduledAt = scheduledAt
    }
}

struct MemoryData: Codable, Sendable {
    let type: String
    let content: String
    let category: String

    init(content: String, category: String) {
        self.type = "memory"
        self.content = content
        self.category = category
    }
}

struct CallData: Codable, Sendable {
    let type: String
    let businessName: String
    let phone: String

    init(businessName: String, phone: String) {
        self.type = "callInitiated"
        self.businessName = businessName
        self.phone = phone
    }
}

struct LocationData: Codable, Sendable {
    let type: String
    let address: String
    let latitude: Double
    let longitude: Double

    init(address: String, latitude: Double, longitude: Double) {
        self.type = "location"
        self.address = address
        self.latitude = latitude
        self.longitude = longitude
    }
}
