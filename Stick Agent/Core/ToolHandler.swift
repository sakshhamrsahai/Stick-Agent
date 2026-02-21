import Foundation
import UIKit
import EventKit
import CoreLocation

enum ToolHandler {
    static func handle(_ toolCall: ToolCall, userPhone: String, userName: String = "", messages: [Message] = [], userLatitude: Double = 0, userLongitude: Double = 0) async -> (String, RichContent?) {
        switch toolCall.name {
        case "make_call":
            return await handleMakeCall(toolCall.arguments, userPhone: userPhone, userName: userName, messages: messages)
        case "lookup_contact":
            return handleLookupContact(toolCall.arguments)
        case "save_memory":
            return await handleSaveMemory(toolCall.arguments)
        case "delete_memory":
            return await handleDeleteMemory(toolCall.arguments)
        case "send_message":
            return await handleSendMessage(toolCall.arguments)
        case "set_reminder":
            return await handleSetReminder(toolCall.arguments)
        case "get_reminder_lists":
            return handleGetReminderLists()
        case "create_reminder_list":
            return handleCreateReminderList(toolCall.arguments)
        case "create_calendar_event":
            return await handleCreateCalendarEvent(toolCall.arguments)
        case "set_timer":
            return await handleSetTimer(toolCall.arguments)
        case "get_current_datetime":
            return (handleGetCurrentDatetime(), nil)
        case "open_url":
            return await handleOpenURL(toolCall.arguments)
        case "get_calendar_events":
            return handleGetCalendarEvents(toolCall.arguments)
        case "search_places":
            return await handleSearchPlaces(toolCall.arguments, userLatitude: userLatitude, userLongitude: userLongitude)
        case "get_directions":
            return await handleGetDirections(toolCall.arguments, userLatitude: userLatitude, userLongitude: userLongitude)
        case "get_place_info":
            return await handleGetPlaceInfo(toolCall.arguments, userLatitude: userLatitude, userLongitude: userLongitude)
        case "get_recent_emails":
            return await handleGetRecentEmails(toolCall.arguments)
        case "search_emails":
            return await handleSearchEmails(toolCall.arguments)
        case "read_email":
            return await handleReadEmail(toolCall.arguments)
        case "flag_email":
            return await handleFlagEmail(toolCall.arguments)
        default:
            return ("Unknown tool: \(toolCall.name)", nil)
        }
    }

    // MARK: - Existing Handlers

    private static func handleLookupContact(_ args: [String: Any]) -> (String, RichContent?) {
        let query = args["query"] as? String ?? ""
        let results = ContactsService.search(query: query)
        if results.isEmpty {
            return ("No contacts found matching '\(query)'", nil)
        }
        let formatted = results.map { "\($0.name): \($0.phone)" }.joined(separator: "\n")
        let contactItems = results.map { ContactData(name: $0.name, phone: $0.phone) }
        return ("Found \(results.count) contact(s):\n\(formatted)", .contacts(contactItems))
    }

    private static func handleMakeCall(_ args: [String: Any], userPhone: String, userName: String, messages: [Message]) async -> (String, RichContent?) {
        let phone = args["phone_number"] as? String ?? ""
        let business = args["business_name"] as? String ?? "Unknown"
        let purpose = args["call_purpose"] as? String ?? ""
        let instructions = args["call_instructions"] as? String ?? ""

        let context = messages
            .filter { $0.role == .user || $0.role == .assistant }
            .suffix(30)
            .map { ["role": $0.role.rawValue, "content": $0.content] }

        do {
            let result = try await SupabaseService.shared.invoke(
                function: "initiate-call",
                body: [
                    "phone_number": phone,
                    "business_name": business,
                    "call_purpose": purpose,
                    "call_instructions": instructions,
                    "user_phone_for_transfer": userPhone,
                    "user_name": userName,
                    "conversation_context": context
                ]
            )
            print("[Call] Edge function response: \(result)")
            let callId = result["callId"] as? String ?? "unknown"
            print("[Call] Extracted callId: \(callId)")
            let text = "Call initiated to \(business) at \(phone). Call ID: \(callId)"
            return (text, .callInitiated(CallData(businessName: business, phone: phone)))
        } catch {
            return ("Failed to place call: \(error.localizedDescription)", nil)
        }
    }

    private static func handleSaveMemory(_ args: [String: Any]) async -> (String, RichContent?) {
        let content = args["content"] as? String ?? ""
        let category = args["category"] as? String ?? "general"

        do {
            let result = try await SupabaseService.shared.insert(
                into: "memories",
                values: ["content": content, "category": category]
            )
            let id = result["id"] as? String ?? "unknown"
            let text = "Memory saved (id: \(id)): \(content)"
            return (text, .memory(MemoryData(content: content, category: category)))
        } catch {
            return ("Failed to save memory: \(error.localizedDescription)", nil)
        }
    }

    private static func handleDeleteMemory(_ args: [String: Any]) async -> (String, RichContent?) {
        let memoryId = args["memory_id"] as? String ?? ""

        do {
            try await SupabaseService.shared.delete(from: "memories", column: "id", value: memoryId)
            return ("Memory deleted.", nil)
        } catch {
            return ("Failed to delete memory: \(error.localizedDescription)", nil)
        }
    }

    // MARK: - New Handlers

    private static func handleSendMessage(_ args: [String: Any]) async -> (String, RichContent?) {
        let phone = args["phone_number"] as? String ?? ""
        let message = args["message"] as? String ?? ""

        let encoded = message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? message
        guard let url = URL(string: "sms:\(phone)&body=\(encoded)") else {
            return ("Failed to compose message: invalid phone number.", nil)
        }

        let opened = await UIApplication.shared.open(url)
        let text = opened
            ? "Messages app opened with text to \(phone). The user can review and send."
            : "Could not open Messages app."
        return (text, nil)
    }

    private static func handleSetReminder(_ args: [String: Any]) async -> (String, RichContent?) {
        let title = args["title"] as? String ?? "Reminder"
        let notes = args["notes"] as? String
        let dueDate: Date? = (args["due_date"] as? String).flatMap { parseISO8601($0) }
        let list = args["list"] as? String

        let text = await EventKitService.createReminder(title: title, notes: notes, dueDate: dueDate, list: list)
        let rich = RichContent.reminder(ReminderData(title: title, dueDate: dueDate, notes: notes, list: list))
        return (text, rich)
    }

    private static func handleGetReminderLists() -> (String, RichContent?) {
        let lists = EventKitService.getReminderLists()
        if lists.isEmpty {
            return ("No reminder lists found.", nil)
        }
        let formatted = lists.map { "• \($0)" }.joined(separator: "\n")
        return ("Reminder lists:\n\(formatted)", nil)
    }

    private static func handleCreateReminderList(_ args: [String: Any]) -> (String, RichContent?) {
        let name = args["name"] as? String ?? ""
        guard !name.isEmpty else { return ("Please provide a list name.", nil) }
        let result = EventKitService.createReminderList(name: name)
        return (result, nil)
    }

    private static func handleCreateCalendarEvent(_ args: [String: Any]) async -> (String, RichContent?) {
        let title = args["title"] as? String ?? "Event"
        let startDateStr = args["start_date"] as? String ?? ""
        guard let startDate = parseISO8601(startDateStr) else {
            return ("Invalid start_date format. Use ISO 8601 (e.g. 2026-02-17T14:00:00).", nil)
        }
        let endDate = (args["end_date"] as? String).flatMap { parseISO8601($0) }
        let location = args["location"] as? String
        let notes = args["notes"] as? String

        let text = await EventKitService.createEvent(
            title: title,
            startDate: startDate,
            endDate: endDate,
            location: location,
            notes: notes
        )
        let rich = RichContent.calendarEvent(CalendarEventData(
            title: title, startDate: startDate, endDate: endDate, location: location, notes: notes
        ))
        return (text, rich)
    }

    private static func handleSetTimer(_ args: [String: Any]) async -> (String, RichContent?) {
        let minutes: Int
        if let m = args["minutes"] as? Int {
            minutes = m
        } else if let m = args["minutes"] as? Double {
            minutes = Int(m)
        } else {
            return ("Invalid minutes value.", nil)
        }
        let label = args["label"] as? String ?? "Timer"

        guard minutes > 0 else { return ("Timer must be at least 1 minute.", nil) }
        let text = await NotificationService.scheduleTimer(minutes: minutes, label: label)
        return (text, .timer(TimerData(minutes: minutes, label: label)))
    }

    private static func handleGetCurrentDatetime() -> String {
        let now = Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        let iso = formatter.string(from: now)

        formatter.dateFormat = "EEEE, MMMM d, yyyy 'at' h:mm a zzz"
        let readable = formatter.string(from: now)

        return "Current time: \(readable) (ISO: \(iso)). Timezone: \(TimeZone.current.identifier)"
    }

    private static func handleOpenURL(_ args: [String: Any]) async -> (String, RichContent?) {
        let urlString = args["url"] as? String ?? ""
        guard let url = URL(string: urlString) else {
            return ("Invalid URL: \(urlString)", nil)
        }

        let opened = await UIApplication.shared.open(url)
        let text = opened ? "Opened: \(urlString)" : "Could not open URL: \(urlString)"
        let rich = RichContent.link(LinkData(url: urlString, title: url.host))
        return (text, rich)
    }

    // MARK: - Calendar

    private static func handleGetCalendarEvents(_ args: [String: Any]) -> (String, RichContent?) {
        let startStr = args["start_date"] as? String ?? ""
        let endStr = args["end_date"] as? String ?? ""
        let query = args["query"] as? String

        guard let startDate = parseISO8601(startStr) else {
            return ("Invalid start_date. Use ISO 8601 format.", nil)
        }
        guard let endDate = parseISO8601(endStr) else {
            return ("Invalid end_date. Use ISO 8601 format.", nil)
        }

        let events: [EKEvent]
        if let query, !query.isEmpty {
            events = EventKitService.searchEvents(matching: query, in: DateInterval(start: startDate, end: endDate))
        } else {
            events = EventKitService.getEvents(from: startDate, to: endDate)
        }

        let items = events.map { event in
            CalendarEventItem(
                id: event.eventIdentifier ?? UUID().uuidString,
                title: event.title ?? "Untitled",
                startDate: event.startDate,
                endDate: event.endDate,
                isAllDay: event.isAllDay,
                calendarName: event.calendar?.title ?? "Calendar",
                calendarColor: hexString(from: event.calendar?.cgColor),
                location: event.location,
                notes: event.notes
            )
        }

        let data = CalendarViewData(
            events: items,
            focusDate: startDate,
            rangeStart: startDate,
            rangeEnd: endDate
        )

        if items.isEmpty {
            let text = query != nil
                ? "No events matching '\(query!)' found in that date range."
                : "No events found in that date range."
            return (text, .calendarView(data))
        }

        let summary = items.map { item in
            let fmt = DateFormatter()
            fmt.dateStyle = .short
            fmt.timeStyle = .short
            let time = item.isAllDay ? "All day" : fmt.string(from: item.startDate)
            return "• \(item.title) — \(time)"
        }.joined(separator: "\n")

        return ("Found \(items.count) event(s):\n\(summary)", .calendarView(data))
    }

    private static func hexString(from cgColor: CGColor?) -> String {
        guard let cgColor, let components = cgColor.converted(to: CGColorSpaceCreateDeviceRGB(), intent: .defaultIntent, options: nil)?.components, components.count >= 3 else {
            return "007AFF"
        }
        let r = Int(components[0] * 255)
        let g = Int(components[1] * 255)
        let b = Int(components[2] * 255)
        return String(format: "%02X%02X%02X", r, g, b)
    }

    // MARK: - Places

    private static func handleSearchPlaces(_ args: [String: Any], userLatitude: Double, userLongitude: Double) async -> (String, RichContent?) {
        let query = args["query"] as? String ?? ""
        guard !query.isEmpty else { return ("Please provide a search query.", nil) }

        do {
            let results = try await PlacesService.search(query: query, latitude: userLatitude, longitude: userLongitude)
            guard !results.isEmpty else { return ("No places found for '\(query)'.", nil) }

            let userCoord = CLLocationCoordinate2D(latitude: userLatitude, longitude: userLongitude)
            var placesWithRoutes: [PlaceWithRoute] = []

            for result in results.prefix(8) {
                let route = try? await DirectionsService.getRoute(
                    from: userCoord,
                    to: CLLocationCoordinate2D(latitude: result.latitude, longitude: result.longitude)
                )
                placesWithRoutes.append(PlaceWithRoute(
                    id: UUID().uuidString,
                    name: result.name,
                    phone: result.phone,
                    address: result.address,
                    latitude: result.latitude,
                    longitude: result.longitude,
                    category: result.category,
                    distanceMeters: route?.distanceMeters ?? 0,
                    etaSeconds: route?.etaSeconds ?? 0,
                    routePolyline: route?.polylinePoints ?? []
                ))
            }

            placesWithRoutes.sort { $0.etaSeconds < $1.etaSeconds }

            let data = PlaceListData(
                query: query,
                places: placesWithRoutes,
                userLatitude: userLatitude,
                userLongitude: userLongitude
            )

            let summary = placesWithRoutes.enumerated().map { i, p in
                let eta = p.etaSeconds > 0 ? "\(Int(p.etaSeconds / 60)) min" : "?"
                return "\(i + 1). \(p.name) — \(eta) away"
            }.joined(separator: "\n")

            return ("Found \(placesWithRoutes.count) places for '\(query)':\n\(summary)", .placeList(data))
        } catch {
            return ("Place search failed: \(error.localizedDescription)", nil)
        }
    }

    private static func handleGetDirections(_ args: [String: Any], userLatitude: Double, userLongitude: Double) async -> (String, RichContent?) {
        let name = args["destination_name"] as? String ?? "Destination"
        let address = args["destination_address"] as? String ?? ""

        do {
            let results = try await PlacesService.search(query: "\(name) \(address)", latitude: userLatitude, longitude: userLongitude, limit: 1)
            guard let place = results.first else { return ("Could not find '\(name)'.", nil) }

            let userCoord = CLLocationCoordinate2D(latitude: userLatitude, longitude: userLongitude)
            let destCoord = CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
            let route = try await DirectionsService.getRoute(from: userCoord, to: destCoord)

            let data = RouteMapData(
                originLatitude: userLatitude,
                originLongitude: userLongitude,
                destinationLatitude: place.latitude,
                destinationLongitude: place.longitude,
                destinationName: place.name,
                destinationAddress: place.address,
                distanceMeters: route.distanceMeters,
                etaSeconds: route.etaSeconds,
                routePolyline: route.polylinePoints
            )

            let etaMin = Int(route.etaSeconds / 60)
            let distKm = String(format: "%.1f", route.distanceMeters / 1000)
            return ("Route to \(place.name): \(etaMin) min, \(distKm) km", .routeMap(data))
        } catch {
            return ("Could not get directions: \(error.localizedDescription)", nil)
        }
    }

    private static func handleGetPlaceInfo(_ args: [String: Any], userLatitude: Double, userLongitude: Double) async -> (String, RichContent?) {
        let name = args["name"] as? String ?? ""
        let address = args["address"] as? String

        let query = [name, address].compactMap { $0 }.joined(separator: " ")
        guard !query.isEmpty else { return ("Please provide a place name.", nil) }

        do {
            let results = try await PlacesService.search(query: query, latitude: userLatitude, longitude: userLongitude, limit: 1)
            guard let place = results.first else { return ("No place found for '\(name)'.", nil) }

            let data = PlaceDetailsData(
                name: place.name,
                phone: place.phone,
                address: place.address,
                latitude: place.latitude,
                longitude: place.longitude,
                category: place.category,
                url: place.url
            )

            var info = [place.name]
            if !place.address.isEmpty { info.append("Address: \(place.address)") }
            if let phone = place.phone { info.append("Phone: \(phone)") }
            if let category = place.category { info.append("Category: \(category)") }

            return (info.joined(separator: "\n"), .placeDetails(data))
        } catch {
            return ("Place lookup failed: \(error.localizedDescription)", nil)
        }
    }

    // MARK: - Email

    private static func handleGetRecentEmails(_ args: [String: Any]) async -> (String, RichContent?) {
        guard GmailService.shared.isSignedIn else {
            return ("Gmail is not connected. Please sign in via Settings > Email.", nil)
        }

        let count = args["count"] as? Int ?? 10

        do {
            let emails = try await GmailService.shared.getRecentEmails(count: count)
            let data = EmailListData(emails: emails, query: nil, totalCount: emails.count)

            let summary = emails.prefix(5).map { email in
                let unread = email.isUnread ? "[NEW] " : ""
                return "• \(unread)\(email.from): \(email.subject)"
            }.joined(separator: "\n")

            return ("Latest \(emails.count) emails:\n\(summary)", .emailList(data))
        } catch {
            return ("Failed to fetch emails: \(error.localizedDescription)", nil)
        }
    }

    private static func handleSearchEmails(_ args: [String: Any]) async -> (String, RichContent?) {
        guard GmailService.shared.isSignedIn else {
            return ("Gmail is not connected. Please sign in via Settings > Email.", nil)
        }

        let query = args["query"] as? String ?? ""
        let maxResults = args["max_results"] as? Int ?? 20

        do {
            let emails = try await GmailService.shared.searchEmails(query: query, maxResults: maxResults)
            let data = EmailListData(emails: emails, query: query, totalCount: emails.count)

            let summary = emails.prefix(5).map { "• \($0.from): \($0.subject)" }.joined(separator: "\n")
            return ("Found \(emails.count) emails for '\(query)':\n\(summary)", .emailList(data))
        } catch {
            return ("Email search failed: \(error.localizedDescription)", nil)
        }
    }

    private static func handleReadEmail(_ args: [String: Any]) async -> (String, RichContent?) {
        guard GmailService.shared.isSignedIn else {
            return ("Gmail is not connected. Please sign in via Settings > Email.", nil)
        }

        let emailId = args["email_id"] as? String ?? ""
        guard !emailId.isEmpty else { return ("Missing email_id.", nil) }

        do {
            let detail = try await GmailService.shared.getEmailDetail(id: emailId)
            let data = EmailDetailData(
                id: detail.id, from: detail.from, to: detail.to,
                subject: detail.subject, body: detail.body,
                date: detail.date, isUnread: detail.isUnread, labels: detail.labels
            )
            return ("Email from \(detail.from): \(detail.subject)\n\n\(detail.body.prefix(500))", .emailDetail(data))
        } catch {
            return ("Failed to read email: \(error.localizedDescription)", nil)
        }
    }

    private static func handleFlagEmail(_ args: [String: Any]) async -> (String, RichContent?) {
        guard GmailService.shared.isSignedIn else {
            return ("Gmail is not connected. Please sign in via Settings > Email.", nil)
        }

        let emailId = args["email_id"] as? String ?? ""
        let action = args["action"] as? String ?? ""

        var addLabels: [String] = []
        var removeLabels: [String] = []

        switch action {
        case "spam": addLabels = ["SPAM"]
        case "star": addLabels = ["STARRED"]
        case "archive": removeLabels = ["INBOX"]
        case "mark_read": removeLabels = ["UNREAD"]
        case "mark_unread": addLabels = ["UNREAD"]
        default: return ("Unknown action: \(action). Use: spam, star, archive, mark_read, mark_unread.", nil)
        }

        do {
            try await GmailService.shared.modifyEmail(id: emailId, addLabels: addLabels, removeLabels: removeLabels)
            return ("Email \(action) applied successfully.", nil)
        } catch {
            return ("Failed to \(action) email: \(error.localizedDescription)", nil)
        }
    }

    // MARK: - Helpers

    private static func parseISO8601(_ string: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        if let date = formatter.date(from: string) { return date }

        // Try without timezone (assume local)
        formatter.formatOptions = [.withFullDate, .withFullTime]
        if let date = formatter.date(from: string) { return date }

        // Try basic format: 2026-02-17T14:00:00
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        df.timeZone = .current
        return df.date(from: string)
    }
}
