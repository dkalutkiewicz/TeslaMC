# Mission Control HUD (iOS)

Primary function: **heads-up display** – big speed, next turn, ETA, mini-map, vehicle health, and service alerts.
Secondary: Maximo work orders, Vault-backed secrets, Ask Bob, watsonx Orchestrate.

## Open and run
1. Unzip, double-click `MissionControlHUD.xcodeproj` (Xcode 16+).
2. Target **MissionControlHUD → Signing & Capabilities** → pick your Team. Change the bundle ID if you like (`com.kalutix.MissionControlHUD`).
3. Run on your iPhone. It starts in **Demo mode** (simulated speed, health, alerts) so you can see the HUD immediately.
   Simulator: *Features → Location → Freeway Drive* for GPS speed (turn Demo mode off).

Requirements: iOS 17+, Swift 5, no third-party packages.

## Using the HUD
- **Mirror HUD** (Settings): flips the display so it reads on the windshield when the phone lies flat on the dash with a reflective film/combiner.
- Tap the speed to toggle **Minimal** mode (speed + next turn + alerts only).
- Text entry is locked above 5 mph unless **Passenger mode** is on. Replies from Bob/Orchestrate are read aloud.
- Navigation: **HUD (Apple Maps)** gives in-app turn-by-turn on the HUD. **Google Maps / Waze** hand off to their apps (no in-HUD guidance).

## Connections (Settings screen)
| Service | What the app does | You provide |
|---|---|---|
| Mission Control | `GET {url}/api/vehicle/health` every 30 s | URL, bearer token |
| Maximo | `POST /maximo/api/os/mxapiwo` (creates `[HUD] …` work orders); lists recent HUD WOs | MAS Manage URL, API key, site, org, asset number |
| Vault | KV v2 read, AppRole login, health check; caches keys in iOS Keychain | URL, mount, path, token or AppRole |
| Bob / Orchestrate | `POST {endpoint}` with `{messages:[{role,content}], stream:false}` | endpoint URL + key |

Vault KV v2 fields read: `maximo_apikey`, `orchestrate_apikey`, `bob_apikey`, `missioncontrol_token`.

### Vehicle health JSON the backend must return
```json
{
  "vehicleName": "My Tesla", "assetNum": "TESLA-MY-001",
  "healthScore": 92, "batteryPercent": 78, "rangeMiles": 248,
  "tirePSI": { "frontLeft": 37, "frontRight": 36.5, "rearLeft": 37, "rearRight": 34 },
  "cabinFilterMilesRemaining": 500, "wiperMilesRemaining": 1200,
  "speedLimitMPH": 70, "isOnline": true
}
```
`vin`, `speedLimitMPH`, `isOnline`, `updatedAt` are optional.

## Alert rules (Core/Models.swift → AlertEngine)
Tire < threshold (default 36 PSI, adjustable) · cabin filter ≤ 1000 mi · wipers ≤ 1500 mi · health score < 70.
Each alert offers **Ask Bob** and **Maximo Work Order** (pre-filled).

## Security notes
- Secrets are stored only in the iOS Keychain. Nothing is hard-coded.
- Don't expose Vault directly to the internet. Prefer a short-lived token/AppRole, or have Mission Control proxy secrets.
- Plain HTTP is allowed only for local-network hosts; use HTTPS (e.g. your Cloudflare tunnel) otherwise.

## File map
```
App/        MissionControlHUDApp.swift
Core/       AppSettings (settings + Keychain), Models (health, alerts, units, demo), HUDViewModel
Services/   LocationService, NavigationService (MapKit + Google/Waze hand-off), MissionControlClient,
            MaximoClient, VaultClient, AssistantClient (Bob/Orchestrate + speech), HTTP
Views/      HUDView (primary), HUDMapView, DestinationSearchView, WorkOrderView, AssistantView, SettingsView, Theme
```

## Known gaps / next steps
- Not compiled by the author (no Xcode in the build environment) – expect to fix small compiler nits on first build.
- Bob and Orchestrate use a generic chat contract; adapt `AssistantClient` to the exact endpoints/auth.
- Speed limit comes from backend telemetry, not MapKit. Off-route re-routing is not implemented.
- No voice input yet (keyboard dictation only); no CarPlay; no background location.
