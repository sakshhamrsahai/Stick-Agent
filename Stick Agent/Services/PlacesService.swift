import Foundation
import MapKit

struct PlaceResult: Sendable {
    let name: String
    let phone: String?
    let address: String
    let latitude: Double
    let longitude: Double
    let category: String?
    let url: String?
}

enum PlacesService {
    static func search(query: String, latitude: Double, longitude: Double, radius: Double = 5000, limit: Int = 10) async throws -> [PlaceResult] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
            latitudinalMeters: radius * 2,
            longitudinalMeters: radius * 2
        )

        let search = MKLocalSearch(request: request)
        let response = try await search.start()

        return response.mapItems.prefix(limit).map { (item: MKMapItem) in
            let location = item.location
            let addr = item.address?.fullAddress
                ?? item.addressRepresentations?.fullAddress(includingRegion: false, singleLine: true)
                ?? ""
            return PlaceResult(
                name: item.name ?? "Unknown",
                phone: item.phoneNumber,
                address: addr,
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                category: item.pointOfInterestCategory.map { humanReadableCategory($0) },
                url: item.url?.absoluteString
            )
        }
    }

    private static func humanReadableCategory(_ category: MKPointOfInterestCategory) -> String {
        var name = category.rawValue
        if let range = name.range(of: "MKPOICategory") {
            name = String(name[range.upperBound...])
        }
        return name.replacingOccurrences(
            of: "([a-z])([A-Z])",
            with: "$1 $2",
            options: .regularExpression
        )
    }
}
