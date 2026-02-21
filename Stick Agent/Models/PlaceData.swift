import Foundation

struct PlaceDetailsData: Codable, Sendable {
    let type: String
    let name: String
    let phone: String?
    let address: String
    let latitude: Double
    let longitude: Double
    let category: String?
    let url: String?

    init(name: String, phone: String?, address: String, latitude: Double, longitude: Double, category: String?, url: String?) {
        self.type = "placeDetails"
        self.name = name
        self.phone = phone
        self.address = address
        self.latitude = latitude
        self.longitude = longitude
        self.category = category
        self.url = url
    }
}

struct PlaceListData: Codable, Sendable {
    let type: String
    let query: String
    let places: [PlaceWithRoute]
    let userLatitude: Double
    let userLongitude: Double

    init(query: String, places: [PlaceWithRoute], userLatitude: Double, userLongitude: Double) {
        self.type = "placeList"
        self.query = query
        self.places = places
        self.userLatitude = userLatitude
        self.userLongitude = userLongitude
    }
}

struct PlaceWithRoute: Codable, Sendable, Identifiable {
    let id: String
    let name: String
    let phone: String?
    let address: String
    let latitude: Double
    let longitude: Double
    let category: String?
    let distanceMeters: Double
    let etaSeconds: Double
    let routePolyline: [CoordinatePoint]
}

struct CoordinatePoint: Codable, Sendable {
    let lat: Double
    let lng: Double
}

struct RouteMapData: Codable, Sendable {
    let type: String
    let originLatitude: Double
    let originLongitude: Double
    let destinationLatitude: Double
    let destinationLongitude: Double
    let destinationName: String
    let destinationAddress: String
    let distanceMeters: Double
    let etaSeconds: Double
    let routePolyline: [CoordinatePoint]

    init(originLatitude: Double, originLongitude: Double, destinationLatitude: Double, destinationLongitude: Double, destinationName: String, destinationAddress: String, distanceMeters: Double, etaSeconds: Double, routePolyline: [CoordinatePoint]) {
        self.type = "routeMap"
        self.originLatitude = originLatitude
        self.originLongitude = originLongitude
        self.destinationLatitude = destinationLatitude
        self.destinationLongitude = destinationLongitude
        self.destinationName = destinationName
        self.destinationAddress = destinationAddress
        self.distanceMeters = distanceMeters
        self.etaSeconds = etaSeconds
        self.routePolyline = routePolyline
    }
}
