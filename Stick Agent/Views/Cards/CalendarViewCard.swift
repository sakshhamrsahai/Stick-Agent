import SwiftUI

struct CalendarViewCard: View {
    let data: CalendarViewData
    @State private var selectedDate: Date

    init(data: CalendarViewData) {
        self.data = data
        self._selectedDate = State(initialValue: data.focusDate)
    }

    private var daysInRange: [Date] {
        var dates: [Date] = []
        let calendar = Calendar.current
        var current = calendar.startOfDay(for: data.rangeStart)
        let end = calendar.startOfDay(for: data.rangeEnd)
        while current <= end {
            dates.append(current)
            current = calendar.date(byAdding: .day, value: 1, to: current)!
        }
        return dates
    }

    private var eventsForSelectedDay: [CalendarEventItem] {
        let calendar = Calendar.current
        return data.events.filter { calendar.isDate($0.startDate, inSameDayAs: selectedDate) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Month strip
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(daysInRange, id: \.self) { date in
                            DayCell(
                                date: date,
                                isSelected: Calendar.current.isDate(date, inSameDayAs: selectedDate),
                                isToday: Calendar.current.isDateInToday(date),
                                hasEvents: data.events.contains { Calendar.current.isDate($0.startDate, inSameDayAs: date) }
                            )
                            .id(date)
                            .onTapGesture { withAnimation(.smooth) { selectedDate = date } }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .onAppear {
                    proxy.scrollTo(Calendar.current.startOfDay(for: data.focusDate), anchor: .center)
                }
            }

            Divider().padding(.horizontal, 16)

            // Event list
            if eventsForSelectedDay.isEmpty {
                Text("No events")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                VStack(spacing: 0) {
                    ForEach(eventsForSelectedDay) { event in
                        EventRow(event: event)
                        if event.id != eventsForSelectedDay.last?.id {
                            Divider().padding(.leading, 44)
                        }
                    }
                }
                .padding(.vertical, 8)
            }
        }
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
        .transition(.asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .opacity
        ))
    }
}

// MARK: - Day Cell

private struct DayCell: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let hasEvents: Bool

    var body: some View {
        VStack(spacing: 4) {
            Text(date.formatted(.dateTime.weekday(.short)))
                .font(.caption2)
                .foregroundStyle(isSelected ? .white : .secondary)

            Text(date.formatted(.dateTime.day()))
                .font(.subheadline.weight(isToday ? .bold : .medium))
                .foregroundStyle(isSelected ? .white : .primary)

            Circle()
                .fill(hasEvents ? (isSelected ? .white : .blue) : .clear)
                .frame(width: 4, height: 4)
        }
        .frame(width: 40, height: 56)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isSelected ? Color.blue : (isToday ? Color.blue.opacity(0.1) : .clear))
        )
    }
}

// MARK: - Event Row

private struct EventRow: View {
    let event: CalendarEventItem
    @State private var isExpanded = false

    private var colorFromHex: Color {
        Color(hex: event.calendarColor) ?? .blue
    }

    var body: some View {
        Button {
            withAnimation(.smooth) { isExpanded.toggle() }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Circle()
                        .fill(colorFromHex)
                        .frame(width: 8, height: 8)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.title)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.primary)

                        Text(timeRange)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                }

                if isExpanded {
                    VStack(alignment: .leading, spacing: 6) {
                        if let location = event.location, !location.isEmpty {
                            Label(location, systemImage: "mappin")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if let notes = event.notes, !notes.isEmpty {
                            Text(notes)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(3)
                        }

                        Label(event.calendarName, systemImage: "calendar")
                            .font(.caption)
                            .foregroundStyle(colorFromHex)

                        Button {
                            if let url = URL(string: "calshow://") {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            Text("Open in Calendar")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.blue)
                        }
                    }
                    .padding(.leading, 18)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .buttonStyle(.plain)
    }

    private var timeRange: String {
        if event.isAllDay { return "All day" }
        let fmt = DateFormatter()
        fmt.timeStyle = .short
        return "\(fmt.string(from: event.startDate)) – \(fmt.string(from: event.endDate))"
    }
}

// MARK: - Color Hex Extension

private extension Color {
    init?(hex: String) {
        let cleaned = hex.trimmingCharacters(in: .alphanumerics.inverted)
        guard cleaned.count == 6, let int = UInt64(cleaned, radix: 16) else { return nil }
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}
