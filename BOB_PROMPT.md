# Prompt for Bob

Add the iOS app in `MissionControlHUD-iOS/` to the Tesla project and wire its backend:
1. Add `GET /api/vehicle/health` to Mission Control returning the JSON in README.md (bearer-token auth), fed by TeslaPY data and the asset number from Maximo.
2. Add chat proxy routes for Bob and Orchestrate that accept `{messages:[{role,content}]}` and return `{response: "..."}`.
3. Store `maximo_apikey`, `orchestrate_apikey`, `bob_apikey`, `missioncontrol_token` in Vault KV v2 at `secret/missioncontrol/hud`.
4. Don't change the iOS HUD layout. Fix compile errors if any.
