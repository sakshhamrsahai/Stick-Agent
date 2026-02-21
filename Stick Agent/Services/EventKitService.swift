import EventKit

enum EventKitService {
    private static let store = EKEventStore()

    static func requestAccess() async {
        _ = try? await store.requestFullAccessToEvents()
        _ = try? await store.requestFullAccessToReminders()
    }

    // MARK: - Read Events

    static func getEvents(from startDate: Date, to endDate: Date) -> [EKEvent] {
        let predicate = store.predicateForEvents(withStart: startDate, end: endDate, calendars: nil)
        return store.events(matching: predicate).sorted { $0.startDate < $1.startDate }
    }

    static func getCalendars() -> [EKCalendar] {
        store.calendars(for: .event)
    }

    static func searchEvents(matching query: String, in range: DateInterval) -> [EKEvent] {
        let all = getEvents(from: range.start, to: range.end)
        let lowered = query.lowercased()
        return all.filter {
            $0.title?.lowercased().contains(lowered) == true
            || $0.location?.lowercased().contains(lowered) == true
            || $0.notes?.lowercased().contains(lowered) == true
        }
    }

    static func getReminderLists() -> [String] {
        store.calendars(for: .reminder).map(\.title)
    }

    static func createReminderList(name: String) -> String {
        let calendar = EKCalendar(for: .reminder, eventStore: store)
        calendar.title = name

        // Use the local source
        guard let source = store.sources.first(where: { $0.sourceType == .local })
                ?? store.defaultCalendarForNewReminders()?.source else {
            return "Could not find a local source for reminders."
        }
        calendar.source = source

        do {
            try store.saveCalendar(calendar, commit: true)
            return "Reminder list '\(name)' created."
        } catch {
            return "Failed to create list: \(error.localizedDescription)"
        }
    }

    static func createReminder(title: String, notes: String?, dueDate: Date?, list: String? = nil) async -> String {
        do {
            let granted = try await store.requestFullAccessToReminders()
            guard granted else { return "Reminders access denied. Please enable in Settings." }

            let reminder = EKReminder(eventStore: store)
            reminder.title = title
            reminder.notes = notes

            if let listName = list {
                let calendars = store.calendars(for: .reminder)
                if let match = calendars.first(where: { $0.title.caseInsensitiveCompare(listName) == .orderedSame }) {
                    reminder.calendar = match
                } else {
                    // Auto-create the list
                    let newCal = EKCalendar(for: .reminder, eventStore: store)
                    newCal.title = listName
                    if let source = store.sources.first(where: { $0.sourceType == .local })
                            ?? store.defaultCalendarForNewReminders()?.source {
                        newCal.source = source
                        try store.saveCalendar(newCal, commit: true)
                        reminder.calendar = newCal
                    } else {
                        reminder.calendar = store.defaultCalendarForNewReminders()
                    }
                }
            } else {
                reminder.calendar = store.defaultCalendarForNewReminders()
            }

            if let due = dueDate {
                reminder.dueDateComponents = Calendar.current.dateComponents(
                    [.year, .month, .day, .hour, .minute], from: due
                )
            }

            try store.save(reminder, commit: true)
            var result = "Reminder created: \(title)"
            if let list { result += " in '\(list)'" }
            if let dueDate { result += " — due \(dueDate.formatted())" }
            return result
        } catch {
            return "Failed to create reminder: \(error.localizedDescription)"
        }
    }

    static func createEvent(
        title: String,
        startDate: Date,
        endDate: Date?,
        location: String?,
        notes: String?
    ) async -> String {
        do {
            let granted = try await store.requestFullAccessToEvents()
            guard granted else { return "Calendar access denied. Please enable in Settings." }

            let event = EKEvent(eventStore: store)
            event.title = title
            event.startDate = startDate
            event.endDate = endDate ?? startDate.addingTimeInterval(3600)
            event.location = location
            event.notes = notes
            event.calendar = store.defaultCalendarForNewEvents

            try store.save(event, span: .thisEvent)
            return "Event created: \(title) on \(startDate.formatted())"
        } catch {
            return "Failed to create event: \(error.localizedDescription)"
        }
    }
}
