# AFTERLANE — Phase 5 Multiplayer Network Foundation

## Overview
Real ENet client/server networking foundation built on Godot 4.4.1's native `ENetConnection` transport.
Default mode remains **SOLO** offline Free Roam with zero open sockets and zero per-frame overhead.

## Architecture
- `res://scripts/multiplayer/network_protocol.gd` — Protocol version (`1`), world version (`afterlane-world-v3.2048`), message IDs, sanitizers.
- `res://scripts/multiplayer/network_config.gd` — Configurable LAN host/port (`127.0.0.1:24565` default), 15 Hz snapshot rate, 110 ms interpolation buffer, server validation bounds.
- `res://scripts/multiplayer/network_vehicle_state.gd` — Fixed 56-byte binary vehicle state record (`57` bytes on wire with message byte).
- `res://scripts/multiplayer/network_session.gd` — Server-assigned sequential player IDs, duplicate-peer protection, real player roster.
- `res://scripts/multiplayer/network_diagnostics.gd` — Real measured ping (RTT), packet loss, snapshot RX/TX Hz, interpolation delay, and disconnect reasons (`—` until measured).
- `res://scripts/multiplayer/network_vehicle_replica.gd` — Visual-only interpolated remote muscle car (no local input, no `DrivableCar` physics, no collision).
- `res://scripts/multiplayer/network_manager.gd` — Client ENet lifecycle, world-version handshake, reconnection backoff, replica pool (independent of sector streaming).
- `res://scripts/server/dedicated_server.gd` & `res://scenes/server/dedicated_server.tscn` — Headless dedicated ENet server.
- `res://scripts/hud/multiplayer_hud.gd` — In-car `MP` drawer (IP/Port/Name, Connect/Disconnect, real player roster, toggleable Diagnostics panel).
- `res://scripts/racing/events/online_race_session_interface.gd` — Future Phase 6 server-authoritative race interface (never trusts client race results).

## Headless Dedicated Server Startup Command
Run from repository root using Godot 4.4.1:

```bash
godot4 --headless --path godot res://scenes/server/dedicated_server.tscn -- \
  --bind=0.0.0.0 \
  --port=24565 \
  --max-clients=4 \
  --snapshot-hz=15
```

For dedicated Linux server export, create a separate Linux export preset with `dedicated_server=true` in Godot Editor and launch the exported binary with the same `-- --bind=0.0.0.0 --port=24565 --max-clients=4` arguments.

## LAN Testing Guide (2–4 Real Android Clients)
1. Start the headless server on a PC connected to the same Wi-Fi router / phone hotspot as the Android devices.
2. Allow **UDP port 24565** inbound through the PC firewall.
3. Note the PC's local LAN IPv4 address (e.g., `192.168.1.42`).
4. Launch AFTERLANE on 2–4 Android devices, tap **MP**, enter the PC's LAN IP and UDP port `24565`, enter unique driver names, and tap **CONNECT**.
5. Verify: distinct `#ID` assignments, live remote car movement across sector boundaries, real ping/loss values, clean despawn on disconnect, and zero ghost duplicates on reconnect.

## Android `export_presets.cfg` Compatibility Requirement
Per Phase 5 preservation rules, `godot/export_presets.cfg` was **NOT modified**. Currently it contains:

```ini
permissions/internet=false
permissions/access_network_state=false
```

Before exporting an Android APK for real LAN/online multiplayer testing, you must explicitly change those two flags to `true`:

```ini
permissions/internet=true
permissions/access_network_state=true
```

## Security & Server Authority Notes
- Client-supplied `player_id` is always overwritten by the server-assigned ID.
- Packets exceeding size caps, malformed headers, wrong protocol/world version, unauthenticated updates before `HELLO`/`WELCOME`, stale sequence numbers, NaN/Inf values, out-of-world coordinates, excessive speeds (`> 38 m/s`), impossible teleports, and packet floods (`> 28 Hz`) are dropped/rejected server-side.
- `MSG_CLIENT_RACE_CLAIM` is explicitly rejected — clients can never submit trusted online race results.
- Inactive peers time out after `6.0 s` and are cleaned up from `NetworkSession` with `MSG_PLAYER_LEFT` broadcast.
