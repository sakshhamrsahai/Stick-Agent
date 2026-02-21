import SwiftUI
import MapKit

struct PlaceDetailCard: View {
    let data: PlaceDetailsData
    var manager: ConversationManager?
    @State private var showMap = false

    private var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: data.latitude, longitude: data.longitude)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(data.name)
                        .font(.headline)
                    if let category = data.category {
                        Text(category)
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(.blue.opacity(0.1))
                            .foregroundStyle(.blue)
                            .clipShape(Capsule())
                    }
                }
                Spacer()
            }

            // Phone
            if let phone = data.phone, !phone.isEmpty {
                HStack(spacing: 12) {
                    Label(phone, systemImage: "phone")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Spacer()

                    if let manager {
                        Button {
                            Task {
                                await manager.sendText("Call \(data.name) at \(phone)")
                            }
                        } label: {
                            Label("Have Stick Call", systemImage: "phone.arrow.up.right")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(.green)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                    }
                }
            }

            // Address
            Label(data.address, systemImage: "mappin")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            // Website
            if let urlStr = data.url, let url = URL(string: urlStr) {
                Button {
                    UIApplication.shared.open(url)
                } label: {
                    Label(url.host ?? urlStr, systemImage: "globe")
                        .font(.subheadline)
                        .foregroundStyle(.blue)
                }
            }

            // Mini map
            Map(initialPosition: .region(MKCoordinateRegion(
                center: coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)
            ))) {
                Marker(data.name, coordinate: coordinate)
            }
            .frame(height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .allowsHitTesting(false)

            // Open in Maps
            Button {
                showMap = true
            } label: {
                Label("Open in Maps", systemImage: "map")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
        .transition(.asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .opacity
        ))
        .sheet(isPresented: $showMap) {
            MapDetailSheet(
                placeName: data.name,
                latitude: data.latitude,
                longitude: data.longitude
            )
        }
    }
}
