import CoreLocation
import MapKit

@Observable
final class LocationService: NSObject, CLLocationManagerDelegate {
    var latitude: Double = 0
    var longitude: Double = 0
    var address: String = ""
    var authorizationStatus: CLAuthorizationStatus = .notDetermined

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    func requestLocation() {
        manager.requestLocation()
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        let lat = location.coordinate.latitude
        let lng = location.coordinate.longitude

        Task { @MainActor in
            self.latitude = lat
            self.longitude = lng
            await self.reverseGeocode(lat: lat, lng: lng)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error: \(error.localizedDescription)")
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorizationStatus = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                manager.requestLocation()
            }
        }
    }

    private func reverseGeocode(lat: Double, lng: Double) async {
        let location = CLLocation(latitude: lat, longitude: lng)
        guard let request = MKReverseGeocodingRequest(location: location) else { return }

        do {
            let mapItems = try await request.mapItems
            if let item = mapItems.first {
                self.address = item.name ?? ""
            }
        } catch {
            print("Reverse geocode error: \(error)")
        }
    }
}
