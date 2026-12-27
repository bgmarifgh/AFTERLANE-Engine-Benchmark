# AFTERLANE — Master Game Design Foundation & Technical Architecture Specification

**Document Status:** Pre-Production Architecture Baseline (v1.0 — Review Required Before Implementation)  
**Target Platform:** Android-first (ARM64, Android 10 / API 29 baseline reference)  
**Budget Constraint:** ₹0 (zero-rupee tooling, build, and initial infrastructure target)  
**Development Workflow:** Phone-only development (AI Studio + GitHub + GitHub Actions)  
**Implementation Status:** **0% — Design Only. No game code, backend, or placeholder systems have been created.**

---

## Status Classification Key

Every requirement, decision, and architectural choice in this document is explicitly tagged:

- **`[CONFIRMED]`** — Non-negotiable requirement established by the project brief.
- **`[PROPOSED]`** — Recommended technical or design implementation pending review/approval.
- **`[UNRESOLVED]`** — Open technical, legal, cost, or profiling question that must be resolved before building the affected system.

---

## 1. Official Game Overview

- **Title:** `AFTERLANE` `[CONFIRMED]`
- **Genre:** Open-world survival sandbox, exploration, and persistent multiplayer `[CONFIRMED]`
- **Platform:** Android-first (touch-first ergonomics, ARM64) `[CONFIRMED]`
- **Connectivity:** Online-first; single persistent shared world (or sharded regional instances representing persistent world states — see Section 12) `[CONFIRMED]` / `[UNRESOLVED]`
- **Setting:** Grounded post-apocalyptic world after societal collapse `[CONFIRMED]`
- **Threat Pillars:** Hostile human factions, other players (open-world PvP), environmental hazards, scarcity, and injury/exposure — **strictly zero zombies, infected, mutants, or supernatural elements** `[CONFIRMED]`
- **Tone & Visual Direction:** Dark, grounded, atmospheric, cinematic realism scaled honestly to mid-range mobile hardware (overcast skies, weathered concrete, rust, fog, directional sunlight, damp foliage) `[CONFIRMED]`
- **Camera:** Live-switchable first-person (FPP) and third-person (TPP) `[CONFIRMED]`
- **Character Archetype:** Classless skill progression driven purely by player actions `[CONFIRMED]`
- **Narrative Model:** Optional, emergent, non-linear storytelling via abandoned landmarks, notes/ledgers, radio snippets, environmental staging, and faction encounters `[CONFIRMED]`
- **Core Constraint Reality Check:** Building a persistent, seamless 3D open-world multiplayer survival game on a **₹0 budget with no PC** imposes hard limits on engine licensing, build automation, visual fidelity, and server hosting. These limits are addressed explicitly in Sections 16–18 and 20 rather than glossed over.

---

## 2. Core Gameplay Loop

### 2.1 Micro Loop (Minutes 1–15) `[PROPOSED]`
1. **Observe & Navigate:** Read terrain, weather, horizon silhouettes, distant smoke/roads, and faction presence.
2. **Gather & Interact:** Pick up loose wood, scrap, stones, cloth, water containers; chop timber; salvage ruined vehicles/crates.
3. **Survive & Manage:** Balance stamina, hunger, thirst, warmth, and minor injuries without micromanagement fatigue.
4. **Risk/Reward Encounter:** Avoid or engage patrolling human faction NPCs or players over high-value loot.

### 2.2 Meso Loop (Sessions: 30–120 Minutes) `[PROPOSED]`
1. **Establish Shelter:** Claim an area, place foundation/walls/door/storage/workbench.
2. **Craft & Maintain:** Process raw resources into tools, repair kits, fuel cans, bandages, weapon upkeep items, and storage upgrades.
3. **Explore & Salvage:** Venture from safe/low-yield zones into industrial ruins and military installations; haul cargo back via backpack or repaired vehicle.
4. **Tend Ecosystem:** Replant saplings around cleared camps; harvest deadwood for dry firewood.

### 2.3 Macro Loop (Days–Weeks) `[PROPOSED]`
1. **Persistent Base Growth:** Harden defenses, organize shared/group permissions, expand storage, build advanced stations.
2. **Vehicle Ownership:** Locate, repair, fuel, stash cargo in, and defend persistent vehicles.
3. **Territory & Politics:** Navigate faction hostility zones, trade/fight with other survivors, contest military/industrial salvage corridors.
4. **Mastery & Legacy:** Advance usage-based skills (carpentry, mechanics, marksmanship, foraging, medicine, stealth) and uncover optional world lore.

---

## 3. World and Biome Design

### 3.1 World Structure & Scale
- **Seamless open world with no loading screens during normal exploration** `[CONFIRMED]`
- **Proposed Initial World Footprint (Alpha/Vertical Slice → Launch):** `[PROPOSED]`
  - **Phase/Vertical Slice Map:** `1 km × 1 km` (4 × 4 streaming sectors of `256 m × 256 m`) to validate streaming, networking, and Redmi Note 7 Pro memory budgets before scaling.
  - **Target Full World (Post-Validation):** `4 km × 4 km` (`16 × 16` sectors of `256 m × 256 m`, total 16 km²). Larger maps (e.g., `8×8 km`) risk excessive traversal tedium without dense content and bloat downloadable asset storage.
- **Sector Streaming Grid:** `256 m × 256 m` terrain/prop chunks with concentric ring loading: `[PROPOSED]`
  - **Ring 0 (Active):** Current + 8 adjacent chunks (`3 × 3`, full collision, active trees/interactables, dynamic shadows).
  - **Ring 1 (Visual Mid-LOD):** Outer 16 chunks (LOD1/LOD2 meshes, simplified static props, no loose physics).
  - **Ring 2 (Horizon HLOD):** Distant terrain heightmap shell + merged landmark silhouettes/impostors.

### 3.2 Biomes & Regions `[CONFIRMED]` / `[PROPOSED]`
| Region / Biome | Environmental Identity | Key Landmarks | Core Resources | Environmental Hazards | Threat Profile |
|---|---|---|---|---|---|
| **Temperate Pine & Birch Forests** | Overcast canopy, dirt trails, fallen logs, shallow streams | Ranger watchtower, logging camp, collapsed cabin | Softwood, hardwood, saplings, berries, game, clean streams | Rain chill, fog disorientation | Low–Medium (lone scavengers) |
| **Abandoned Towns (Suburban/Civic)** | Cracked asphalt, overgrown yards, rusted sedans, civic halls | Post office, clinic, schoolyard, petrol station | Cloth, canned food, medicine, basic scrap, fuel | Collapsed floor zones, glass shards | Medium (opportunistic raiders, PvP) |
| **Industrial Zone (Factories & Rail)** | Concrete depots, corrugated steel, oil tanks, railway spurs | Freight yard, generator plant, warehouse district | Steel scrap, wiring, tires, fuel drums, tool parts | Cold drafts, polluted standing water | Medium–High (organized faction patrols) |
| **Rural Settlements & Farmlands** | Windbreaks, stone walls, irrigation ditches, silos | Barn complexes, tractor depot, grain silo, bridge | Rope, wood, fertilizer/seeds, water wells, vehicle parts | Wind exposure, mud slowdowns | Low–Medium (territorial survivors) |
| **Military Ruins (Restricted Zone)** | Perimeter razor wire, bunkers, radar masts, cratered tarmac | Checkpoint gate, munitions depot, command bunker | High-grade alloys, optics, weapon parts, military rations, armor plates | Barbed wire bleeds, structural hazards | High (heavily armed faction + peak PvP) |

### 3.3 Dynamic Weather & Day/Night Cycle `[CONFIRMED]` / `[PROPOSED]`
- **Day/Night Ratio:** 48 real-world minutes per in-game 24-hour cycle (32 min day/twilight, 16 min night — keeps night atmospheric without forcing unplayable black screens on mobile displays) `[PROPOSED]`.
- **Weather States:** Clear Overcast, Light Rain, Heavy Rain/Storm, Dense Fog, Dry Wind/Dust (all driven deterministically from **server UTC seed/schedule** so all clients share identical lighting, visibility, and rain state) `[PROPOSED]`.
- **Gameplay Coupling:** Rain increases wetness (cold exposure) and dampens footsteps; heavy fog reduces NPC detection distance and visual PvP sightlines; wind dries surface wood/soil and influences ambient audio.

### 3.4 Resource Distribution & Exploration Rewards `[CONFIRMED]` / `[PROPOSED]`
- Biome-weighted loot tables with **server-side respawn timers** that check player proximity (loot does not visibly pop in while a player stands in the room).
- Optional lore clues (taped manifests, painted lane markers, abandoned camp journals) placed near landmarks to reward curiosity rather than glowing quest waypoints.
- `[UNRESOLVED]` Exact world seed / hand-authored heightmap workflow (phone-only constraint makes procedural biome + modular prefab placement far more feasible than sculpting 16 km² in a desktop editor — see Section 18 & 20).

---

## 4. Player Systems

### 4.1 Dual Camera System `[CONFIRMED]` / `[PROPOSED]`
- **Live toggle between First-Person (FPP) and Third-Person (TPP)** via dedicated HUD button (`48dp+` touch target).
- **FPP:** Eye-height socket, weapon/tool viewmodel or unified true-first-person body rig (unified rig `[UNRESOLVED]` — separate viewmodel is cheaper and cleaner for mobile animation clipping).
- **TPP:** Over-the-shoulder spring-arm camera with **sphere-cast wall collision** to prevent seeing through base walls/interiors (critical anti-exploit rule for PvP).
- **PvP Fairness Rule:** `[PROPOSED]` Camera corner-peeking mitigation via **server visibility culling** or restricted TPP shoulder offset — `[UNRESOLVED]` exact competitive balance policy.

### 4.2 Locomotion & Verbs `[CONFIRMED]` / `[PROPOSED]`
| State | Movement Mechanics | Stamina / Noise Impact | Animation Priority |
|---|---|---|---|
| **Walk** | Default analog joystick deflection (`0.15–0.75`) | Zero drain, low noise | Base Locomotion |
| **Run (Jog)** | Full stick deflection (`> 0.75`) | Minimal drain, medium noise | Base Locomotion |
| **Sprint** | Sprint toggle / outer stick latch | Moderate drain, high noise | Base + Upper Override |
| **Crouch** | Toggle; lowers capsule height + hitbox | Slight speed cut, very quiet | Stance Layer |
| **Jump** | Context button; coyote time (`0.12s`), input buffer | Flat stamina cost | Airborne Layer |
| **Climb / Vault** | Low-wall vault (`≤ 1.3 m`) & ladders (full freeform climbing deferred) | Moderate stamina cost | Root/Motion Priority |
| **Swim** | Deep-water volume trigger (`depth > 1.2 m`); surface tread + dive deferred | Steady stamina drain; cold penalty | Swim Layer |

- **Animation Priority Stack:** `Death/Incapacitated > Hit Reaction/Stagger > Vehicle Seat > Vault/Ladder > Swimming > Item Action (Use/Reload/Chop) > Base Locomotion` `[PROPOSED]`.
- **Upper/Lower Body Blend:** Allows eating, drinking, bandaging, aiming, or flashlight toggling while walking/crouching.

### 4.3 Mobile-Friendly Controls `[CONFIRMED]` / `[PROPOSED]`
- Floating or fixed **left thumbstick** with optional auto-sprint latch.
- Right-side camera drag zone (sensitivity slider + gyroscope aim option `[PROPOSED]`).
- Context-sensitive radial/slot action cluster: `Interact/Pick Up`, `Primary Use/Fire`, `Aim (ADS)`, `Jump/Vault`, `Crouch`, `Camera Toggle`, `Quick Slots (1–4)`, `Photo Mode`.
- Customizable HUD layout (position/opacity/scale saved locally) for varied phone aspect ratios and thumb sizes.
- All interactive controls maintain `≥ 48dp` minimum hit targets.

---

## 5. Interaction and Physics

### 5.1 Loose Object Interaction `[CONFIRMED]` / `[PROPOSED]`
Every practical loose world resource (logs, branches, stones, scrap plates, jerrycans, crates, tools) uses a **unified `InteractableProp` component** with mass tier (`Light`, `Medium`, `Heavy`).

- **Supported Actions:**
  - **Pick Up (Pocket):** Instant transfer into inventory if within weight/slot capacity (for `Light` items).
  - **Carry (Physical Hold):** Attach to front carry socket (`Light`–`Heavy`; `Heavy` logs/jerrycans reduce move speed, disable sprinting, and hide weapon).
  - **Drop:** Release gently with low forward velocity and settle on terrain.
  - **Throw:** Chargeable impulse throw scaled inversely by object mass (distracting NPCs, tossing branches/stones over fences, dropping gear to an ally).

### 5.2 Scalable Mobile Physics Architecture `[CONFIRMED]` / `[PROPOSED]`
To avoid melting a 4-core / 5.5 GB device:
- **Hard Active Dynamic Rigid-Body Cap:** Maximum **`24` active awake rigid bodies** on client at once (server tracks sleeping/settled coordinates, not continuous 60 Hz tumbling for every stick on the map) `[PROPOSED]`.
- **Sleep-on-Settle & Kinematic Demotion:** Any dropped/thrown item whose linear/angular velocity falls below threshold for `1.5 s` switches immediately to `STATIC/SLEEPING` collider + compact transform record.
- **Distance Hysteresis:** Objects `> 35 m` away are strictly static non-simulated meshes/impostors until touched or within explosion/vehicle impact radius.
- **Network Authority Model:** Throw/drop initiation is **client-predicted locally** for responsiveness, while **final resting position & pickup ownership** are validated/settled by the authoritative server (preventing item duplication and flying-prop griefing).
- **Pooling:** Dedicated object pools for branches, stones, wood chips, shell casings, dust decals, and pickup proxies.

---

## 6. Tree and Vegetation Ecosystem

### 6.1 Persistent Lifecycle State Machine `[CONFIRMED]`
`Sapling` → `Growing` → `Mature` → `Aging` → `Dead` (stands until chopped down)

### 6.2 Timestamp-Calculated Architecture (Zero Continuous Simulation) `[CONFIRMED]` / `[PROPOSED]`
Instead of ticking thousands of trees every frame, every planted or dynamic tree stores a minimal persistent record on the server:

```text
TreeRecord {
  tree_id: uint64 (or chunk-local index + seed)
  chunk_id: int32
  species_id: uint8        // e.g., Pine, Birch, Oak
  pos_q: int16[3]          // quantized position within 256m chunk
  planted_at_utc: int64    // server epoch seconds
  health_hp: uint16        // current chop damage remaining
  hydration_mod: int8      // seasonal/biome growth multiplier
  state_override: uint8    // 0=normal, 1=stump/cleared, 2=sapling, 3=dead_standing
  last_damaged_utc: int64
}
```

- **Pure Function Stage Evaluation:** Whenever a sector streams in, the client and server compute `stage = evaluateStage(now_utc - planted_at_utc, species_profile, biome_climate)` deterministically.
- **Proposed Default Durations (Configurable Balancing Constants):** `[PROPOSED]`
  - `Sapling → Growing`: 2 real-world hours
  - `Growing → Mature`: 10 real-world hours
  - `Mature → Aging`: 7 real-world days
  - `Aging → Dead`: 14 real-world days
  - `Dead`: Persists indefinitely as standing dry timber until felled (higher dry-wood yield, lower green-sapling drop rate).
- **Seasonal & Moisture Effects:** `[PROPOSED]` Global server calendar drives subtle leaf color tint/alpha shader parameters (deciduous trees lose canopy in winter/dry season via shader/LOD swap — zero extra mesh copies needed for bare vs leafy states on low tiers).
- **Harvesting & Replanting:**
  - Chopping deals server-validated damage per swing based on tool tier; **partial damage persists** if interrupted.
  - Felling spawns pooled **physical log & branch pickups** on the slope normal (not vanishing straight into pocket).
  - Players can harvest **stumps** for minor roots/bark or clear building space, and **plant saplings** in valid soil biomes (rejecting asphalt/concrete/inside bases).
- **Delta Compression Optimization:** Unmodified natural forest trees are **deterministically generated from a world seed**; the server database **only stores deltas** (felled trees, damaged trees, player-planted saplings). This reduces DB size by >95%. `[PROPOSED]`

---

## 7. Survival Mechanics

Design mandate: **Meaningful tension without tedious busywork.** `[CONFIRMED]`

| Metric | Range | Normal Drain Rate `[PROPOSED]` | Low/Critical Effect | Recovery |
|---|---|---|---|---|
| **Health** | `0–100` | Zero (only drains from trauma, bleeding, starvation, dehydration, hypothermia) | Vignette, slowed sprint, limp audio, death at 0 | Bandages, meds, rest when fed/hydrated |
| **Stamina** | `0–100` | Sprint, jump, vault, melee, carry heavy objects | Blocks sprint/heavy swings briefly | Rapid regen when walking/standing (capped if exhausted/injured) |
| **Hunger** | `0–100` | ~100 → 0 over **90–120 real minutes** of active play (slower when resting) | `<25%`: reduced stamina regen; `0%`: slow HP tick | Cooked meat, rations, berries, preserved food |
| **Thirst** | `0–100` | ~100 → 0 over **60–80 real minutes** (faster in heat/sprint) | `<25%`: blurred periphery/max stamina cap; `0%`: moderate HP tick | Boiled/clean water, bottled drinks, rain catchers |
| **Temperature** | `34°C–40°C` target band | Driven by biome, time of night, rain wetness, wind, shelter roof, campfire | Cold: shivering/energy burn; Overheat: faster thirst | Clothing insulation, indoors shelter, fire |
| **Injuries** | Discrete statuses | `Bleeding` (sharp weapons/barbed wire), `Fracture/Sprain` (hard fall), `Infection` (untreated dirty wound) | Bleed ticks HP; Fracture limits sprint/jump; Infection drains stamina cap | Rag/bandage, splint, antiseptic/antibiotics |

- **Anti-Tedium Guardrails:** `[PROPOSED]`
  - Eating/drinking takes `2–4 s` max (no 20-second unskippable animations).
  - Hunger/thirst pause or drastically throttle down while **offline/logged out**.
  - Early-warning diegetic cues (stomach growl, shivering breath vapor, muddy edge tint) replace constant noisy pop-up banners.
  - **Wetness** dries naturally outdoors in wind/sun or quickly near fire — no mandatory stripping minigames.

---

## 8. Crafting and Progression

### 8.1 Crafting Tiers & Stations `[CONFIRMED]` / `[PROPOSED]`
1. **Pocket / Hand Crafting:** Basic cordage, wooden club, crude bandage, campfire kit, sapling bundle, stone hatchet.
2. **Workbench (Tier 1):** Iron hatchet/pick, bow/arrows, repair patches, storage crates, wooden door locks, simple splints.
3. **Forge / Metal Bench (Tier 2):** Scrap metal refining, nails/bolts, reinforced armor plates, vehicle chassis patches, tool heads.
4. **Chemistry / Medical Table (Tier 2):** Clean water purification tabs, antiseptics, basic fuel stabilization, flares.
5. **Gunsmith / Precision Bench (Tier 3):** Weapon cleaning/maintenance, firearm part assembly, optic mounting, ammunition reloading.

### 8.2 Weapon & Tool Maintenance `[CONFIRMED]` / `[PROPOSED]`
- Durability (`0–100%`) degrades gradually with use (and faster in heavy rain/mud if exposed).
- Weapons below `30%` durability have minor jam/spread penalties; `0%` disables firing until field-cleaned or bench-repaired (never silently deletes rare weapons!).
- Repair kits consume appropriate materials (scrap, cloth/oil, duct tape) — restoring `80–100%` condition depending on player's maintenance skill.

### 8.3 Classless Skill Progression `[CONFIRMED]` / `[PROPOSED]`
No fixed classes, no character-select locks. Six fluid **Use-Based Skills** (`Lv 1–20` cap to prevent extreme power gaps against new players):
- **Forestry & Foraging:** Faster chopping, slightly better yield/sapling recovery.
- **Carpentry & Masonry:** Slight reduction in structure repair cost, faster placement/upgrade speed.
- **Mechanics:** More efficient vehicle repairs, slightly better fuel economy.
- **Marksmanship:** Mild sway/reload improvement (keeps PvP aiming primarily skill-based).
- **Medicine:** Faster bandaging, stronger healing efficacy.
- **Stealth & Endurance:** Quieter crouch footsteps, minor sprint efficiency.

- `[UNRESOLVED]` Exact death penalty for skill XP (proposal: **zero skill XP loss on death** to respect player time; equipment loss carries the risk).

---

## 9. Combat and Factions

### 9.1 Human Factions (Zero Supernatural Enemies) `[CONFIRMED]` / `[PROPOSED]`
| Faction | Archetype | Territory | Equipment Profile | AI Behavior |
|---|---|---|---|---|
| **Road Scavengers** | Desperate loose raiders | Roads, outskirts, rural barns | Melee pipes, makeshift pistols, light jackets | Ambush, flee when badly wounded, loot dropped gear |
| **Foundry Syndicate** | Organized industrial militia | Factories, rail yards, depots | Shotguns, rifles, riveted armor, headlamps | Patrol loops, callouts, take cover, reinforce alarms |
| **Iron Remnant** | Disciplined ex-military holdouts | Military ruins, bunkers, checkpoints | Assault rifles, plate carriers, radios, floodlights | Squad flanking, sector lockdown, high accuracy at range |
| **Independent Traders / Neutrals** | Scattered enclave NPCs `[PROPOSED]` | Neutral outposts / crossroads | Light sidearms, backpacks | Non-hostile unless provoked; basic barter/repair hooks `[UNRESOLVED]` |

### 9.2 Open-World PvP & Loot Loss Rules `[CONFIRMED]` / `[PROPOSED]`
- **PvP Allowed Anywhere in the Open World** `[CONFIRMED]`.
- **Anti-Grief / Spawn Protection:** Randomized safe-distance respawn nodes away from recent killers and enemy bases; brief spawn invulnerability while loading in (cancels immediately on movement/attack).
- **Loot Loss on Death:** `[PROPOSED]`
  - Backpack contents, carried item, equipped weapons/armor drop inside a **physical corpse/bag container** persisted on the server for `30 min` (accessible to killer or returning player).
  - Basic starter clothing / empty hands remain on respawn.
  - `[UNRESOLVED]` Whether a small **secure pouch** (e.g., 1–2 tiny slots for keys/lore) exists or full-drop hardcore rules apply.

### 9.3 NPC AI & Distance-Based Simulation `[CONFIRMED]` / `[PROPOSED]`
- **Server-side AI only** (never trust client-reported NPC damage/positions).
- **3-Tier Simulation Budget:**
  - `< 60 m` from any player: Full NavMesh pathing, vision cone + hearing checks, cover tactical state machine (`5 Hz` decision tick, `10 Hz` movement).
  - `60–150 m`: Simplified waypoint patrol, low-frequency tick (`1 Hz`), no cover queries.
  - `> 150 m` or zero players in sector: **Dormant/Virtual** — represented only as patrol timer & squad count in memory.

### 9.4 Server-Authoritative Combat & Anti-Cheat `[CONFIRMED]` / `[PROPOSED]`
- **Hit Registration:** Client sends `{action_seq, weapon_id, client_timestamp, muzzle_origin, aim_dir}`. Server performs **lag-compensated raycast/rewind** (clamped to `≤ 250 ms` max rewind) against authoritative capsule history.
- **Fire-Rate & Ammo Validation:** Server verifies ammo count, magazine reload state, weapon cooldown, and recoil envelope.
- **Movement Sanity Checks:** Server caps max horizontal speed per state (walk/sprint/crouch/vehicle), rejects impossible teleports/no-clip through locked walls, and checks line-of-sight before allowing container looting.
- **Damage Model:** Hit zones (Head, Torso, Limbs) with armor mitigation values computed solely on server.

---

## 10. Vehicles

### 10.1 Core Vehicle Features `[CONFIRMED]` / `[PROPOSED]`
- **Initial Vehicle Roster (MVP → Expansion):**
  1. Utility Pickup Truck (4 seats + cargo bed storage — best balanced survival vehicle).
  2. Trail Dirtbike / Enduro (1–2 seats, nimble, low fuel burn, minimal storage).
  3. Armored/Panel Van (slow, high cargo capacity, heavy fuel burn) — *Phase 7+ expansion*.
- **Subsystems:**
  - **Fuel:** Stored per vehicle (`0–100%`), burns based on throttle, load weight, and engine wear; refueled manually using carried **jerrycans**.
  - **Part Damage:** Separate durability pools for `Engine`, `Chassis/Body`, `Tires (each)`, and `Battery` (`[PROPOSED]` — or unified Engine + Tires + Chassis for MVP simplicity).
  - **Repairs:** Require tools (wrench/welding) + scrap/rubber parts while standing near the hood/wheel.
  - **Persistent Storage:** Trunk/bed inventory persisted independently in database alongside vehicle state.
  - **Persistent Ownership & Location:** Vehicles remain **in-world where parked** when owner logs out (lockable doors/ignition `[PROPOSED]`; breakable by raiders or key-shared with squadmates `[UNRESOLVED]`).

### 10.2 Multiplayer Vehicle Synchronization `[PROPOSED]`
- **Server-authoritative vehicle physics** at `20 Hz` (simplified raycast suspension model — NOT heavy wheel-mesh RigidBody stacks).
- **Driver-side prediction** with server state reconciliation (position, velocity, steering angle, RPM) to keep steering responsive over 80–150 ms mobile latency.
- **Passenger interpolation** using snapshot buffers (`~100 ms` render delay) plus seat-attach transforms so passengers don't jitter inside the cabin.
- **Anti-Exploit:** Vehicle damage ramming speed checks; driver cannot exit into solid wall geometry; vehicles entering deep water stall engines safely rather than flying.

---

## 11. Persistent Construction

### 11.1 Core Persistence Rules `[CONFIRMED]`
- Structures **persist across player logouts**.
- Structures retain **ownership, access permissions** (Owner, Squad/Co-op Allowlist, Door PIN/Key).
- Structures retain **exact structural damage (HP)** and **repair state**.
- Containers/workbenches retain **all stored item stacks and durability metadata**.
- **No automatic inactivity deletion** `[CONFIRMED]` — structures remain indefinitely unless physically destroyed by players/factions/environmental decay opted into by players (note: **explicitly NOT** auto-wiped for inactivity).

### 11.2 Modular Snap-Grid Building `[PROPOSED]`
- Snap-grid unit: **`3 m × 3 m`** foundation tile, `3 m` wall height.
- Building Tiers:
  - **Tier 0 — Camp/Temporary:** Tarp lean-to, campfire, sleeping bag/spawn cot, wooden crate.
  - **Tier 1 — Wood Frame:** Foundation, wall, doorway, window, roof/ceiling, ramp/stairs, locked wooden door, shutters.
  - **Tier 2 — Reinforced Scrap/Metal:** Upgraded sheet-metal/concrete walls, barricades, iron doors, watch platforms, fenced perimeter gates.
- **Placement Validation (Server-Side):** Terrain slope limit, no overlap with protected landmark/road volumes, no collision with players/vehicles/trees (trees inside footprint must be felled first), structural stability check (`connected to foundation`, max vertical height cap e.g., 4 stories to bound draw calls and grief towers).

### 11.3 Storage & Scaling Impact of "No Auto-Deletion" `[UNRESOLVED]`
Because structures never auto-delete due to inactivity, **long-term database and client draw-call growth is a major operational risk** on a ₹0 budget:
- **Database Strategy:** Store bases compactly (`18–24 bytes` per piece + JSON/normalized inventory rows for containers only).
- **Client Rendering Strategy:** Merge static neighboring building pieces per chunk into batched meshes/MultiMesh groups when unchanged; stream bases only in Ring 0/Ring 1.
- `[UNRESOLVED]` Policy needed for **spam foundations / abandoned starter shacks blocking key roads or resource spawns** (e.g., strict no-build exclusion buffers around POIs/roads + player-raidable destructibility + maximum piece count per account rather than inactivity deletion).

---

## 12. Multiplayer Design

### 12.1 Connectivity & Topology `[CONFIRMED]` / `[PROPOSED]`
- **Online-First Requirement:** No offline multiplayer mode; clients must authenticate and connect to a live authoritative server session to play in the shared world `[CONFIRMED]`.
- **Single Persistent World vs. Sharded Worlds:** `[UNRESOLVED]`
  - A single global map with hundreds of concurrent players cannot run on ₹0 hardware.
  - **Recommended Pragmatic Target:** `[PROPOSED]` Start with **1 persistent regional shard** capped at **20–32 concurrent players** on initial free/low-tier server (sufficient for tension, base persistence, PvP, and testing), designed with clean `world_shard_id` partitioning so extra shards can be added later if funding grows.

### 12.2 Network Interest Management (AOI) `[CONFIRMED]` / `[PROPOSED]`
Every player client only receives dynamic state updates inside their **Area of Interest (AOI)** grid:
- **Spatial Hash Grid:** Cell size `64 m × 64 m` on server.
- **Update Tiers:**
  - **0–40 m (Near):** Players `15–20 Hz`, vehicles `20 Hz`, active NPCs `10 Hz`, carried/thrown props `10 Hz`.
  - **40–120 m (Mid):** Players `5–8 Hz`, vehicles `8 Hz`, NPCs `2–4 Hz`.
  - **120–250 m (Far):** Players/vehicles `1–2 Hz` silhouette sync; structures/trees pushed on delta/chunk enter only.
  - **> 250 m:** Culled from live network packets (world delta fetched when entering chunk).
- **Protocol:** UDP-based reliable/unreliable channels (e.g., ENet / WebRTC DataChannel / LiteNetLib):
  - **Unreliable Sequenced:** Transform updates, animations, vehicle telemetry, ambient state.
  - **Reliable Ordered:** Inventory transfers, crafting, building placement, damage/death events, tree felling, auth, chat/pings.

### 12.3 Core Multiplayer Edge Cases `[PROPOSED]`
- **Combat Logging Protection:** Disconnecting abruptly keeps character body in world for `15 s` vulnerable to damage/looting.
- **Atomic Transactions:** Storage transfers, crafting, pickups, and corpse looting execute atomically on server (prevents duplication glitches when two players tap simultaneously).
- **Reconnection Grace:** Mobile cellular switches (Wi-Fi ↔ 4G/5G) support seamless session token resume within `30 s` without kicking players back to main menu.

---

## 13. Photo Mode

### 13.1 Exact Functional Requirements `[CONFIRMED]`
- **Hides ALL Gameplay HUD:** Health, stamina, hunger, thirst, temperature, injuries, minimap/compass, inventory/hotbar, crosshair, interaction prompts, notifications, faction markers, quest/lore markers, and player-nameplate overlays `[CONFIRMED]`.
- **Camera Controls:** Free movement (tethered orbit/dolly within safe radius, e.g., `6–10 m` around player so it cannot scout far-away enemy bases through walls!), pan/tilt, zoom, and adjustable FOV (`30°–95°`) `[CONFIRMED]` / `[PROPOSED]`.
- **Visual Controls:**
  - Optional Depth of Field (DOF) — blur strength + focus distance (disabled/simplified on Low quality tier if GPU cost spikes).
  - Exposure compensation (`-2.0` to `+2.0 EV`).
  - Grounded atmospheric color filter presets (e.g., *Natural*, *Bleak Overcast*, *Warm Dusk*, *Monochrome Film*, *Cold Mist*) + intensity slider.
  - Optional subtle vignette / grain toggle.
- **Character Visibility:** Player character **remains visible in third-person mode** (switching into Photo Mode automatically transitions FPP camera back out to a TPP orbit around the character) `[CONFIRMED]`.
- **World State:** **NEVER pauses the shared multiplayer world.** Time, weather, NPCs, other players, vehicles, and combat continue live `[CONFIRMED]`.
  - **Safety UX:** `[PROPOSED]` On taking lethal damage or significant hit while in Photo Mode, **immediately exit Photo Mode** and restore full HUD + vignette so players aren't killed blindly while framing a shot.
  - **Anti-Exploit:** Camera raycast strictly collides with solid walls/terrain/locked base exteriors so Photo Mode cannot peek inside enemy bases or through hills.
- **Capture Output:** Save PNG/JPEG cleanly to Android gallery using **zero-permission MediaStore insertion** (Google Play compliant — no legacy storage permissions required).

---

## 14. Resource Download Architecture (DLC / CDN)

### 14.1 Core Principles `[CONFIRMED]`
- **Thin Initial APK:** APK/AAB contains only the engine runtime, core UI/auth, minimal bootstrapper scene, audio basics, and patcher logic (target **`< 80–120 MB`** download) `[PROPOSED]`.
- **Post-Install Streaming Bundles:** Biomes, high-res textures, detailed meshes, vehicles, interiors, and audio banks download dynamically after install.
- **Explicit Online Disclaimer:** Downloaded assets are **cached locally purely to save bandwidth and load times**. The UI must never imply that asset caching enables offline multiplayer `[CONFIRMED]`.

### 14.2 Manifest & Bundle Specification `[PROPOSED]`
```json
{
  "manifest_version": 1,
  "min_client_version": "0.1.0",
  "target_client_version": "0.1.0",
  "engine_format": "godot_4_pck_zstd",
  "texture_tier": "astc_mid",
  "created_utc": "2027-01-15T00:00:00Z",
  "bundles": [
    {
      "id": "core_shared_v1",
      "required": true,
      "version": 1,
      "url": "https://cdn.example.invalid/bundles/v1/core_shared_v1.pck.zst",
      "compressed_bytes": 42100480,
      "uncompressed_bytes": 68912000,
      "sha256": "<64-hex-chars>",
      "delta_from": null
    }
  ]
}
```

### 14.3 Delivery Pipeline Features `[CONFIRMED]` / `[PROPOSED]`
- **Versioned Manifests:** Signed manifest (`Ed25519` public key embedded in APK) prevents tampered bundle injection.
- **Integrity Verification:** SHA-256 hash verified **on-device after download and before mounting**; corrupted files are purged and re-fetched.
- **Compression:** `Zstd` (fast mobile decompression, small archive footprint) or pre-compressed GPU texture blocks (`ASTC` / `ETC2`).
- **Resumable Downloads:** HTTP `Range: bytes=<offset>-` requests writing to `.part` temp files; resumes cleanly across app backgrounding or dropped mobile connections.
- **Differential / Incremental Updates:** Only bundles whose `sha256` differs from the local index are downloaded. Optional binary delta patches (`bsdiff`/`zstd --patch-from`) for large updates (> 50 MB) `[PROPOSED]`.
- **Compatibility Checks:** Reject mounting packs built for incompatible client/engine major versions; verify **free disk space** (`uncompressed + 25% scratch buffer`) before starting.
- **Storage Management UI:** In-app settings panel showing total cache size, optional High-Res Texture pack toggle, *Verify Files*, and *Clear Non-Essential Cache*.

---

## 15. Technical Architecture

### 15.1 Separation of Concerns (CRITICAL) `[CONFIRMED]`
**Supabase alone MUST NOT act as a high-frequency authoritative multiplayer game server.** Postgres/Realtime WebSockets are designed for CRUD, auth, and low-frequency pub/sub — NOT 20 Hz physics, raycast lag compensation, or vehicle simulation.

```text
+-------------------------------------------------------------------+
|                   ANDROID GAME CLIENT (ARM64)                     |
|  Godot 4.x Engine (GL Compatibility / ES 3.0) + Mobile Touch UI   |
|  + Local Asset Cache (Zstd .pck + SHA-256) + Encrypted Token      |
+-----------+-------------------------+-------------------+---------+
            | HTTPS (REST/JSON)       | UDP / ENet (20Hz) | HTTPS Range
            v                         v                   v
+-----------------------+  +------------------------+  +------------+
|  AUTH & ACCOUNT SVC   |  | AUTHORITATIVE GAME SRV |  |  CDN / OBJ |
|  (Supabase Auth +     |  | (Headless Dedicated    |  |  STORAGE   |
|   Postgres API)       |  |  Server Process)       |  |  (Bundles  |
|  - Player accounts    |  |  - World simulation    |  |   + signed |
|  - Email/Google JWT   |  |  - AOI interest grid   |  |   manifest)|
|  - Telemetry/Reports  |  |  - Combat/hit rewind   |  +------------+
|  - Crash/ban records  |  |  - NPC AI & Weather    |
+-----------+-----------+  |  - Vehicle physics     |
            |              |  - Tree delta eval     |
            |              |  - Building validation |
            |              +-----------+------------+
            |                          | Internal Pool (SQL / REST)
            v                          v
+-------------------------------------------------------------------+
|              PERSISTENT WORLD DATABASE (PostgreSQL)               |
|  Tables: accounts, characters, inventory_items, containers,       |
|  structures, structure_permissions, tree_deltas, vehicles,        |
|  world_clock, factions_state, ban_audit_log                       |
+-------------------------------------------------------------------+
```

### 15.2 Component Responsibilities
| Subsystem | Technology Candidate `[PROPOSED]` | Responsibility |
|---|---|---|
| **Game Client** | Godot 4.x (GDScript + optional GDExtension C++) | 3D rendering, streaming, input, UI, prediction, Photo Mode, pack mounting |
| **Game Networking** | ENet (built-in Godot High-Level/Low-Level) over UDP | Low-latency snapshot sync, reliable RPCs, packet compression |
| **Authoritative Server** | Headless Godot 4 Linux binary (shares world/collision math with client) | 20 Hz tick, physics, vehicles, combat rewind, AOI, tree timestamps |
| **Auth & Accounts** | Supabase Auth (or Firebase Auth) | Sign-in, JWT issuance, password reset, account bans |
| **Persistent Storage** | PostgreSQL (Supabase Free or co-hosted SQLite/Postgres on server VM) | Asynchronous dirty-write persistence every 5–15 s + immediate flush on logout/critical trade/death |
| **Asset Delivery CDN** | Backblaze B2 + Cloudflare / Cloudflare R2 / GitHub Releases (see Section 17) | Versioned `.pck` bundles, signed manifest, resumable HTTP Range |
| **Anti-Cheat** | Server authority + rate/speed sanity + HMAC-signed manifests + server replay logs | Zero kernel anticheat (impossible on Android/₹0); rely on authoritative server state |
| **Analytics & Crash Reporting** | Self-hosted lightweight HTTP log sink or Firebase Crashlytics (free tier) `[UNRESOLVED]` | Fatal crashes, FPS percentiles, network RTT, OOM breadcrumbs |

### 15.3 Note on Current AI Studio Workspace
The current workspace template is a **native Android Kotlin / Jetpack Compose Gradle project** (`com.example`). It is **not** a 3D game engine environment and cannot compile Unity or Godot 3D scenes natively inside this template.
- `[UNRESOLVED]` Decide whether:
  1. This Android Kotlin repo serves as the **Launcher / Resource Downloader / Account & Companion Shell** (launching or embedding the exported engine), **OR**
  2. Game client development moves directly into a **Godot 4 GitHub repository** built via **GitHub Actions**, using AI Studio solely for design specs, GDScript/shader/C# code authoring, CI YAML, backend services, and UI assets.
  - *Recommendation:* **Option 2** is cleaner, smaller, and avoids dual-runtime maintenance hell on a phone.

---

## 16. Mobile Performance Strategy

### 16.1 Target Device Reference (Redmi Note 7 Pro — Android 10)
- **Reported Spec in Brief:** Android 10, ARM64, 4 CPU core budget, ~5.5 GB usable RAM, **Target: 30 FPS (subject to real profiling)** `[CONFIRMED]`.
- **Actual Hardware Note (for accurate GPU profiling):** Snapdragon 675 SoC (octa-core: 2× Kryo 460 Gold + 6× Kryo 460 Silver), **Adreno 612 GPU**, 6 GB physical RAM (~5.5 GB OS-reported). We honor the brief's **strict 4-core active thread budget** to leave thermal/OS headroom.
- **CRITICAL Android 10 Driver Finding:** Stock Android 10 Adreno 612 Vulkan drivers (`libvulkan_adreno.so`) have documented instability with Godot 4's `mobile` (Vulkan) renderer (`VK_ERROR_DEVICE_LOST`, black screens, shader failures). Therefore, **OpenGL ES 3.0 (`gl_compatibility`) is the mandatory baseline renderer** for Tier 1 compatibility `[PROPOSED]`.

### 16.2 Explicit Quality Tiers (Honest Scaling — No "Photorealism Everywhere" Promise)
| Setting | **Low / Baseline (Redmi Note 7 Pro Target — 30 FPS)** | **Medium (Mid-Range Android 11+)** | **High (Flagship / Modern SoC)** |
|---|---|---|---|
| **Renderer** | OpenGL ES 3.0 (`gl_compatibility`) | ES 3.0 (or Vulkan opt-in) | Vulkan Mobile (once validated) |
| **Render Scale** | `0.70–0.75×` (dynamic res floor `0.60×`) | `0.85×` | `1.0×` native |
| **Frame Cap** | `30 FPS` (`33.3 ms` budget) | `30–45 FPS` | `60 FPS` |
| **Shadow Maps** | 1 directional cascade (`1024 px`), static bake where possible, no point shadows | 2 cascades (`1024 px`) | 2–3 cascades (`2048 px`) |
| **Draw Distance / Fog** | `160 m` geometry, dense atmospheric fog mask | `280 m` geometry | `450 m` geometry |
| **LOD Bias & Vegetation** | Aggressive LOD1/2, billboarding trees `> 45 m`, minimal grass cards | Moderate grass & sway | Full foliage density |
| **Post-FX** | Tonemapping + Fog + optional simple color grading (DOF **Photo Mode only**) | + Subtle bloom | + Bloom + screen-space effects |
| **Texture Cap** | Max `512–1024 px` albedo/normal (`ETC2` / `ASTC 6x6`) | `1024 px` (`ASTC 4x4`) | `1024–2048 px` (`ASTC 4x4`) |

### 16.3 Frame, Memory & Asset Budgets (Tier 1 Baseline — 30 FPS) `[PROPOSED]`
- **Frame Time Budget (`33.3 ms`):** CPU Game/Scripts `≤ 7 ms` · Physics `≤ 4 ms` · Draw Prep/Cull `≤ 6 ms` · GPU Render `≤ 13 ms` · Audio/Net/Safety Margin `≥ 3 ms`.
- **Peak App Memory (RSS):** Hard cap **`≤ 2.0–2.2 GB`** (MIUI kills aggressive background/high-RAM apps aggressively on 5.5 GB devices).
  - Engine/Runtime + UI: `~250 MB`
  - Loaded Terrain + Streaming Chunks (Ring 0+1): `~450 MB`
  - VRAM Textures (Compressed ASTC/ETC2): `~450 MB`
  - Meshes, Colliders, Audio Banks, Character Rigs: `~350 MB`
  - Scripts, Network Buffers, Object Pools, Scratch: `~250 MB`
  - Safety Reserve: `~250 MB`
- **Triangle & Draw Call Budget:** `≤ 120k–180k` rendered tris/frame · `≤ 250–350` draw calls/frame (enforced via static mesh batching, texture atlases, and `MultiMeshInstance3D` instancing).
- **Thread Allocation (4-Core Budget):** Core 0 Main/UI/Render submit · Core 1 Physics + Streaming ScenePrep · Core 2 Audio + Network I/O · Core 3 Async Zstd decompression + texture/chunk IO.
- **Culling Stack:** Frustum culling + Baked/Portal Occlusion culling (inside buildings/bunkers) + Distance-based fog masking + LOD0/1/2/HLOD impostors.
- **Active Physics Limit:** Max `24` awake rigid bodies; max `12` nearby animated humanoid rigs (far characters update every 2–4 frames).
- **Profiling Requirement:** Every performance number above is an **initial engineering budget, not a guarantee**. It MUST be validated on a real Redmi Note 7 Pro after Phase 2/3.

---

## 17. ₹0 Development and Hosting Feasibility (Honest Audit)

| Function | Service Option | Real Free Tier Limits | Hidden Catch / Card Requirement | ₹0 Verdict |
|---|---|---|---|---|
| **Code & Editing** | AI Studio + GitHub Web / Termux / Codespaces | GitHub Free: unlimited public/private repos | Codespaces free tier capped (60 hrs/mo core-hours); phone UX is slow for large diffs | **Viable (₹0, no card)** |
| **Android CI Build** | GitHub Actions | Public repo: **unlimited** free Linux runner minutes. Private repo: **~2,000 min/mo** (`$12` compute credit). Artifact storage: **500 MB** free. | Large Unity installs fail; Godot 4 fits comfortably. Private artifact cap is small (upload APKs to Releases instead). | **Viable with Godot 4 (₹0)** |
| **Auth + Database** | Supabase Free | 500 MB Postgres, 50k MAUs, 5 GB egress, 1 GB storage, 2 active projects | **Pauses after 7 days of inactivity**; **no automatic backups**; **no dedicated game loop**. | **Viable for MVP Auth/DB (₹0, no card)** |
| **CDN / Asset Bundles** | **Cloudflare R2** | 10 GB storage, **ZERO egress fees**, 1M write / 10M read ops/mo | **Requires credit/debit card on file** (risk of overage if abuse hits Class A/B or >10 GB). | **Conditional (needs card)** |
| **CDN / Asset Bundles** | **Backblaze B2** (+ Cloudflare Bandwidth Alliance) | 10 GB free storage, free egress up to 3× stored (30 GB/mo direct; unlimited via partner CDN) | No card for basic tier; public bucket setup takes extra steps. | **Viable (₹0, no card)** |
| **CDN / Asset Bundles** | **GitHub Releases** (Prototype Only) | `< 2 GiB` per file, up to `1,000` assets/release, no hard bandwidth cap | Not intended as a high-traffic commercial game CDN; rate-limiting risk at scale. | **Viable for Closed Alpha (₹0)** |
| **Authoritative Game Server** | **Oracle Cloud Always Free** (Ampere A1 ARM64) | **2 OCPUs, 12 GB RAM**, 200 GB block storage, 10 TB egress/mo *(updated cap for new tenancies)* | **Strictly requires valid physical credit/debit card** (rejects virtual/prepaid cards); **reclaims idle VMs**; frequent "Out of Host Capacity" errors during sign-up. | **Best ₹0 Option — IF card is available** |
| **Authoritative Game Server** | **Fly.io Free Allowance** | `$5/mo` waived credit (up to 3 shared-CPU Machines) | **Requires card**; exceeding `$5` bills the entire amount from `$0`. Tiny RAM for 3D headless physics. | **Risky for ₹0 hard cap** |
| **Authoritative Game Server** | **Self-Hosted PC/Phone / Render Free** | Render free web tier sleeps on idle & **no raw UDP** | Impossible to run persistent UDP game server on sleeping HTTP containers. | **NOT Viable** |

### Bottom-Line ₹0 Feasibility Assessment
- **Building the game APK + assets + design + Auth/DB at ₹0 without a PC or card:** **FEASIBLE** (Godot 4 + GitHub Actions + Supabase + GitHub Releases/Backblaze B2).
- **Operating a 24/7 persistent authoritative multiplayer server at ₹0 with NO debit/credit card at all:** **NOT CURRENTLY FEASIBLE** on reliable public cloud infrastructure. Almost every always-on VPS/UDP host (Oracle Always Free, Fly.io, AWS/GCP/Azure free tiers) enforces card verification.
- **Unresolved Action Item:** Either secure a valid card eligible for Oracle Cloud Always Free (while setting billing alerts / staying strictly on Always Free shapes), OR operate time-boxed test sessions (e.g., temporary runner/local host during development) until a tiny paid VPS budget (~₹400–₹800/mo) is available for public launch.

---

## 18. Engine and Licensing Assessment

### 18.1 Unity 6 LTS (URP) — Explicit Evaluation & Blocker Analysis
- **License Tier:** Unity Personal is free under `$200K USD` annual revenue/funding `[CONFIRMED FACT]`.
- **Technical Fit:** Strong mobile 3D URP ecosystem, asset store, occlusion culling, Addressables.
- **Fatal Workflow Blockers (Phone-Only, No PC, Legitimate ₹0):**
  1. **Headless Activation Barrier:** Unity Personal does **not** natively provide serial-key headless activation in CI. GameCI workarounds require **generating a machine-fingerprinted `.ulf` license file via a local desktop Unity Hub install**. We have **no PC**.
  2. **Expiration & 2FA Fragility:** Personal `.ulf` files expire periodically and fail builds unexpectedly; renewing via scripts with mandatory 2FA requires storing sensitive TOTP authenticator seeds in secrets.
  3. **Terms of Service Risk:** Unity's Software Terms restrict running Personal Editor instances on remote/cloud CI build nodes/farms intended for Pro/Build Server tiers. Bypassing activation limits or misusing cloud runners violates the brief's strict **"do not bypass software licensing"** rule.
- **Verdict:** **REJECTED** for a legitimate, phone-only, no-PC, ₹0 workflow.

### 18.2 Engine Alternatives Comparison
| Engine | License & Cost | Phone-Only GitHub Actions CI | Headless Dedicated Server | 3D Mobile Quality (ES 3.0) | Recommendation |
|---|---|---|---|---|---|
| **Unity 6 LTS (URP)** | Free (<$200k), restrictive CI ToS | **BLOCKED** (needs local Unity Hub `.ulf`) | Supported, heavy RAM | High | **NO (Licensing/CI blocker)** |
| **Godot 4.x (4.3+ / 4.4+)** | **MIT (100% Free, zero royalties, zero license keys)** | **EXCELLENT** (`ubuntu-latest` downloads headless Linux binary + export templates directly) | **EXCELLENT** (native `--headless` Linux ARM64/x86 export, tiny RAM) | Good (ES 3.0 `gl_compatibility` stable on Adreno 612) | **PRIMARY RECOMMENDATION `[PROPOSED]`** |
| **Unreal Engine 5** | Free (<$1M), 5% royalty after | **IMPOSSIBLE** on standard free runners (engine > 100 GB, requires heavy self-hosted PC/VM) | Strong, very heavy RAM | Highest (too heavy for Note 7 Pro) | **NO (Hardware & CI blocker)** |
| **Defold** | Source-available, free | **EXCELLENT** (`bob.jar` headless) | Community extensions only | Lightweight 3D (immature open-world tooling) | **Fallback only** (lacks mature 3D terrain/navmesh/physics ecosystem) |
| **Custom Kotlin/C++ (Vulkan/GLES3)** | Open source | Good (Gradle native) | Must write entire server physics/engine from scratch | Full control | **NO** (unrealistic solo/AI scope for open-world 3D survival) |

### 18.3 Recommended Stack Decision `[PROPOSED]`
**Godot 4.x (latest stable tested version) using `gl_compatibility` (OpenGL ES 3.0) renderer + GDScript core (optional C++ GDExtension only if profiled hot spots demand it) + Godot Headless Linux Dedicated Server + Supabase (Auth/Postgres) + GitHub Actions CI.**
- **MIT Compliance Note:** Include Godot's MIT license attribution and any third-party plugin notices in the in-game *Credits / Licenses* screen.
- **Note:** GDScript is strongly preferred over C#/.NET for Android/CI simplicity, smaller APK size, zero Mono runtime bloat on ARM64, and effortless `.pck` patch bundles.

---

## 19. Complete Development Roadmap

Phases are intentionally compact for **AI-assisted, phone-only GitHub Actions iteration**. No phase starts until the preceding checklist passes.

### Phase 0 — Decisions, Repository & CI Bootstrap
- **Objective:** Lock engine, hosting decision, and produce the first legitimate signed empty ARM64 APK from GitHub Actions.
- **Required Systems:** Godot 4 project skeleton, `export_presets.cfg`, GitHub Actions workflow (`ubuntu-latest`), keystore secrets, `gl_compatibility` config.
- **Dependencies:** User sign-off on this Master Design Document; Oracle/card decision deferred or resolved.
- **Expected Deliverables:** Clean Godot 4 repo, automated CI `.apk` / `.aab` uploaded to GitHub Release, MIT credits stub, basic empty dark overcast test scene displaying live FPS/RAM overlay.
- **Testing Criteria:** APK installs and launches cleanly on Redmi Note 7 Pro (Android 10) at `30 FPS` idle with zero crashes or Vulkan init errors.
- **Known Technical Risks:** Gradle/JDK/Android SDK version mismatches in GitHub Actions; keystore encoding mistakes; slow template downloads without caching.
- **Completion Checklist:**
  - [ ] Engine & licensing formally confirmed (`Godot 4.x`, MIT).
  - [ ] Public/private repo strategy chosen (mind 2,000 min/mo private limit).
  - [ ] GitHub Actions builds signed ARM64 APK cleanly.
  - [ ] APK boots on Redmi Note 7 Pro and reads RAM/FPS cleanly.

### Phase 1 — Player Controller, Dual Camera & Mobile Input
- **Objective:** Establish tactile, responsive FPP/TPP movement inside a greybox test yard.
- **Required Systems:** Capsule character controller, touch joystick + camera drag + HUD buttons (`48dp+`), FPP/TPP switch with wall-collision spring-arm, walk/run/sprint/crouch/jump/vault/swim stub volumes, basic animation priority blending.
- **Dependencies:** Phase 0.
- **Expected Deliverables:** Testable greybox level with slopes, walls, low vault obstacles, shallow/deep water basin, live HUD customization toggles.
- **Testing Criteria:** Smooth switching FPP↔TPP without clipping walls; comfortable thumb reach on portrait/landscape screen (confirm landscape lock `[PROPOSED]`); 30 FPS steady on target device.
- **Known Technical Risks:** Touch multi-finger conflict (moving + rotating camera + pressing jump simultaneously); TPP camera clipping inside corners.
- **Completion Checklist:**
  - [ ] Multi-touch input handles 3 simultaneous fingers reliably.
  - [ ] FPP/TPP transition works cleanly with zero camera snap artifacts.
  - [ ] Movement states respect stamina & coyote-time jump.

### Phase 2 — World Streaming, Weather & Performance Baseline
- **Objective:** Prove seamless `256 m × 256 m` chunk streaming, day/night + weather, and Redmi Note 7 Pro memory/FPS ceiling on a `1 km × 1 km` slice.
- **Required Systems:** `3×3` active ring streamer, LOD0/1/2 + HLOD shell, `MultiMesh` foliage, fog/day-night controller driven by deterministic UTC time, occlusion culling, Low/Medium/High quality preset switcher.
- **Dependencies:** Phase 1.
- **Expected Deliverables:** `1 km × 1 km` terrain slice containing mini pine forest, dirt road, small ruined town block, and industrial warehouse exterior.
- **Testing Criteria:** Walk/run across 4 chunk boundaries with zero loading screens and `< 50 ms` frame-time hitch; peak RSS stays `≤ 2.2 GB`; stable `~30 FPS` on Low tier on Redmi Note 7 Pro.
- **Known Technical Risks:** Shader compilation stutter on Adreno 612; streaming hitches during synchronous `ResourceLoader.load()`.
- **Completion Checklist:**
  - [ ] Async threaded chunk loading runs without freezing main thread.
  - [ ] Real-device profile recorded (FPS, RAM, thermal throttling after 15 min).
  - [ ] Quality tiers visibly scale shadows, draw distance, and render scale.

### Phase 3 — Core Interaction, Physics Caps & Photo Mode
- **Objective:** Deliver physical loose-object interaction within mobile physics caps, plus the complete live Photo Mode.
- **Required Systems:** `InteractableProp` (`Light/Medium/Heavy`), pick up / carry / drop / throw, object pooling, `24` active rigid-body cap, sleep-on-settle demotion; Photo Mode (full HUD hide, orbit camera with wall collision, zoom/FOV, exposure, DOF toggle, filters, TPP player visible, world stays live).
- **Dependencies:** Phase 2.
- **Expected Deliverables:** Interactive yard with logs, stones, scrap, jerrycans; functional Photo Mode saving clean PNG/JPEG via MediaStore.
- **Testing Criteria:** Dropping 40 props never exceeds `24` awake rigid bodies or crashes FPS; Photo Mode hides 100% of HUD elements and cannot clip through solid walls.
- **Known Technical Risks:** Thrown objects tunneling thin colliders at 30 FPS; Photo Mode DOF post-FX cost on Adreno 612.
- **Completion Checklist:**
  - [ ] Zero physics explosion when throwing/stacking heavy items.
  - [ ] Photo Mode hides every overlay and leaves live time/weather running.
  - [ ] Gallery export works on Android 10+ with zero broad storage permissions.

### Phase 4 — Authoritative Networking, Auth & Shared Persistence Spine
- **Objective:** Connect real Android clients to an authoritative headless server + persistent database.
- **Required Systems:** Supabase Auth sign-in/JWT, Godot `--headless` Linux server binary, ENet UDP transport, `64 m` AOI interest grid, client prediction/reconciliation, PostgreSQL persistence schema (`accounts`, `characters`, `world_clock`, `tree_deltas`), reconnect token flow.
- **Dependencies:** Phase 2–3 + hosting decision (Oracle Always Free or temporary test host).
- **Expected Deliverables:** Two clients see each other move in real time, share identical UTC weather/time, reconnect cleanly after toggling Wi-Fi/mobile data, and persist position/stats across server restarts.
- **Testing Criteria:** Server rejects forged speed/teleport packets; `15 s` combat-log ghost remains active on forced disconnect; zero client crashes under `150 ms` simulated packet latency / `2%` loss.
- **Known Technical Risks:** Carrier-grade NAT (CGNAT) blocking UDP on Indian mobile networks (must validate ENet keepalives/relay fallback); Oracle ARM64 compilation or capacity limits.
- **Completion Checklist:**
  - [ ] Auth verified server-side via JWT (client never trusted with user ID).
  - [ ] Server-side position/weather authority proven across 2+ live clients.
  - [ ] State survives full server container restart.

### Phase 5 — Survival, Inventory, Crafting & Tree Ecosystem
- **Objective:** Implement complete survival loop, crafting stations, classless skills, and persistent timestamp-based trees.
- **Required Systems:** Inventory/weight/slots, atomic server-side transfers, hunger/thirst/health/stamina/temp/injuries, pocket & workbench crafting, tool/weapon durability & repair, 6 use-based skills, `TreeRecord` delta DB (`Sapling → Growing → Mature → Aging → Dead`), chopping & sapling planting.
- **Dependencies:** Phase 4.
- **Expected Deliverables:** Playable survival loop with axe chopping, falling physical logs, replanting, cooking/purifying water, crafting, and persistent forest states visible to all players.
- **Testing Criteria:** Reconnect 2 hours later (or fast-forward server clock in test env) → planted sapling visibly advances stage identically for all clients; concurrent double-tap pickup cannot duplicate items.
- **Known Technical Risks:** Inventory desync bugs under poor mobile connections; excessive DB writes if stats flush every tick (batch dirty writes every `5–15 s`).
- **Completion Checklist:**
  - [ ] No duplication under simulated concurrent pickup/drop spam.
  - [ ] Tree lifecycle advances purely via server timestamps.
  - [ ] Survival drains feel engaging without constant busywork.

### Phase 6 — Persistent Construction & Storage
- **Objective:** Ship modular snap-grid base building with ownership, permissions, damage/repair, and indefinite persistence.
- **Required Systems:** `3 m` snap grid (foundations, walls, doors, roofs, ramps, crates, workbench), server-side placement/stability checks, POI/road no-build exclusion buffers, ownership + door PIN/co-op allowlist, structural damage & repair, persistent container inventories.
- **Dependencies:** Phase 5.
- **Expected Deliverables:** Full end-to-end base construction and container storage persisting across logouts and server restarts with zero auto-deletion.
- **Testing Criteria:** Non-authorized player cannot open locked door or loot enclosed crate; damaged wall retains exact HP after restart; POI/roads remain unblocked.
- **Known Technical Risks:** Draw-call spike when many players build bases next to each other (requires chunked mesh batching); spam foundation griefing.
- **Completion Checklist:**
  - [ ] Structures & container items persist through server reboot.
  - [ ] Permissions enforced server-side (cannot spoof door open RPC).
  - [ ] No inactivity wipe logic exists anywhere.

### Phase 7 — Combat, Human Factions & Loot Rules
- **Objective:** Add grounded PvP/PvE combat, faction territories, server-side AI tiers, and corpse looting.
- **Required Systems:** Melee & ranged weapons (ballistics/raycast, ammo, jams on low durability), lag-compensated hit rewind (`≤ 250 ms`), damage/armor zones, 3-tier distance-based human faction AI (Scavengers, Foundry Syndicate, Iron Remnant), corpse bag persistence (`30 min`), anti-cheat validation logs.
- **Dependencies:** Phase 5–6.
- **Expected Deliverables:** Faction-defended rural/industrial/military sample compounds, responsive PvP gunplay/melee, working bleed/heal combat flow.
- **Testing Criteria:** Two players fighting at `120 ms` ping get consistent fair hits; NPCs drop to dormant simulation `> 150 m`; zero supernatural entities anywhere.
- **Known Technical Risks:** Mobile touch aiming frustration (carefully tune optional subtle aim-assist for PvE vs PvP fairness); AI CPU spikes on 2-OCPU free server.
- **Completion Checklist:**
  - [ ] All hit/damage/ammo calculations strictly server-authoritative.
  - [ ] AI simulation throttles cleanly by distance tier.
  - [ ] Death drops & safe-distance respawn work cleanly.

### Phase 8 — Vehicles & Multiplayer Sync
- **Objective:** Deliver drivable, persistent, repairable vehicles synchronized across multiplayer.
- **Required Systems:** Utility pickup + trail bike, raycast suspension physics on server (`20 Hz`), driver prediction/reconciliation, passenger interpolation, fuel consumption + jerrycan refuel, part damage/repair, trunk storage, persistent park location & lock state.
- **Dependencies:** Phase 6–7.
- **Expected Deliverables:** Scavenge, repair, fuel, load cargo into, and drive a truck/bike across the `1 km × 1 km` slice with a passenger aboard.
- **Testing Criteria:** Vehicle persists where parked across server restart; driving into obstacles applies proportional part damage; fuel burns accurately and empties cleanly.
- **Known Technical Risks:** High-speed physics tunneling through thin walls/bridges; passenger camera jitter at 150 ms latency.
- **Completion Checklist:**
  - [ ] Driver input feels responsive over real mobile latency.
  - [ ] Trunk inventory persists atomically with vehicle record.
  - [ ] Vehicle damage/fuel/ownership stay synced between players.

### Phase 9 — Resource Downloader (CDN), Patching & Storage UI
- **Objective:** Decouple world/high-res assets from the thin base APK using resumable, hash-verified versioned bundles.
- **Required Systems:** Split `.pck` export pipeline in GitHub Actions, Zstd compression, `Ed25519`-signed manifest generator, in-app downloader (HTTP Range resume, SHA-256 verification, differential updates, free-space check, version compatibility guard), Storage Management UI, explicit online-multiplayer notice.
- **Dependencies:** Phase 2–8 content stabilizes.
- **Expected Deliverables:** Thin bootstrapper APK (`< 120 MB`) fetching biome/texture packs dynamically from Backblaze B2/R2/Releases with working resume after airplane-mode interruption.
- **Testing Criteria:** Killing app at `47%` download resumes from `47%`; flipping 1 byte inside cached bundle triggers integrity error and clean re-download; updating 1 bundle skips all unchanged bundles.
- **Known Technical Risks:** Corrupted partial downloads filling phone storage; breaking compatibility if `.pck` script API diverges from APK version.
- **Completion Checklist:**
  - [ ] Manifest signature verification rejects tampered JSON.
  - [ ] Differential update fetches only modified bundles.
  - [ ] UI explicitly states internet connectivity is required for shared multiplayer.

### Phase 10 — Closed Alpha Hardening & Real-World Profiling
- **Objective:** Stress-test complete game loop on target devices and real cellular networks before scaling map size from `1 km²` → `4 km²`.
- **Required Systems:** Crash/FPS telemetry, balance tuning, thermal soak testing (`45 min` continuous play), security/cheat audit, full accessibility/HUD pass, MIT/Play Policy compliance review.
- **Dependencies:** Phases 0–9.
- **Expected Deliverables:** Stable Alpha APK + documented profiling report + Play/distribution checklist + scaling plan for additional biomes/shards.
- **Testing Criteria:** Zero critical crashes or item dupes across multi-day test; sustained `~30 FPS` on Redmi Note 7 Pro without thermal shutdown.
- **Known Technical Risks:** Long-term base clutter impacting Low-tier draw calls; free-tier DB egress or server CPU saturation.
- **Completion Checklist:**
  - [ ] Full 45-min thermal/battery/RAM soak test documented.
  - [ ] No Play Policy violations (zero broad storage permissions, honest metadata).
  - [ ] Clear go/no-go decision recorded for world expansion.

---

## 20. Technical Risks and Unresolved Decisions

### 20.1 Critical Technical Risks
| Risk | Severity | Impact | Mitigation Direction |
|---|---|---|---|
| **No PC for 3D scene/terrain authoring** | **Critical** | Sculpting detailed towns, roads, and interiors strictly from a phone/text prompts is very slow and error-prone. | Rely on procedural heightmaps, rule-based biome scattering, and reusable modular building prefabs assembled via data definitions (JSON/resources). |
| **₹0 Persistent UDP Server Hosting** | **Critical** | Without a debit/credit card for Oracle Cloud Always Free (or a small paid VPS), there is no reliable 24/7 host for live authoritative multiplayer. | Resolve card availability early; use scheduled test sessions during dev phases until hosting is locked. |
| **GitHub Actions Free Artifact / Private Minute Limits** | **High** | Private repos cap at `~2,000 min/mo` and `500 MB` shared artifact storage. | Store compiled APKs/bundles in GitHub Releases or external storage; cache Godot export templates efficiently; consider public code repo (with secrets kept private) if appropriate. |
| **Adreno 612 Android 10 Vulkan Bugs** | **High** | Enabling Godot 4 Vulkan renderer can instantly crash or black-screen the target phone. | Lock Tier 1 baseline to **OpenGL ES 3.0 (`gl_compatibility`)**. Treat Vulkan as future opt-in only. |
| **Indefinite Base Persistence (No Auto-Delete)** | **High** | Abandoned shacks & spam foundations accumulate indefinitely, hurting draw calls, traversal, and DB size. | Enforce strict POI/road exclusion buffers, piece-per-account caps, compact binary persistence, chunked mesh batching, and raidable destruction. |
| **Realistic Art Assets at ₹0** | **High** | High-quality CC0/original realistic PBR models, rigs, animations, and foley are hard to source/optimize cleanly on a phone. | Standardize strict CC0/permissive asset registry (e.g., Poly Haven, ambientCG, Kenney/Quaternius placeholders **only** during greybox — swap before visual showcase) and track licenses rigorously. |
| **Mobile Cellular Latency & CGNAT** | **Medium–High** | Direct UDP packets may drop or rotate ports behind carrier NAT in India. | Test on real Jio/Airtel 4G/5G early in Phase 4; implement keepalive pings + seamless session token reconnect. |

### 20.2 Unresolved Decisions Requiring Owner Sign-Off Before Phase 0
1. **Engine Confirmation:** Approve switching primary game implementation from this Android Kotlin/Compose template to a dedicated **Godot 4.x (`gl_compatibility`)** GitHub repository built via GitHub Actions?
2. **Hosting & Card Status:** Do you have access to a valid debit/credit card accepted by **Oracle Cloud Always Free** (2 OCPU / 12 GB RAM ARM64) and/or **Cloudflare R2** — or must infrastructure remain strictly **no-card** (using Backblaze B2 + time-boxed test server sessions)?
3. **Repo Visibility:** Public GitHub repo (unlimited free Linux Actions minutes) or Private repo (`~2,000 min/mo` budget)?
4. **Screen Orientation:** Confirm **landscape-locked** (recommended standard for dual-stick 3D FPS/TPS survival).
5. **World Shard Size & Initial Map:** Confirm launching Alpha with **`1 km × 1 km` slice** and **`20–32` concurrent players** on a single persistent shard before expanding to `4 km × 4 km`.
6. **PvP Loot & Base Rules:**
   - Full backpack drop on death vs. 1–2 slot secure pouch?
   - Can offline players' bases be raided at any time (24/7) or during scheduled raid windows?
   - Vehicle theft: lockable with break-in tools vs. owner-only indestructible lock?
   - TPP camera peeking policy in PvP (allow normal shoulder orbit vs. restrict line-of-sight rendering)?
7. **Realistic Asset Sourcing:** Confirm where realistic 3D models, animations, textures, and audio will be legally sourced (e.g., verified CC0 libraries) before Phase 2 visuals begin.
8. **AI Studio Template Role:** Confirm keeping this Android Kotlin project strictly as a reference/spec workspace (or future lightweight companion/downloader shell) rather than building a fake Compose simulation inside it.

---

*End of AFTERLANE Master Game Design Foundation (v1.0). No application code, fake gameplay, or backend resources have been implemented.*
