import Foundation

struct CalendarViewData: Codable, Sendable {
    let type: String
    let events: [CalendarEventItem]
    let focusDate: Date
    let rangeStart: Date
    let rangeEnd: Date

    init(events: [CalendarEventItem], focusDate: Date, rangeStart: Date, rangeEnd: Date) {
        self.type = "calendarView"
        self.events = events
        self.focusDate = focusDate
        self.rangeStart = rangeStart
        self.rangeEnd = rangeEnd
    }
}

struct CalendarEventItem: Codable, Sendable, Identifiable {
    let id: String
    let title: String
    let startDate: Date
    let endDate: Date
    let isAllDay: Bool
    let calendarName: String
    let calendarColor: String
    let location: String?
    let notes: String?
}
