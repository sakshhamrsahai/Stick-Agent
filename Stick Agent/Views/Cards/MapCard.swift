import SwiftUI
import MapKit

struct MapCard: View {
    let data: LocationData
    @State private var showMap = false

    private var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: data.latitude, longitude: data.longitude)
    }

    var body: some View {
        Button {
            showMap = true
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Map(initialPosition: .region(MKCoordinateRegion(
                    center: coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
                ))) {
                    Marker(data.address, coordinate: coordinate)
                }
                .frame(height: 180)
                .allowsHitTesting(false)

                HStack(spacing: 8) {
                    Image(systemName: "mappin.and.ellipse")
                        .foregroundStyle(.red)
                    Text(data.address)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .padding(12)
            }
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .transition(.asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .opacity
        ))
        .sheet(isPresented: $showMap) {
            MapDetailSheet(
                placeName: data.address,
                latitude: data.latitude,
                longitude: data.longitude
            )
        }
    }
}
