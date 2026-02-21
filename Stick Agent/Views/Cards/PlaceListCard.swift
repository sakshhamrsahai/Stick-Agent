import SwiftUI
import MapKit

struct PlaceListCard: View {
    let data: PlaceListData
    var manager: ConversationManager?
    @State private var expandedId: String?

    private var mapRegion: MKCoordinateRegion {
        let coords = data.places.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
            + [CLLocationCoordinate2D(latitude: data.userLatitude, longitude: data.userLongitude)]

        let lats = coords.map(\.latitude)
        let lngs = coords.map(\.longitude)

        let center = CLLocationCoordinate2D(
            latitude: (lats.min()! + lats.max()!) / 2,
            longitude: (lngs.min()! + lngs.max()!) / 2
        )
        let span = MKCoordinateSpan(
            latitudeDelta: max((lats.max()! - lats.min()!) * 1.4, 0.01),
            longitudeDelta: max((lngs.max()! - lngs.min()!) * 1.4, 0.01)
        )
        return MKCoordinateRegion(center: center, span: span)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Map with all pins
            Map(initialPosition: .region(mapRegion)) {
                // User location
                Annotation("You", coordinate: CLLocationCoordinate2D(latitude: data.userLatitude, longitude: data.userLongitude)) {
                    Circle()
                        .fill(.blue)
                        .frame(width: 12, height: 12)
                        .overlay(Circle().stroke(.white, lineWidth: 2))
                }

                ForEach(data.places) { place in
                    Marker(place.name, coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude))
                }

                // Route polylines
                ForEach(data.places) { place in
                    if !place.routePolyline.isEmpty {
                        MapPolyline(coordinates: place.routePolyline.map {
                            CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng)
                        })
                        .stroke(.blue.opacity(0.3), lineWidth: 2)
                    }
                }
            }
            .frame(height: 250)
            .allowsHitTesting(false)

            // Place list
            VStack(spacing: 0) {
                ForEach(Array(data.places.enumerated()), id: \.element.id) { index, place in
                    PlaceRow(
                        place: place,
                        rank: index + 1,
                        isExpanded: expandedId == place.id,
                        userLatitude: data.userLatitude,
                        userLongitude: data.userLongitude,
                        manager: manager
                    )
                    .onTapGesture {
                        withAnimation(.smooth) {
                            expandedId = expandedId == place.id ? nil : place.id
                        }
                    }

                    if index < data.places.count - 1 {
                        Divider().padding(.leading, 44)
                    }
                }
            }
            .padding(.vertical, 8)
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

private struct PlaceRow: View {
    let place: PlaceWithRoute
    let rank: Int
    let isExpanded: Bool
    let userLatitude: Double
    let userLongitude: Double
    var manager: ConversationManager?
    @State private var showMap = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("\(rank)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(.blue)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name)
                        .font(.subheadline.weight(.medium))
                    if let category = place.category {
                        Text(category)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    if place.etaSeconds > 0 {
                        Text("\(Int(place.etaSeconds / 60)) min")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.blue)
                    }
                    if place.distanceMeters > 0 {
                        Text(formatDistance(place.distanceMeters))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if isExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    if let phone = place.phone, !phone.isEmpty {
                        HStack {
                            Label(phone, systemImage: "phone")
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            Spacer()

                            if let manager {
                                Button {
                                    Task {
                                        await manager.sendText("Call \(place.name) at \(phone)")
                                    }
                                } label: {
                                    Label("Have Stick Call", systemImage: "phone.arrow.up.right")
                                        .font(.caption2.weight(.semibold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(.green)
                                        .foregroundStyle(.white)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }

                    Label(place.address, systemImage: "mappin")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button {
                        showMap = true
                    } label: {
                        Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.blue)
                    }
                }
                .padding(.leading, 32)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .sheet(isPresented: $showMap) {
            MapDetailSheet(
                placeName: place.name,
                latitude: place.latitude,
                longitude: place.longitude,
                routePolyline: place.routePolyline.isEmpty ? nil : place.routePolyline,
                originLatitude: userLatitude,
                originLongitude: userLongitude,
                etaSeconds: place.etaSeconds,
                distanceMeters: place.distanceMeters
            )
        }
    }

    private func formatDistance(_ meters: Double) -> String {
        if meters >= 1000 {
            return String(format: "%.1f km", meters / 1000)
        }
        return "\(Int(meters)) m"
    }
}
