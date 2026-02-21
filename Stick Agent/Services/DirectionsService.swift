import Foundation
import MapKit

struct RouteResult: Sendable {
    let distanceMeters: Double
    let etaSeconds: Double
    let polylinePoints: [CoordinatePoint]
}

enum DirectionsService {
    static func getRoute(from origin: CLLocationCoordinate2D, to destination: CLLocationCoordinate2D) async throws -> RouteResult {
        let request = MKDirections.Request()
        request.source = MKMapItem(location: CLLocation(latitude: origin.latitude, longitude: origin.longitude), address: nil)
        request.destination = MKMapItem(location: CLLocation(latitude: destination.latitude, longitude: destination.longitude), address: nil)
        request.transportType = .automobile

        let directions = MKDirections(request: request)
        let response = try await directions.calculate()

        guard let route = response.routes.first else {
            throw DirectionsError.noRoute
        }

        let points = simplifyPolyline(route.polyline, maxPoints: 100)

        return RouteResult(
            distanceMeters: route.distance,
            etaSeconds: route.expectedTravelTime,
            polylinePoints: points
        )
    }

    private static func simplifyPolyline(_ polyline: MKPolyline, maxPoints: Int) -> [CoordinatePoint] {
        let count = polyline.pointCount
        guard count > 0 else { return [] }

        let coords = UnsafeMutablePointer<CLLocationCoordinate2D>.allocate(capacity: count)
        defer { coords.deallocate() }
        polyline.getCoordinates(coords, range: NSRange(location: 0, length: count))

        let step = max(1, count / maxPoints)
        var points: [CoordinatePoint] = []
        for i in stride(from: 0, to: count, by: step) {
            points.append(CoordinatePoint(lat: coords[i].latitude, lng: coords[i].longitude))
        }

        // Always include last point
        if let last = points.last, count > 1 {
            let finalCoord = coords[count - 1]
            if last.lat != finalCoord.latitude || last.lng != finalCoord.longitude {
                points.append(CoordinatePoint(lat: finalCoord.latitude, lng: finalCoord.longitude))
            }
        }

        return points
    }
}

enum DirectionsError: LocalizedError {
    case noRoute

    var errorDescription: String? {
        switch self {
        case .noRoute: "No route found"
        }
    }
}
