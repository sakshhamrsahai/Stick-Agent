import SwiftUI

struct RichContentView: View {
    let content: RichContent
    var manager: ConversationManager?

    var body: some View {
        switch content {
        case .calendarEvent(let data):
            CalendarEventCard(data: data)
        case .reminder(let data):
            ReminderCard(data: data)
        case .contacts(let items):
            ContactCard(contacts: items)
        case .link(let data):
            LinkCard(data: data)
        case .timer(let data):
            TimerCard(data: data)
        case .memory(let data):
            MemoryCard(data: data)
        case .callInitiated(let data):
            CallCard(data: data, activeCall: manager?.activeCall)
        case .location(let data):
            MapCard(data: data)
        case .calendarView(let data):
            CalendarViewCard(data: data)
        case .placeDetails(let data):
            PlaceDetailCard(data: data, manager: manager)
        case .placeList(let data):
            PlaceListCard(data: data, manager: manager)
        case .routeMap(let data):
            RouteMapCard(data: data)
        case .emailList(let data):
            EmailListCard(data: data, manager: manager)
        case .emailDetail(let data):
            EmailDetailCard(data: data)
        }
    }
}
