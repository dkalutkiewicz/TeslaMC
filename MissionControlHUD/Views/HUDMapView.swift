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
                    .stroke(Theme.navBlue, lineWidth: 6)
            }
            if let item = hud.nav.destination {
                Marker(item.name ?? "Destination", coordinate: item.placemark.coordinate)
                    .tint(Theme.lime)
            }
        }
        .mapStyle(.standard(elevation: .realistic,
                            emphasis: .muted,
                            pointsOfInterest: .excludingAll,
                            showsTraffic: true))
        .mapControlVisibility(.hidden)
        .allowsHitTesting(false)
    }
}
