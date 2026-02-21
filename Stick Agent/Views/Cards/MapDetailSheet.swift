import SwiftUI
import MapKit

struct MapDetailSheet: View {
    let placeName: String
    let latitude: Double
    let longitude: Double
    var routePolyline: [CoordinatePoint]?
    var originLatitude: Double?
    var originLongitude: Double?
    var etaSeconds: Double?
    var distanceMeters: Double?
    @Environment(\.dismiss) private var dismiss

    private var destCoord: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    private var isRouteMode: Bool {
        routePolyline != nil && originLatitude != nil && originLongitude != nil
    }

    private var originCoord: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: originLatitude ?? latitude, longitude: originLongitude ?? longitude)
    }

    private var mapPosition: MapCameraPosition {
        if isRouteMode {
            let lats = [originCoord.latitude, destCoord.latitude]
            let lngs = [originCoord.longitude, destCoord.longitude]
            let center = CLLocationCoordinate2D(
                latitude: (lats.min()! + lats.max()!) / 2,
                longitude: (lngs.min()! + lngs.max()!) / 2
            )
            let span = MKCoordinateSpan(
                latitudeDelta: max(abs(lats.max()! - lats.min()!) * 1.6, 0.01),
                longitudeDelta: max(abs(lngs.max()! - lngs.min()!) * 1.6, 0.01)
            )
            return .region(MKCoordinateRegion(center: center, span: span))
        } else {
            return .region(MKCoordinateRegion(
                center: destCoord,
                span: MKCoordinateSpan(latitudeDelta: 0.008, longitudeDelta: 0.008)
            ))
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Map(initialPosition: mapPosition) {
                Marker(placeName, coordinate: destCoord)

                if isRouteMode {
                    Annotation("You", coordinate: originCoord) {
                        Circle()
                            .fill(.blue)
                            .frame(width: 12, height: 12)
                            .overlay(Circle().stroke(.white, lineWidth: 2))
                    }

                    if let polyline = routePolyline, !polyline.isEmpty {
                        MapPolyline(coordinates: polyline.map {
                            CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng)
                        })
                        .stroke(.blue, lineWidth: 5)
                    }
                }
            }
            .ignoresSafeArea()

            // Dismiss button
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 36, height: 36)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
            }
            .padding(.leading, 16)
            .padding(.top, 16)

            // Route info bar or navigate button
            VStack {
                Spacer()
                if isRouteMode {
                    routeInfoBar
                } else {
                    navigateButton
                }
            }
        }
    }

    private var routeInfoBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(placeName)
                        .font(.headline)
                        .lineLimit(1)
                }

                Spacer()

                if let eta = etaSeconds, eta > 0 {
                    VStack(spacing: 1) {
                        Text("\(Int(eta / 60))")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(.blue)
                        Text("min")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                if let dist = distanceMeters, dist > 0 {
                    VStack(spacing: 1) {
                        Text(formatDistance(dist))
                            .font(.subheadline.weight(.semibold))
                        Text("distance")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Button {
                openInMaps()
            } label: {
                Label("Navigate in Maps", systemImage: "arrow.triangle.turn.up.right.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(16)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private var navigateButton: some View {
        Button {
            openInMaps()
        } label: {
            Label("Navigate in Maps", systemImage: "arrow.triangle.turn.up.right.circle.fill")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
        }
        .buttonStyle(.borderedProminent)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private func openInMaps() {
        let destination = MKMapItem(location: CLLocation(latitude: destCoord.latitude, longitude: destCoord.longitude), address: nil)
        destination.name = placeName
        destination.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }

    private func formatDistance(_ meters: Double) -> String {
        if meters >= 1000 {
            return String(format: "%.1f km", meters / 1000)
        }
        return "\(Int(meters)) m"
    }
}
