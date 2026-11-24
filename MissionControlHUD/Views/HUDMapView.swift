import SwiftUI
import MapKit

struct HUDMapView: View {
    @EnvironmentObject private var hud: HUDViewModel
    @State private var position: MapCameraPosition = .userLocation(followsHeading: true, fallback: .automatic)

    var body: some View {
        Map(position: $position) {
            UserAnnotation()
            if let route = hud.nav.route {
                MapPolyline(route.polyline)
                    .stroke(Theme.accent, lineWidth: 7)
            }
            if let item = hud.nav.destination {
                Marker(item.name ?? "Destination", coordinate: item.placemark.coordinate)
            }
        }
        .mapStyle(.standard(elevation: .realistic,
                            emphasis: .muted,
                            pointsOfInterest: .excludingAll,
                            showsTraffic: true))
        .allowsHitTesting(false)
    }
}
