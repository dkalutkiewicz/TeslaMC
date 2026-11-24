import MapKit
import UIKit

// MARK: - In-HUD turn-by-turn using MapKit

@MainActor
final class NavigationService: ObservableObject {
    @Published private(set) var route: MKRoute?
    @Published private(set) var destination: MKMapItem?
    @Published private(set) var steps: [MKRoute.Step] = []
    @Published private(set) var stepIndex = 0
    @Published private(set) var distanceToManeuver: CLLocationDistance = 0
    @Published private(set) var remainingMeters: CLLocationDistance = 0
    @Published private(set) var eta: Date?
    @Published private(set) var arrived = false
    @Published var errorMessage: String?

    var isNavigating: Bool { route != nil && !arrived }

    var instruction: String? {
        steps.indices.contains(stepIndex) ? steps[stepIndex].instructions : nil
    }

    func search(_ query: String, near location: CLLocation?) async -> [MKMapItem] {
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = query
        if let l = location {
            req.region = MKCoordinateRegion(center: l.coordinate,
                                            latitudinalMeters: 50_000,
                                            longitudinalMeters: 50_000)
        }
        do {
            return try await MKLocalSearch(request: req).start().mapItems
        } catch {
            errorMessage = error.localizedDescription
            return []
        }
    }

    func start(to item: MKMapItem) async {
        let req = MKDirections.Request()
        req.source = MKMapItem.forCurrentLocation()
        req.destination = item
        req.transportType = .automobile
        req.requestsAlternateRoutes = false
        do {
            let resp = try await MKDirections(request: req).calculate()
            guard let r = resp.routes.first else {
                errorMessage = "No route found"
                return
            }
            route = r
            destination = item
            steps = r.steps.filter { !$0.instructions.isEmpty }
            stepIndex = 0
            arrived = false
            remainingMeters = r.distance
            eta = Date().addingTimeInterval(r.expectedTravelTime)
            distanceToManeuver = steps.first?.distance ?? 0
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func stop() {
        route = nil
        destination = nil
        steps = []
        stepIndex = 0
        arrived = false
        eta = nil
        remainingMeters = 0
        distanceToManeuver = 0
    }

    /// Call on every GPS update.
    func update(with location: CLLocation) {
        guard route != nil, !arrived, !steps.isEmpty else { return }

        var idx = stepIndex
        while idx < steps.count {
            let d = location.distance(from: startPoint(of: steps[idx]))
            if d < 30 {
                if idx == steps.count - 1 {
                    arrived = true
                    stepIndex = idx
                    distanceToManeuver = 0
                    return
                }
                idx += 1
            } else {
                break
            }
        }
        stepIndex = idx

        let d = location.distance(from: startPoint(of: steps[idx]))
        distanceToManeuver = d
        let following = steps[idx...].reduce(0) { $0 + $1.distance }
        remainingMeters = d + following
        if let r = route, r.distance > 0 {
            eta = Date().addingTimeInterval(r.expectedTravelTime * remainingMeters / r.distance)
        }
    }

    private func startPoint(of step: MKRoute.Step) -> CLLocation {
        if step.polyline.pointCount > 0 {
            let c = step.polyline.points()[0].coordinate
            return CLLocation(latitude: c.latitude, longitude: c.longitude)
        }
        if let c = destination?.placemark.coordinate {
            return CLLocation(latitude: c.latitude, longitude: c.longitude)
        }
        return CLLocation(latitude: 0, longitude: 0)
    }
}

// MARK: - Hand-off to Google Maps / Waze

enum ExternalNavigation {
    @MainActor
    static func open(_ provider: NavProvider, to coord: CLLocationCoordinate2D) {
        let lat = coord.latitude, lon = coord.longitude
        let candidates: [String]
        switch provider {
        case .google:
            candidates = [
                "comgooglemaps://?daddr=\(lat),\(lon)&directionsmode=driving",
                "https://www.google.com/maps/dir/?api=1&destination=\(lat),\(lon)&travelmode=driving"
            ]
        case .waze:
            candidates = [
                "waze://?ll=\(lat),\(lon)&navigate=yes",
                "https://waze.com/ul?ll=\(lat),\(lon)&navigate=yes"
            ]
        case .hud:
            return
        }
        for s in candidates {
            if let url = URL(string: s), UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url)
                return
            }
        }
    }
}
