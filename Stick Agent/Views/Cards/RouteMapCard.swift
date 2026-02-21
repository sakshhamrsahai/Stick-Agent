import SwiftUI
import MapKit

struct RouteMapCard: View {
    let data: RouteMapData
    @State private var showMap = false

    private var originCoord: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: data.originLatitude, longitude: data.originLongitude)
    }

    private var destCoord: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: data.destinationLatitude, longitude: data.destinationLongitude)
    }

    private var routeCoords: [CLLocationCoordinate2D] {
        data.routePolyline.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) }
    }

    private var mapRegion: MKCoordinateRegion {
        let lats = [data.originLatitude, data.destinationLatitude]
        let lngs = [data.originLongitude, data.destinationLongitude]
        let center = CLLocationCoordinate2D(
            latitude: (lats.min()! + lats.max()!) / 2,
            longitude: (lngs.min()! + lngs.max()!) / 2
        )
        let span = MKCoordinateSpan(
            latitudeDelta: max(abs(lats.max()! - lats.min()!) * 1.6, 0.01),
            longitudeDelta: max(abs(lngs.max()! - lngs.min()!) * 1.6, 0.01)
        )
        return MKCoordinateRegion(center: center, span: span)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Map with route
            Map(initialPosition: .region(mapRegion)) {
                Annotation("You", coordinate: originCoord) {
                    Circle()
                        .fill(.blue)
                        .frame(width: 12, height: 12)
                        .overlay(Circle().stroke(.white, lineWidth: 2))
                }

                Marker(data.destinationName, coordinate: destCoord)

                if !routeCoords.isEmpty {
                    MapPolyline(coordinates: routeCoords)
                        .stroke(.blue, lineWidth: 4)
                }
            }
            .frame(height: 300)
            .allowsHitTesting(false)

            // Info bar
            VStack(alignment: .leading, spacing: 8) {
                Text(data.destinationName)
                    .font(.headline)

                Text(data.destinationAddress)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                HStack(spacing: 20) {
                    // ETA
                    VStack(spacing: 2) {
                        Text("\(Int(data.etaSeconds / 60))")
                            .font(.title.weight(.bold))
                            .foregroundStyle(.blue)
                        Text("min")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    // Distance
                    VStack(spacing: 2) {
                        Text(formatDistance(data.distanceMeters))
                            .font(.title3.weight(.semibold))
                        Text("distance")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    // Navigate
                    Button {
                        showMap = true
                    } label: {
                        Label("Navigate", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(.blue)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                }
                .padding(.top, 4)
            }
            .padding(16)
        }
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
        .transition(.asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .opacity
        ))
        .sheet(isPresented: $showMap) {
            MapDetailSheet(
                placeName: data.destinationName,
                latitude: data.destinationLatitude,
                longitude: data.destinationLongitude,
                routePolyline: data.routePolyline.isEmpty ? nil : data.routePolyline,
                originLatitude: data.originLatitude,
                originLongitude: data.originLongitude,
                etaSeconds: data.etaSeconds,
                distanceMeters: data.distanceMeters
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
