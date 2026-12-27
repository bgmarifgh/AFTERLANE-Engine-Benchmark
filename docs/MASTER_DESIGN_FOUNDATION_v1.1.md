# AFTERLANE — Master Game Design Foundation & Technical Architecture Specification

**Document Version:** `v1.1` (Reviewed & Corrected from `v1.0` — Pending Final Sign-Off Before Phase 0)  
**Target Platform:** Android-first (ARM64, Android 10 / API 29 baseline reference)  
**Budget Constraint:** ₹0 initial tooling/prototype target (ongoing production costs explicitly separated — see Section 17)  
**Development Workflow:** Phone-only development (AI Studio + GitHub + GitHub Actions)  
**Implementation Status:** **0% — Design Specification Only. No game code, assets, backend resources, or placeholder systems have been created.**

---

## Revision Summary (`v1.0` → `v1.1`)

1. Fixed world-grid arithmetic (`1,024 m × 1,024 m` = `16` sectors of `256 m × 256 m`; `4,096 m × 4,096 m` = `256` sectors of `256 m × 256 m`, with edge-clamped Ring 1 loading).
2. Replaced absolute zero-loading-screen phrasing with **seamless streaming without visible loading during normal traversal**.
3. Kept Godot 4.x as `[PROPOSED]`, marked `gl_compatibility` (OpenGL ES 3.0) as **pending real-device validation**, and removed unverified Adreno 612 stability claims.
4. Corrected Backblaze B2 claims: removed assumed 10 GB free-storage baseline and explicitly separated **no-card signup**, **unverified free-tier storage allowances**, and **ongoing production costs**.
5. Marked **24/7 authoritative multiplayer hosting** as an **`[UNRESOLVED — PRODUCTION BLOCKER]`** and explicitly prohibited using GitHub Actions as a persistent game server.
6. Added staged multiplayer validation milestones: **`2` → `8` → `16` → `20–32` clients**, each gated by mandatory performance evidence.
7. Defined **deterministic initial ages** for procedural natural trees (seeded lifecycle offsets weighted by biome maturity profile).
8. Added **atomic resource-pack updates**, write-ahead recovery journal for interrupted updates, and **rollback to the previous valid version**.
9. Separated **Prototype Feasibility** from **Production Feasibility** across Overview, CDN, Architecture, Hosting/₹0 Audit, Engine/Tooling, Roadmap, and Risks.
10. Preserved all `[CONFIRMED]` gameplay requirements intact and updated the Decision Table and Technical Risks Register.

---

## Status Classification Key

- **`[CONFIRMED]`** — Non-negotiable requirement established by the project brief.
- **`[PROPOSED]`** — Recommended design or engineering implementation pending review/validation.
- **`[UNRESOLVED]`** — Open technical, legal, cost, hosting, or profiling decision requiring resolution before building the affected system.
- **`[UNRESOLVED — PRODUCTION BLOCKER]`** — Blocker that prevents reliable 24/7 production launch until resolved.

---

## 1. Official Game Overview

- **Title:** `AFTERLANE` `[CONFIRMED]`
- **Genre:** Open-world survival sandbox, exploration, and persistent multiplayer `[CONFIRMED]`
- **Platform:** Android-first (touch-first ergonomics, ARM64) `[CONFIRMED]`
- **Connectivity:** Online-first; persistent shared multiplayer world `[CONFIRMED]`
- **Setting:** Grounded post-apocalyptic world after societal collapse `[CONFIRMED]`
- **Threat Pillars:** Hostile human factions, other players (open-world PvP), environmental dangers, scarcity, and injury/exposure — **strictly zero zombies, infected, mutants, or supernatural elements** `[CONFIRMED]`
- **Tone & Visual Direction:** Dark, grounded, atmospheric, cinematic realism scaled honestly to mid-range mobile hardware `[CONFIRMED]`
- **Camera:** Live-switchable first-person (FPP) and third-person (TPP) `[CONFIRMED]`
- **Character Archetype:** Classless skill progression driven purely by player actions `[CONFIRMED]`
- **Narrative Model:** Optional, emergent, non-linear storytelling discovered through exploration, abandoned locations, environmental clues, and faction encounters `[CONFIRMED]`

### 1.1 Prototype Feasibility vs. Production Feasibility
| Dimension | **Prototype / Closed Alpha (`1,024 m × 1,024 m`)** | **Live Production (`4,096 m × 4,096 m`)** |
|---|---|---|
| **Primary Goal** | Prove streaming, dual camera, core loop, persistence, and `2→32` client networking | Operate a reliable, secure, growing 24/7 persistent multiplayer service |
| **Art & World Content** | Procedural terrain + modular greybox / verified CC0 asset kits | Cohesive realistic PBR environment, animations, rigs, and foley audio |
| **Server Hosting** | Time-boxed dev/test sessions (or single free-tier eligible VM if card available) | Dedicated, monitored, always-on VPS/bare-metal with automated backups & DDoS protection |
| **Asset Distribution** | Small alpha drops via GitHub Releases or verified storage tier | Paid/budgeted object storage + CDN with predictable egress scaling |
| **₹0 Reality** | **Partially feasible** (build/code/small tests possible at ₹0; 24/7 server blocked without card) | **NOT feasible at ₹0** (ongoing server, backup, CDN egress, moderation, and ops costs) |

---

## 2. Core Gameplay Loop

### 2.1 Micro Loop (Minutes 1–15) `[PROPOSED]`
1. **Observe & Navigate:** Read terrain, weather, horizon silhouettes, roads, smoke plumes, and faction activity.
2. **Gather & Interact:** Pick up loose wood, branches, stones, scrap, cloth, water containers; chop timber; salvage ruined vehicles/crates.
3. **Survive & Manage:** Balance stamina, hunger, thirst, warmth, and minor injuries without tedious micromanagement.
4. **Risk/Reward Encounter:** Evade or engage patrolling human faction NPCs or players over salvage.

### 2.2 Meso Loop (Sessions: 30–120 Minutes) `[PROPOSED]`
1. **Establish Shelter:** Claim terrain outside exclusion buffers; build foundation, walls, door, storage, and workbench.
2. **Craft & Maintain:** Process raw resources into tools, repair kits, fuel cans, bandages, weapon maintenance supplies, and upgrades.
3. **Explore & Salvage:** Venture into towns, industrial zones, and military ruins; haul loot via backpack or vehicle.
4. **Tend Ecosystem:** Replant saplings around cleared camps; harvest dead standing trees for dry firewood.

### 2.3 Macro Loop (Days–Weeks) `[PROPOSED]`
1. **Persistent Base Growth:** Harden defenses, manage co-op/door permissions, expand storage, build advanced stations.
2. **Vehicle Ownership:** Locate, repair, fuel, load cargo into, park, and defend persistent vehicles.
3. **Territory & Politics:** Contest industrial/military corridors, navigate faction zones, trade or fight with other survivors.
4. **Mastery & Legacy:** Advance usage-based skills and uncover optional environmental lore.

---

## 3. World and Biome Design

### 3.1 World Structure, Corrected Grid Arithmetic & Streaming
- **Streaming Requirement:** **Seamless world streaming without visible loading screens during normal ground and vehicle traversal** `[CONFIRMED]`. Brief connection/sync screens remain permissible during initial login, server-shard switch, respawn across distant chunks, or hard crash reconnection `[PROPOSED]`.
- **Corrected Grid Arithmetic (`256 m × 256 m` Sector Baseline):** `[PROPOSED]`
  - **Alpha / Vertical Slice Map:** **`1,024 m × 1,024 m`** (`1.048576 km²`, approx. `1.05 km²`) = **`4 × 4` = `16` sectors** of **`256 m × 256 m`** each.
    - *(Correction from v1.0: Four `256 m` sectors span `1,024 m`, not `1,000 m`. Alternatively, an exact `1,000 m × 1,000 m` grid would require `250 m × 250 m` sectors; `256 m` power-of-two sectors are retained for heightmap, terrain-LOD, and spatial-hash alignment.)*
  - **Target Full World (Post-Validation):** **`4,096 m × 4,096 m`** (`16.777216 km²`, approx. `16.78 km²`) = **`16 × 16` = `256` sectors** of **`256 m × 256 m`** each.
- **Concentric Sector Streaming Rings:** `[PROPOSED]`
  - **Ring 0 (Active `3 × 3` neighborhood — up to `9` sectors):** Full collision, active trees/interactables, dynamic shadows, physics within range.
  - **Ring 1 (Visual Mid-LOD `5 × 5` outer ring — up to `16` sectors on interior tiles):** LOD1/LOD2 meshes, simplified static props, no loose physics. *(Boundary sectors clamp to world edges; on the `4 × 4` Alpha grid, Ring 1 contains at most `7` in-bounds sectors rather than `16`.)*
  - **Ring 2 (Horizon HLOD):** Low-poly distant terrain heightmap shell + merged landmark silhouettes/impostors.

### 3.2 Biomes & Regions `[CONFIRMED]` / `[PROPOSED]`
| Region / Biome | Environmental Identity | Key Landmarks | Core Resources | Environmental Hazards | Threat Profile |
|---|---|---|---|---|---|
| **Temperate Pine & Birch Forests** | Overcast canopy, dirt trails, fallen logs, shallow streams | Ranger watchtower, logging camp, collapsed cabin | Softwood, hardwood, saplings, berries, game, clean streams | Rain chill, fog disorientation | Low–Medium (lone scavengers) |
| **Abandoned Towns (Suburban/Civic)** | Cracked asphalt, overgrown yards, rusted sedans, civic halls | Post office, clinic, schoolyard, petrol station | Cloth, canned food, medicine, basic scrap, fuel | Collapsed floor zones, glass shards | Medium (opportunistic raiders, PvP) |
| **Industrial Zone (Factories & Rail)** | Concrete depots, corrugated steel, oil tanks, railway spurs | Freight yard, generator plant, warehouse district | Steel scrap, wiring, tires, fuel drums, tool parts | Cold drafts, polluted standing water | Medium–High (organized faction patrols) |
| **Rural Settlements & Farmlands** | Windbreaks, stone walls, irrigation ditches, silos | Barn complexes, tractor depot, grain silo, bridge | Rope, wood, seeds, water wells, vehicle parts | Wind exposure, mud slowdowns | Low–Medium (territorial survivors) |
| **Military Ruins (Restricted Zone)** | Perimeter razor wire, bunkers, radar masts, cratered tarmac | Checkpoint gate, munitions depot, command bunker | High-grade alloys, optics, weapon parts, rations, armor plates | Barbed wire bleeds, structural hazards | High (heavily armed faction + peak PvP) |

### 3.3 Dynamic Weather & Day/Night Cycle `[CONFIRMED]` / `[PROPOSED]`
- **Day/Night Ratio:** 48 real-world minutes per in-game 24-hour cycle (32 min day/twilight, 16 min night — readable night atmosphere on mobile displays) `[PROPOSED]`.
- **Weather States:** Clear Overcast, Light Rain, Heavy Rain/Storm, Dense Fog, Dry Wind/Dust, driven deterministically from **server UTC seed/schedule** so all clients share identical lighting, visibility, and weather `[PROPOSED]`.
- **Gameplay Coupling:** Rain adds wetness (cold exposure) and dampens footsteps; heavy fog reduces NPC and PvP visual range; wind dries surface wood/soil and drives ambient audio.

### 3.4 Resource Distribution & Exploration Rewards `[CONFIRMED]` / `[PROPOSED]`
- Biome-weighted loot tables with **server-side proximity-checked respawn timers** (no visible pop-in beside players).
- Optional lore clues (manifests, painted lane markers, camp journals) placed near POIs rather than forced quest chains.
- **World Authoring Tooling:** `[UNRESOLVED]` Phone-only workflow requires procedural heightmaps, rule-based biome scattering, and reusable modular prefab POIs rather than manual desktop terrain sculpting.

---

## 4. Player Systems

### 4.1 Dual Camera System `[CONFIRMED]` / `[PROPOSED]`
- **Live FPP ↔ TPP Switch:** Dedicated HUD button (`≥ 48dp` hit target).
- **FPP:** Eye-height socket; lightweight separate viewmodel vs unified true-first-person body rig `[UNRESOLVED]`.
- **TPP:** Over-the-shoulder spring-arm camera with **sphere-cast wall collision** preventing clipping/peeking through base walls.
- **PvP Fairness Rule:** `[PROPOSED]` Corner-peeking mitigation via restricted shoulder offset or server line-of-sight culling — exact competitive policy `[UNRESOLVED]`.

### 4.2 Locomotion & Animation Priorities `[CONFIRMED]` / `[PROPOSED]`
| State | Movement Mechanics | Stamina / Noise Impact | Animation Priority |
|---|---|---|---|
| **Walk** | Analog stick (`0.15–0.75`) | Zero drain, low noise | Base Locomotion |
| **Run (Jog)** | Full stick (`> 0.75`) | Minimal drain, medium noise | Base Locomotion |
| **Sprint** | Sprint toggle / outer latch | Moderate drain, high noise | Base + Upper Override |
| **Crouch** | Toggle; lowers capsule + hitbox | Slight speed cut, very quiet | Stance Layer |
| **Jump** | Context button; coyote time (`0.12 s`), input buffer | Flat stamina cost | Airborne Layer |
| **Climb / Vault** | Low-wall vault (`≤ 1.3 m`) & ladders (freeform climbing deferred) | Moderate stamina cost | Root/Motion Priority |
| **Swim** | Deep-water volume (`depth > 1.2 m`); surface tread (dive deferred) | Steady stamina drain; cold penalty | Swim Layer |

- **Priority Stack:** `Death/Incapacitated > Hit Reaction/Stagger > Vehicle Seat > Vault/Ladder > Swimming > Item Action (Use/Reload/Chop) > Base Locomotion`.
- **Upper/Lower Body Blend:** Eating, drinking, bandaging, aiming, and flashlight toggling work while walking/crouching.

### 4.3 Mobile-Friendly Controls `[CONFIRMED]` / `[PROPOSED]`
- Floating/fixed **left thumbstick** with optional auto-sprint latch.
- Right-side camera drag zone (sensitivity slider + optional gyro aim `[PROPOSED]`).
- Context cluster: `Interact/Pick Up`, `Primary Use/Fire`, `Aim (ADS)`, `Jump/Vault`, `Crouch`, `Camera Toggle`, `Quick Slots (1–4)`, `Photo Mode`.
- Customizable HUD layout (position/opacity/scale stored locally); all interactive controls `≥ 48dp`.

---

## 5. Interaction and Physics

### 5.1 Loose Object Interaction `[CONFIRMED]` / `[PROPOSED]`
Practical loose resources (wood, branches, stones, scrap, jerrycans, crates, tools) share a unified `InteractableProp` model with mass tiers (`Light`, `Medium`, `Heavy`):
- **Pick Up (Pocket):** Transfer `Light` items straight to inventory if capacity allows.
- **Carry (Physical Hold):** Front carry socket (`Light`–`Heavy`; `Heavy` slows movement, disables sprint, stows weapon).
- **Drop:** Release gently to settle onto terrain.
- **Throw:** Chargeable impulse scaled inversely by mass.

### 5.2 Scalable Mobile Physics Limits `[CONFIRMED]` / `[PROPOSED]`
- **Awake Rigid-Body Cap:** Maximum **`24` awake dynamic rigid bodies** on client at once `[PROPOSED]`.
- **Sleep-on-Settle:** Props below velocity threshold for `1.5 s` demote immediately to `STATIC/SLEEPING` collider + compact transform.
- **Distance Hysteresis:** Objects `> 35 m` away remain non-simulated static meshes until interacted with or struck.
- **Pooling:** Reusable pools for branches, stones, wood chips, shell casings, dust decals, and pickup proxies.
- **Authority Split:** Throw/drop initiation is client-predicted for responsiveness; final resting transform and pickup ownership are **server-validated** to prevent duplication or physics griefing.

---

## 6. Tree and Vegetation Ecosystem

### 6.1 Persistent Lifecycle State Machine `[CONFIRMED]`
`Sapling` → `Growing` → `Mature` → `Aging` → `Dead` (remains standing until chopped down)

### 6.2 Timestamp-Calculated Lifecycle & Deterministic Initial Ages `[CONFIRMED]` / `[PROPOSED]`
No continuous per-frame simulation runs on idle trees.

```text
TreeRecord (server DB stores DELTAS ONLY) {
  tree_id: uint64            // derived from (chunk_id, local_index) for natural trees
  chunk_id: int32
  species_id: uint8          // Pine, Birch, Oak, etc.
  pos_q: int16[3]            // quantized within 256 m × 256 m sector
  base_age_offset_sec: int64 // 0 for player-planted; deterministic seed offset for natural
  planted_at_utc: int64      // world_genesis_utc for natural; server plant time for player-planted
  health_hp: uint16          // persistent remaining chop HP
  hydration_mod: int8        // seasonal/biome growth multiplier
  state_override: uint8      // 0=normal, 1=stump/cleared, 2=sapling_override, 3=dead_standing
  last_damaged_utc: int64
}
```

- **Deterministic Initial Ages for Procedural Natural Trees (`[PROPOSED]`):**
  - Unmodified natural trees are **NOT stored in the database**. On sector stream-in, both client and server compute each tree's exact initial lifecycle age deterministically from `(world_seed, chunk_id, tree_index, species_id)`:
    1. Generate stable hash value `u ∈ [0.0, 1.0)` from `(world_seed, chunk_id, tree_index, species_id)`.
    2. Map `u` through the **biome maturity CDF** to choose a starting stage and intra-stage progress:
       - *Old-Growth Forest:* `10%` Sapling · `20%` Growing · `45%` Mature · `15%` Aging · `10%` Dead standing.
       - *Regenerating Logging Plot / Outskirts:* `25%` Sapling · `30%` Growing · `25%` Mature · `10%` Aging · `10%` Dead standing.
       - *Dry / Scorched / Industrial Edge:* `10%` Sapling · `15%` Growing · `25%` Mature · `20%` Aging · `30%` Dead standing.
    3. Compute `base_age_offset_sec` corresponding to that mapped stage + fractional progress.
    4. Effective age at any time `now_utc` is:  
       `effective_age = ((now_utc - world_genesis_utc) * hydration_mod) + base_age_offset_sec`
    5. Pure function `evaluateStage(effective_age, species_profile)` yields identical state on every client and the server with zero DB overhead.
  - **Result:** On day one, every forest naturally contains a realistic mix of saplings, growing trees, mature canopy, aging trees, and dead standing trunks — identical for every player.
  - **Natural Tree Death Policy `[UNRESOLVED]`:** Decide whether natural untouched dead trees stay dead forever until felled (strict realism) or seed nearby sapling replacements organically after decay/windfall so untouched maps never become permanently bare over real-world years.
- **Player-Planted Trees:** Store an explicit `tree_deltas` row with `base_age_offset_sec = 0` and `planted_at_utc = server_now_utc`.
- **Proposed Configurable Stage Durations:** `[PROPOSED]`
  - `Sapling → Growing`: `2` real hours
  - `Growing → Mature`: `10` real hours
  - `Mature → Aging`: `7` real days
  - `Aging → Dead`: `14` real days
  - `Dead`: Stands indefinitely until chopped down (higher dry-wood yield, lower sapling drop rate).
- **Harvesting & Seasonal Visuals:** `[CONFIRMED]` / `[PROPOSED]` Chopping persists partial HP damage; felling drops pooled physical logs/branches onto slope normal; stumps can be cleared; saplings plant only on valid soil. Global server calendar modulates leaf tint/canopy shader parameters (bare vs leafy LOD/alpha swap without duplicating heavy meshes on Low tier).

---

## 7. Survival Mechanics
Design mandate: **Meaningful tension without tedious busywork** `[CONFIRMED]`.

| Metric | Range | Normal Drain Rate `[PROPOSED]` | Low / Critical Effect | Recovery |
|---|---|---|---|---|
| **Health** | `0–100` | Zero (only trauma, bleeding, starvation, dehydration, hypothermia) | Vignette, slowed sprint, limp audio, death at 0 | Bandages, meds, rest when fed/hydrated |
| **Stamina** | `0–100` | Sprint, jump, vault, melee, heavy carrying | Temporarily blocks sprint/heavy swings | Fast regen while walking/standing |
| **Hunger** | `0–100` | ~100→0 over `90–120` active min | `<25%` slower stamina regen; `0%` slow HP tick | Cooked meat, rations, berries, canned food |
| **Thirst** | `0–100` | ~100→0 over `60–80` active min | `<25%` stamina cap; `0%` moderate HP tick | Clean/boiled water, bottled drinks, rain catchers |
| **Temperature** | `34–40°C` target | Biome, night, wind, wetness, shelter roof, campfire | Cold: shivering/energy burn; Heat: faster thirst | Clothing insulation, shelter, fire |
| **Injuries** | Discrete | `Bleeding`, `Fracture/Sprain`, `Infection` | Bleed ticks HP; Fracture limits sprint/jump; Infection caps stamina | Bandage, splint, antiseptic/antibiotics |

- **Anti-Tedium Guardrails:** `[PROPOSED]` `2–4 s` consume animations; drain pauses/heavily throttles offline; diegetic cues replace noisy alert spam; wetness dries naturally in wind/sun or quickly beside fire.

---

## 8. Crafting and Progression
- **Crafting Stations & Tiers:** `[CONFIRMED]` / `[PROPOSED]` Pocket/Hand → Workbench (T1) → Forge/Metal Bench (T2) → Chemistry/Medical Table (T2) → Gunsmith/Precision Bench (T3).
- **Weapon & Tool Maintenance:** `[CONFIRMED]` / `[PROPOSED]` Durability `0–100%`. Below `30%` introduces minor jam/spread penalties; `0%` disables firing until cleaned/repaired (never silently deletes rare gear).
- **Classless Skill Progression (`Lv 1–20`):** `[CONFIRMED]` / `[PROPOSED]` Usage-driven across *Forestry/Foraging*, *Carpentry/Masonry*, *Mechanics*, *Marksmanship*, *Medicine*, and *Stealth/Endurance*. Caps keep veteran PvP edges modest. `[UNRESOLVED]` Confirm zero skill XP loss on death (recommended).

---

## 9. Combat and Factions
- **Human Factions (Zero Supernatural Enemies):** `[CONFIRMED]` / `[PROPOSED]`
  - **Road Scavengers:** Roads/rural outskirts; melee pipes, makeshift pistols; ambush & flee when wounded.
  - **Foundry Syndicate:** Industrial yards/depots; shotguns, rifles, riveted armor; patrols, cover, alarms.
  - **Iron Remnant:** Military ruins/bunkers; assault rifles, plate carriers, radios; flanking squads, lockdown.
  - **Independent Traders / Neutrals:** Optional crossroads enclaves `[PROPOSED]` / `[UNRESOLVED]`.
- **Open-World PvP & Loot Rules:** `[CONFIRMED]` / `[PROPOSED]` PvP allowed anywhere. Safe-distance respawn + short spawn load grace. Death drops backpack/carried/equipped gear inside a persistent `30 min` corpse container. `[UNRESOLVED]` Optional `1–2` slot secure pouch vs full-drop hardcore rules.
- **Distance-Based NPC AI:** `[CONFIRMED]` / `[PROPOSED]` `< 60 m` full NavMesh + tactical cover (`5 Hz` decision / `10 Hz` move); `60–150 m` waypoint patrol (`1 Hz`); `> 150 m` dormant/virtual timer.
- **Authoritative Combat & Anti-Cheat:** `[CONFIRMED]` / `[PROPOSED]` Server validates ammo, fire-rate cooldowns, line-of-sight, movement speed limits, armor mitigation, and hit registration via **lag-compensated capsule rewind (`≤ 250 ms` max)**.

---

## 10. Vehicles
- **Core Requirements:** `[CONFIRMED]` Drivable, fuel consumption (jerrycan refueling), part damage (`Engine`, `Chassis`, `Tires`, `Battery`), repairs (tools + scrap/rubber), persistent storage (trunk/bed), persistent park location & ownership, multiplayer sync.
- **Initial Roster:** `[PROPOSED]` Utility Pickup Truck (4 seats + cargo bed), Trail Dirtbike (1–2 seats, frugal), Armored Van (later expansion).
- **Multiplayer Sync:** `[PROPOSED]` Server-authoritative `20 Hz` raycast suspension physics, driver prediction/reconciliation, `~100 ms` interpolated passenger snapshots, deep-water engine stall, exit collision safety. `[UNRESOLVED]` Vehicle theft (lockable & breakable vs owner-only lock).

---

## 11. Persistent Construction
- **Mandatory Persistence Rules:** `[CONFIRMED]` Structures persist across logouts; retain ownership & permissions (Owner, Co-op Allowlist, Door PIN); retain damage/repair state; persist container contents; **zero automatic deletion due to inactivity**.
- **Modular Snap Grid:** `[PROPOSED]` `3 m × 3 m` foundation tile, `3 m` wall height. Tiers: Camp/Tarp → Wood Frame → Reinforced Scrap/Metal. Server validates terrain slope, tree/actor clearance, structural stability (max `4` stories), and **no-build exclusion buffers** around roads and POIs.
- **Long-Term Scaling Strategy (No Inactivity Wipes):** `[PROPOSED]` / `[UNRESOLVED]` Compact binary piece records + chunked mesh batching + per-account piece caps + raidable destructibility prevent abandoned clutter from collapsing draw calls or blocking the world.

---

## 12. Multiplayer Design

### 12.1 Connectivity & Topology
- **Online-First Mandate:** `[CONFIRMED]` No offline multiplayer mode; asset caching never substitutes for live server connectivity.
- **24/7 Hosting Status:** **`[UNRESOLVED — PRODUCTION BLOCKER]`** (see Sections 17 & 20). **GitHub Actions MUST NEVER be used or proposed as a persistent game server.**
- **Shard Sizing:** `[PROPOSED]` Start Alpha with **`1` persistent regional shard** capped at **`20–32` concurrent players** (partitioned by `world_shard_id` for future horizontal sharding).

### 12.2 Network Interest Management (AOI) `[CONFIRMED]` / `[PROPOSED]`
- **Spatial Hash Grid:** `64 m × 64 m` server cells.
  - `0–40 m` (Near): Players `15–20 Hz`, vehicles `20 Hz`, NPCs/active props `10 Hz`.
  - `40–120 m` (Mid): Players `5–8 Hz`, vehicles `8 Hz`, NPCs `2–4 Hz`.
  - `120–250 m` (Far): Players/vehicles `1–2 Hz` silhouette sync; structures/trees synced on delta/chunk enter only.
- **Transport:** ENet over UDP (unreliable sequenced transforms; reliable ordered RPCs for inventory, building, damage, trees, auth).
- **Edge Cases:** `15 s` combat-log ghost on abrupt disconnect; atomic DB transactions for transfers/looting; `30 s` reconnect resume token across Wi-Fi ↔ cellular switches.

### 12.3 Staged Multiplayer Validation Milestones `[CONFIRMED]`
Progression to the next player cap — or expanding the map from `1,024 m²` to `4,096 m²` — is **strictly blocked** until written performance evidence passes the current milestone:

| Milestone | Concurrent Clients | Primary Validation Focus | Mandatory Performance Evidence Required |
|---|---|---|---|
| **M1** | **`2` clients** | Auth/JWT, ENet connect, transform sync, shared UTC weather/time, reconnect token, restart persistence | Server/client logs, RTT/loss trace, DB persistence diff across full reboot |
| **M2** | **`8` clients** | `64 m` AOI culling correctness, atomic inventory/loot/building ops, PvP hit rewind, NPC proximity tiers | Tick-time distribution (`p50/p95/p99`), KB/s per client, server RAM/CPU RSS, dupe-test log |
| **M3** | **`16` clients** | Mixed combat, construction, tree felling, and vehicles under simulated `120–150 ms` ping / `2%` loss + real CGNAT | CPU saturation profile, DB dirty-write latency, client FPS/thermal log with 8+ visible actors |
| **M4** | **`20–32` clients** | Full Alpha shard cap `45–60 min` soak test (weather shifts, combat, bases, vehicles, churn) | Sustained `20 Hz` tick (`p99 ≤ 40 ms`), zero crash/dupe report, Redmi Note 7 Pro FPS/RSS soak report, measured egress projection |

---

## 13. Photo Mode
- **Mandatory Requirements:** `[CONFIRMED]`
  - Hides **ALL** HUD elements: health, survival bars, minimap, inventory, crosshair, interaction prompts, notifications, quest/lore markers, and nameplates.
  - Camera movement (orbit/dolly), pan/tilt, zoom, and adjustable FOV (`30°–95°`).
  - Optional Depth of Field (DOF), exposure (`-2.0` to `+2.0 EV`), color filters (*Natural*, *Bleak Overcast*, *Warm Dusk*, *Monochrome Film*, *Cold Mist*), optional grain/vignette.
  - Keeps **player character visible in TPP** (auto-transitions from FPP if entered there).
  - **Does NOT pause the live shared multiplayer world.**
- **Safety & Anti-Exploit Guards:** `[PROPOSED]` Camera raycast collides with walls/terrain and tethers within `6–10 m` of player; taking significant damage immediately exits Photo Mode and restores HUD; captures save via zero-permission Android `MediaStore` (Play Policy compliant).

---

## 14. Resource Download Architecture (DLC / CDN)

### 14.1 Core Principles & Online Disclaimer `[CONFIRMED]`
- Thin initial APK/AAB (`< 80–120 MB` target `[PROPOSED]`): engine runtime, UI/auth, bootstrapper, patcher.
- Post-install versioned, compressed bundles with hash verification, resumable downloads, differential updates, local caching, compatibility checks, and storage management UI.
- **Explicit Notice:** Cached assets save bandwidth and load times only — **asset caching MUST NEVER be presented as offline multiplayer** `[CONFIRMED]`.

### 14.2 Signed Manifest Schema `[PROPOSED]`
```json
{
  "manifest_generation_id": 1,
  "min_client_version": "0.1.0",
  "target_client_version": "0.1.0",
  "engine_format": "godot_4_pck_zstd",
  "texture_tier": "astc_mid",
  "created_utc": "2027-01-15T00:00:00Z",
  "bundles": [
    {
      "id": "core_shared",
      "generation": 1,
      "required": true,
      "url": "https://cdn.example.invalid/gen1/core_shared.pck.zst",
      "compressed_bytes": 42100480,
      "uncompressed_bytes": 68912000,
      "sha256": "<64-hex-chars>",
      "delta_from_sha256": null
    }
  ]
}
```
Signed with **`Ed25519`** (public key embedded in client APK). Tampered manifests are rejected before any URL is contacted.

### 14.3 Atomic Updates, Rollback & Interrupted-Update Recovery `[PROPOSED]`
No bundle set is ever mounted partially mixed across incompatible `manifest_generation_id` values.

- **On-Device Directory Layout:**
  - `bundles/active/` — Immutable, verified active generation currently mounted by the client.
  - `bundles/previous/` — Last-known-good complete generation retained as rollback target.
  - `bundles/staging/` — Isolated temporary workspace for `.part` downloads, delta reconstruction, and decompression.
  - `manifest.active.json`, `manifest.previous.json`, `manifest.staging.json`.
  - `update.journal.json` — Write-ahead state machine log persisted atomically (write temp → `fsync` → rename).

- **Atomic Commit Protocol:**
  1. `PRECHECK`: Verify `Ed25519` signature, `min/target_client_version`, and free disk (`staging_compressed + staging_uncompressed + 25% scratch` buffer).
  2. `FETCHING`: Download only missing/changed bundles into `staging/` using HTTP `Range: bytes=<offset>-` on `.part` files (supports optional binary delta patches when `delta_from_sha256` matches local valid pack).
  3. `VERIFYING`: Compute `SHA-256` over every completed compressed archive and reject mismatches immediately.
  4. `UNPACKING`: Decompress Zstd archives inside `staging/` and verify unpacked `.pck` size + header magic/hash.
  5. `COMMITTING`: Write `update.journal.json` (`state = COMMITTING`, `target_gen = N`) → rename `active/` → `previous/` → rename `staging/` → `active/` → atomically rename `manifest.staging.json` → `manifest.active.json`.
  6. `HEALTH_CHECK`: Mount the new generation and execute a lightweight scene/resource probe + server handshake version check.
  7. `COMMITTED`: Record `state = IDLE`, `active_gen = N`. Optionally prune `previous/` only when storage pressure requires it (or keep until next update succeeds).

- **Rollback to Previous Valid Version:**
  - If `VERIFYING`, `UNPACKING`, `COMMITTING`, `.pck` mounting, or `HEALTH_CHECK` fails, the updater **automatically reverts** `active/` ↔ `previous/` (restoring `manifest.previous.json`), clears broken files in `staging/`, logs the error code, and boots cleanly on the last-known-good generation (or blocks multiplayer entry with a clear update-required prompt if server mandates the new generation).

- **Recovery from Interrupted Updates (Process Kill / Power Loss / Drop):**
  - On every launch, inspect `update.journal.json` **before mounting any pack**:
    - Crash in `FETCHING` → keep valid `.part` bytes, resume via HTTP `Range` (discard `.part` only if remote `ETag`/hash changed).
    - Crash in `VERIFYING` / `UNPACKING` → wipe partial unpacked outputs in `staging/`, retain verified compressed archive, and re-verify/re-extract cleanly.
    - Crash in `COMMITTING` → detect partial directory swap and **reconstruct a consistent single generation** (prefer complete `active/` else restore `previous/`), wiping corrupt leftovers before boot.

### 14.4 Prototype vs. Production CDN Feasibility
- **Prototype / Closed Alpha:** Small `.pck.zst` bundles hosted via GitHub Releases (`< 2 GiB` per file) for small tester counts.
- **Production:** Dedicated object storage + CDN with budget alerts, cache headers, and rate limiting (see Section 17).

---

## 15. Technical Architecture

### 15.1 Separation of Concerns `[CONFIRMED]`
**Supabase alone MUST NOT act as a high-frequency authoritative multiplayer game server.** Account/DB services and realtime authoritative simulation remain strictly separate.

```text
+-------------------------------------------------------------------+
|                   ANDROID GAME CLIENT (ARM64)                     |
|  Godot 4.x [PROPOSED] (gl_compatibility pending device test)      |
|  + Atomic .pck Updater / Rollback + Touch UI + Photo Mode         |
+-----------+-------------------------+-------------------+---------+
            | HTTPS (REST/JSON)       | UDP / ENet (20Hz) | HTTPS Range
            v                         v                   v
+-----------------------+  +------------------------+  +------------+
|  AUTH & ACCOUNT SVC   |  | AUTHORITATIVE GAME SRV |  |  CDN / OBJ |
|  (Supabase Auth +     |  | (Headless Dedicated    |  |  STORAGE   |
|   Postgres API)       |  |  Linux Server Process) |  |  (Signed   |
|  - Accounts / JWT     |  |  [HOSTING = UNRESOLVED |  |   manifest |
|  - Bans / Audit Log   |  |   PRODUCTION BLOCKER]  |  |   + .pck)  |
|  - Crash/Telemetry    |  |  - World sim & AOI     |  +------------+
+-----------+-----------+  |  - Combat rewind / AI  |
            |              |  - Vehicles / Weather  |
            |              |  - Tree delta eval     |
            |              |  - Building validation |
            |              +-----------+------------+
            |                          | Internal Pool (SQL / REST)
            v                          v
+-------------------------------------------------------------------+
|              PERSISTENT WORLD DATABASE (PostgreSQL)               |
|  accounts, characters, inventory_items, containers, structures,   |
|  structure_permissions, tree_deltas, vehicles, world_clock,       |
|  factions_state, ban_audit_log                                    |
+-------------------------------------------------------------------+
```

### 15.2 Prototype vs. Production Architecture Scope
| Layer | **Prototype (Phases 0–4)** | **Production Target (Post-Validation)** |
|---|---|---|
| **Game Server** | Time-boxed headless Godot Linux binary for scheduled `2–16` player tests (never GitHub Actions) | Redundant/monitored 24/7 dedicated VPS/bare-metal with auto-restart & automated backups |
| **Database** | Single Supabase Free Postgres instance (manual backups, watch 7-day pause) | Paid/managed Postgres or self-managed VM Postgres with PITR automated backups & alerts |
| **Anti-Cheat / Ops** | Server authority + sanity checks + basic event logs | Automated anomaly alerts, moderation tooling, replay sampling, DDoS mitigation |
| **Crash Reporting** | Local file log + simple HTTP crash sink `[UNRESOLVED]` | Structured crash/ANR pipeline (e.g., Firebase Crashlytics free tier or Sentry) |

### 15.3 Current AI Studio Workspace Role `[UNRESOLVED]`
This workspace is a native Android **Kotlin / Jetpack Compose** template — not a 3D game engine editor. Recommendation remains moving game implementation into a **dedicated Godot 4 GitHub repository** built via GitHub Actions, using AI Studio for specs, GDScript/shaders, backend SQL, and CI workflows.

---

## 16. Mobile Performance Strategy

### 16.1 Target Device Reference & Renderer Validation Status
- **Target Device:** Redmi Note 7 Pro — Android 10, ARM64, Snapdragon 675 SoC (octa-core: 2× Kryo 460 Gold + 6× Kryo 460 Silver), **Adreno 612 GPU**, ~5.5 GB OS-reported RAM `[CONFIRMED]`.
- **Thread Cap:** Honor the brief's conservative **4-core active budget** for thermal/OS margin `[CONFIRMED]`.
- **Performance Goal:** **`30 FPS`** initial target, **strictly subject to real-device profiling** `[CONFIRMED]`.
- **Renderer Status (`gl_compatibility` / OpenGL ES 3.0):** **`[PROPOSED — PENDING REAL-DEVICE VALIDATION]`**.
  - *Rationale:* Reported Adreno 612 Android 10 Vulkan driver defects make Godot 4's `mobile` (Vulkan) renderer higher risk on stock Android 10 firmware. However, **`gl_compatibility` stability and frame times on the Redmi Note 7 Pro are NOT proven until physically tested in Phases 0 and 2.** Do not assume compatibility or 30 FPS performance prior to device logs.

### 16.2 Explicit Quality Tiers `[PROPOSED]`
| Setting | **Low / Baseline (Note 7 Pro Target — 30 FPS)** | **Medium (Mid-Range Android 11+)** | **High (Flagship SoC)** |
|---|---|---|---|
| **Renderer** | ES 3.0 `gl_compatibility` *(pending test)* | ES 3.0 *(or Vulkan opt-in after test)* | Vulkan Mobile *(once validated)* |
| **Render Scale** | `0.70–0.75×` (dynamic floor `0.60×`) | `0.85×` | `1.0×` native |
| **Frame Cap** | `30 FPS` (`33.3 ms` budget) | `30–45 FPS` | `60 FPS` |
| **Shadow Maps** | 1 cascade (`1024 px`), static bake where possible | 2 cascades (`1024 px`) | 2–3 cascades (`2048 px`) |
| **Draw Distance / Fog** | `160 m` geometry + dense fog mask | `280 m` | `450 m` |
| **Vegetation & LOD** | Aggressive LOD1/2, billboards `> 45 m`, minimal grass | Moderate grass & sway | Full foliage density |
| **Post-FX** | Tonemapping + fog + basic color grade (DOF **Photo Mode only**) | + Subtle bloom | + Bloom + screen-space FX |
| **Texture Cap** | `512–1024 px` (`ETC2` / `ASTC 6×6`) | `1024 px` (`ASTC 4×4`) | `1024–2048 px` (`ASTC 4×4`) |

### 16.3 Provisional Budgets (Must Be Validated On-Device) `[PROPOSED]`
- **Frame Time (`33.3 ms`):** CPU scripts `≤ 7 ms` · Physics `≤ 4 ms` · Cull/Prep `≤ 6 ms` · GPU Render `≤ 13 ms` · Audio/Net/Margin `≥ 3 ms`.
- **Peak App Memory (RSS):** Hard target **`≤ 2.0–2.2 GB`** (MIUI kills high-RSS apps aggressively on 5.5 GB devices).
- **Geometry & Draw Calls:** `≤ 120k–180k` tris/frame · `≤ 250–350` draw calls/frame via static batching, atlases, `MultiMesh`, frustum + occlusion culling, and `24`-body awake physics cap.
- **4-Core Allocation:** Core 0 Main/UI/Render submit · Core 1 Physics + Streaming ScenePrep · Core 2 Net + Audio · Core 3 Async Zstd decompression + IO.

---

## 17. ₹0 Development and Hosting Feasibility (Prototype vs. Production)

### 17.1 Service Audit — Separating Signup, Free Allowance & Ongoing Costs
| Function / Provider | Card Required for Signup? | Free Allowance (Do NOT Assume Permanent) | Ongoing Production Cost Risks | **Prototype Verdict** | **Production Verdict** |
|---|---|---|---|---|---|
| **GitHub Actions (CI Build Only)** | No | Public: unlimited std Linux runners. Private: `~2,000 min/mo` (`$12` credit) + `500 MB` shared artifact storage. | Private overages billed per min/GB if billing added; **NEVER usable as a persistent game server**. | **Viable (₹0)** | **CI Build Only (Viable)** |
| **Supabase Free (Auth + DB)** | No | `500 MB` Postgres, `50k` MAUs, `5 GB` egress, `1 GB` storage; **pauses after 7 days inactivity**; no auto-backups. | Pro plan required to eliminate pausing, add backups, and scale egress/connections. | **Viable (₹0, no card)** | **Paid Tier Needed** |
| **GitHub Releases (Test Bundles)** | No | `< 2 GiB`/asset, `1,000` assets/release; no published hard CDN SLA. | Rate-limiting / ToS risk if used as commercial live CDN. | **Viable (Closed Alpha)** | **NOT Viable** |
| **Backblaze B2 (Object Storage)** | **No-card signup** may be available for basic account testing *(verify live region/account rules)* | **`[UNRESOLVED — DO NOT ASSUME 10 GB FREE]`** Free-tier storage caps change by vendor policy and must be verified against live official pricing before relying on any free gigabytes. | **Pay-as-you-go ongoing costs** apply for stored GB-months, direct egress beyond any eligible allowance, partner-CDN routing terms, and Class D API calls; **patch-day spikes can create real bills**. | **Verify Live Terms Before Use** | **Paid/Budgeted Cost Expected** |
| **Cloudflare R2 (Object Storage)** | **Yes (card required)** | Current published tier lists `10 GB` storage, `0` egress fees, capped Class A/B ops *(verify live terms)* | Overages apply above storage/ops caps; risk if endpoints are abused without rate limits. | **Conditional (needs card)** | **Low-Cost / Budgeted (needs card)** |
| **Oracle Cloud Always Free (ARM64 VPS)** | **Yes (physical credit/debit card required; rejects virtual/prepaid)** | Published new-tenancy cap: `2 OCPUs`, `12 GB RAM`, `200 GB` storage, `10 TB` egress *(subject to capacity & idle reclamation)* | Idle VM reclamation, "Out of Host Capacity" errors, single-region SPOF, no SLA on Free tier. | **Viable ONLY if card accepted** | **Not Guaranteed (No SLA; Plan Paid VPS)** |
| **Fly.io** | **Yes (card required)** | `$5/mo` waived credit | Exceeding `$5` bills full usage from `$0`; limited RAM for 3D physics. | **Risky for strict ₹0** | **Paid Tier Needed** |
| **Render Free / Free Web Hosts** | No | Sleeping HTTP containers; **no raw UDP**. | Cannot host stateful real-time UDP game loops. | **NOT Viable** | **NOT Viable** |

### 17.2 Hard Feasibility Conclusions
- **Prototype Build & Design (₹0, no PC, no card):** **FEASIBLE** — Godot 4 + GitHub Actions CI + Supabase Auth/DB (dev) + GitHub Releases (small alpha drops).
- **24/7 Authoritative Multiplayer Hosting (₹0, no card):** **`[UNRESOLVED — PRODUCTION BLOCKER]`**. No reliable always-on public UDP server host operates indefinitely with zero card verification and zero cost. **GitHub Actions MUST NOT be abused or repurposed as a game server.**
- **Production Operations (₹0):** **NOT FEASIBLE.** Launching a persistent open-world multiplayer game with indefinite player structures, backups, CDN patches, and DDoS/ops reliability requires a real recurring infrastructure budget once moving past closed prototyping.

---

## 18. Engine and Licensing Assessment

### 18.1 Unity 6 LTS (URP) — Blocked for Phone-Only Legitimate Workflow
- **License Tier:** Unity Personal is free under `$200K USD` annual revenue/funding.
- **Confirmed Blockers (No PC, Legitimate ₹0):**
  1. No native headless serial activation for Personal tier; GameCI workarounds require generating a machine-locked **`.ulf` file via desktop Unity Hub** (impossible without a PC).
  2. `.ulf` files expire periodically and 2FA complicates automated renewal.
  3. Unity Software Terms restrict running Personal Editor seats on remote cloud CI servers intended for Pro/Build Server plans.
- **Verdict:** **REJECTED.** Do not bypass software licensing.

### 18.2 Engine Alternatives Comparison
| Engine | License | Phone-Only GitHub Actions CI | Dedicated Headless Server | Mobile ES 3.0 Fit | Prototype / Production Verdict |
|---|---|---|---|---|---|
| **Unity 6 LTS (URP)** | Free (<$200k), restrictive CI ToS | **BLOCKED** (local Hub `.ulf`) | Supported, heavy RAM | High | **NO (Licensing/CI blocker)** |
| **Godot 4.x** | **MIT (Free, zero royalties, zero keys)** | **EXCELLENT** (Linux headless binary + templates) | **EXCELLENT** (`--headless` Linux export) | **Pending real-device validation** (`gl_compatibility`) | **PRIMARY `[PROPOSED]`** |
| **Unreal Engine 5** | Free (<$1M), 5% royalty after | **IMPOSSIBLE** on free hosted runners (>100 GB) | Strong, very heavy RAM | Too heavy for Note 7 Pro | **NO (Hardware & CI blocker)** |
| **Defold** | Source-available, free | **EXCELLENT** (`bob.jar`) | Community extensions only | Lightweight 3D (limited open-world tooling) | **Fallback only** |
| **Custom Kotlin/C++** | Open source | Good (Gradle) | Build entire engine/server from scratch | Full control | **NO (Scope blocker)** |

- **MIT Attribution Requirement:** Include Godot's MIT notice and all third-party asset/plugin licenses in the in-game *Credits / Licenses* screen.
- **GDScript First:** `[PROPOSED]` Preferred over C#/.NET for smaller ARM64 APKs, simpler CI, and clean `.pck` patch bundles.

---

## 19. Complete Development Roadmap (Prototype → Alpha Validation)

Each phase stays small enough for **phone-only AI-assisted GitHub Actions iteration**. No phase starts before its dependencies and gate pass.

| Phase | Objective | Scope Classification | Required Systems & Deps | Deliverables | Testing Criteria / Evidence | Key Risks | Completion Checklist |
|---|---|---|---|---|---|---|---|
| **0. Repo & CI Bootstrap** | Lock stack & produce first signed ARM64 APK in CI | Prototype | Godot 4 skeleton, `gl_compatibility` config, GitHub Actions, keystore secrets | Empty dark test APK on GitHub Release + live FPS/RAM overlay | Physical install/boot on Redmi Note 7 Pro; record real ES 3.0 driver behavior | SDK/JDK mismatch; slow template downloads; **untested Adreno 612 ES 3.0 behavior** | [ ] Stack locked [ ] Signed APK built [ ] Real-device ES 3.0 test logged |
| **1. Player & Dual Camera** | Tactile FPP/TPP movement in greybox yard | Prototype | Capsule controller, 3-finger touch HUD (`48dp+`), spring-arm TPP, locomotion states *(Dep: P0)* | Greybox test yard w/ slopes, vaults, water basin | Multi-touch works smoothly; zero wall clip; real-device FPS recorded | Multi-touch conflict; TPP corner clip | [ ] 3-finger touch OK [ ] FPP↔TPP clean [ ] Stamina/coyote jump OK |
| **2. Streaming & Weather** | Validate `1,024 m × 1,024 m` (`4×4` × `256 m`) seamless streaming & perf ceiling | Prototype | `3×3` Ring 0 + clamped Ring 1, LOD/HLOD, `MultiMesh`, UTC weather/time, quality tiers *(Dep: P1)* | Mini forest, road, town block, industrial exterior (`1.05 km²`) | Normal traversal has zero visible loading screens; `< 50 ms` hitch; `≤ 2.2 GB` RSS; 15-min soak profile | Shader compile stutter on Adreno 612; sync load freeze | [ ] Async load proven [ ] Real-device profile logged [ ] Tiers scale cleanly |
| **3. Physics & Photo Mode** | Loose-object physics caps + live Photo Mode | Prototype | `InteractableProp` (pickup/carry/drop/throw), pool, `24`-body cap; full HUD-hide Photo Mode *(Dep: P2)* | Interactive yard + zero-permission MediaStore photo capture | 40 dropped props ≤ 24 awake; 100% HUD hidden; world stays live; wall collision tether | Tunneling; DOF GPU cost on Adreno 612 | [ ] No physics spike [ ] HUD 100% hidden [ ] MediaStore save OK |
| **4. Auth & Net Spine (M1–M2)** | Authoritative headless server + DB persistence (**2 → 8 clients**) | Prototype (24/7 prod host still **BLOCKED**) | Supabase Auth JWT, Godot headless Linux server, ENet UDP, `64 m` AOI, Postgres schema *(Dep: P2–3 + non-CI test host)* | Synced players, shared UTC weather, reconnect token, reboot persistence | **Pass Gate M1 (`2` clients) & M2 (`8` clients)** w/ written logs/tick histograms | **24/7 hosting blocker**; Indian cellular CGNAT UDP drops | [ ] M1 evidence passed [ ] M2 evidence passed [ ] Reboot persistence OK |
| **5. Survival, Craft & Trees** | Survival loop, crafting, classless skills & deterministic trees | Prototype | Atomic inventory, survival stats, benches, durability, 6 skills, deterministic natural trees + `tree_deltas` *(Dep: P4)* | Chop/fall/replant, cook/purify, craft/repair, natural aged forest | Natural forest shows mixed ages Day 1 (0 DB rows); planted sapling advances via UTC; zero dupes | DB write spam; sync race bugs | [ ] Atomic ops proven [ ] Deterministic ages verified [ ] No busywork drain |
| **6. Persistent Construction** | Snap-grid bases, permissions & indefinite persistence | Prototype → Alpha | `3 m` grid, POI/road buffers, PIN/allowlist, HP/repair, persistent containers *(Dep: P5)* | Lockable shelters/storage/benches surviving restarts forever | Unauthorized player blocked; HP/loot survive reboot; zero auto-deletion logic | Base draw-call spikes; spam griefing | [ ] Reboot persistence OK [ ] Server locks enforced [ ] No inactivity wipe |
| **7. Combat & Factions** | Human factions, PvP, AI tiers & looting | Prototype → Alpha | Hit rewind (`≤250 ms`), jams/armor, 3-tier NPC AI, `30 min` corpse bag *(Dep: P5–6)* | Faction compounds + PvP/PvE gunplay/melee | Fair hits at `120 ms`; AI dormant `>150 m`; zero supernatural entities | Touch-aim frustration; server AI CPU | [ ] Server-auth damage [ ] Distance AI tiers OK [ ] Death drop/respawn OK |
| **8. Vehicles** | Drivable, repairable, persistent vehicles | Prototype → Alpha | Pickup + dirtbike, `20 Hz` server raycast physics, fuel, damage, trunk, locks *(Dep: P6–7)* | Drive w/ passenger, refuel via jerrycan, repair & stash cargo | Park/trunk/damage persist across restart; sync clean at `150 ms` ping | Tunneling; passenger jitter | [ ] Driver prediction OK [ ] Trunk persists [ ] Fuel/damage synced |
| **9. Atomic CDN Updater** | Thin APK + atomic resource-pack updates, rollback & recovery | Alpha → Prod Prep | Split `.pck.zst`, `Ed25519` manifest, staging/active/previous layout, `update.journal.json`, Storage UI *(Dep: P2–8)* | `< 120 MB` APK fetching/updating packs with atomic swap & rollback | Kill app during fetch/unpack/commit → clean recovery; bad byte → auto-rollback to `previous/`; delta-only fetch | Partial swap corruption; disk exhaustion; **unverified B2 ongoing costs** | [ ] Atomic swap & rollback tested [ ] Recovery journal tested [ ] Online disclaimer visible |
| **10. Alpha Hardening (M3–M4)** | Scale validation (`16` → `20–32` clients) before `4,096 m²` expansion | Alpha Gate (Pre-Production) | Crash/FPS telemetry, `45–60 min` soak, security/cheat audit, MIT & Play Policy review *(Dep: P0–9)* | Stable Alpha APK + **M3/M4 evidence report** + production hosting budget plan | **Pass Gate M3 (`16`) & M4 (`20–32`)**; sustained ~30 FPS target check; zero critical crashes/dupes | Base clutter; DB/CPU saturation; **no funded 24/7 prod server** | [ ] M3 evidence passed [ ] M4 evidence passed [ ] Prod Go/No-Go recorded |

---

## 20. Technical Risks Register & Unresolved Decisions

### 20.1 Technical Risks Register
| Risk | Scope | Severity | Impact | Mitigation / Action |
|---|---|---|---|---|
| **24/7 Authoritative Multiplayer Hosting (No Card / ₹0)** | **Production** | **CRITICAL (BLOCKER)** | Without an always-on UDP VPS (card-verified free tier or paid host), persistent public multiplayer cannot launch. GitHub Actions is prohibited as a server. | Use time-boxed non-CI test servers during prototyping; secure funded VPS or eligible card-verified host before public launch. |
| **No PC for 3D Authoring** | Proto & Prod | **Critical** | Manual sculpting of towns/interiors from a phone is slow and error-prone. | Use procedural heightmaps, rule-based biome scattering, and reusable modular prefab POIs. |
| **Unvalidated Godot 4 `gl_compatibility` on Adreno 612** | Proto & Prod | **High** | Real Android 10 ES 3.0 driver bugs, shader stalls, or GPU bottlenecks could invalidate assumptions. | Treat Phase 0/2 physical Redmi Note 7 Pro test as hard gate before investing in heavy visual assets. |
| **Unverified Storage / CDN Free Allowances & Ongoing Costs** | Alpha & Prod | **High** | Assuming Backblaze B2 (or any provider) has permanent free 10 GB / free egress creates surprise patch-day bills. | Verify live vendor pricing before signup; separate no-card signup from production budgets; add strict rate limits & spend caps. |
| **Indefinite Base Persistence (No Auto-Delete)** | Alpha & Prod | **High** | Abandoned structures accumulate indefinitely, hurting draw calls, traversal, and DB size. | Strict POI/road exclusion buffers, piece-per-account caps, compact binary records, chunked mesh batching, raidable destruction. |
| **Atomic Update & Disk Space Failure on Budget Phones** | Alpha & Prod | **Medium–High** | Mid-update kills or low storage can brick installed packs and force full re-downloads. | Enforce `active/staging/previous` atomic swap + `update.journal.json` recovery + upfront free-space checks. |
| **Natural Forest Long-Term Depletion** | Prod | **Medium** | If natural dead trees never regenerate saplings, untouched regions could eventually stand fully dead/empty over real years. | Decide natural succession/seed-drop rule before Phase 5 (Section 20.2). |
| **GitHub Actions Private Repo Limits** | Proto | **Medium** | Private repos cap at `~2,000 min/mo` and `500 MB` shared artifact storage. | Store APK artifacts in GitHub Releases; cache Godot export templates; evaluate public vs private repo. |
| **Realistic CC0 Assets at ₹0** | Proto & Prod | **High** | Consistent realistic PBR art, rigs, animations, and foley are scarce at ₹0. | Maintain strict CC0/permissive license registry; replace greybox placeholders only with verified assets. |
| **Indian Mobile CGNAT / UDP Drops** | Proto & Prod | **Medium–High** | Carrier NAT may drop or rotate UDP ports. | Validate ENet keepalives + `30 s` reconnect tokens on real Jio/Airtel 4G/5G during M1–M3. |

### 20.2 Master Decision Table (Must Be Resolved Before Phase 0 / Production)
| ID | Decision Topic | Status | Options / Current Recommendation | Gate Needed By |
|---|---|---|---|---|
| **D1** | **Engine & Primary Repo** | `[UNRESOLVED]` | Confirm **Godot 4.x (`gl_compatibility` pending device test)** in a dedicated GitHub repo built via GitHub Actions (keep this Kotlin/Compose workspace as spec/companion shell only). | **Before Phase 0** |
| **D2** | **GitHub Repo Visibility** | `[UNRESOLVED]` | Public repo (unlimited free Linux CI minutes) vs Private repo (`~2,000 min/mo` limit). | **Before Phase 0** |
| **D3** | **Screen Orientation** | `[UNRESOLVED]` | Confirm **landscape-locked** (recommended for dual-stick 3D FPP/TPP). | **Before Phase 0** |
| **D4** | **Initial Alpha Map Dimensions** | `[UNRESOLVED]` | Confirm **`1,024 m × 1,024 m` (`4×4` × `256 m` sectors)** scaling to `4,096 m × 4,096 m` (`16×16` sectors) post-M4. | **Before Phase 2** |
| **D5** | **24/7 Authoritative Server Hosting** | **`[UNRESOLVED — PRODUCTION BLOCKER]`** | (a) Physical card for Oracle Cloud Always Free (no SLA), (b) Budgeted paid VPS for production, or (c) Time-boxed dev-only test host (prototyping only; **never GitHub Actions**). | **Prototype: Before Phase 4 · Prod: Hard Launch Blocker** |
| **D6** | **CDN / Object Storage Provider & Budget** | `[UNRESOLVED]` | Alpha: GitHub Releases. Production: verify live pricing for Backblaze B2 (do **not** assume 10 GB free), Cloudflare R2 (card required), or budgeted CDN before locking. | **Before Phase 9** |
| **D7** | **Natural Tree Regeneration Rule** | `[UNRESOLVED]` | Dead standing trees remain forever until felled vs rare deterministic/seeded sapling succession over long real-world periods. | **Before Phase 5** |
| **D8** | **PvP, Loot & Base Rules** | `[UNRESOLVED]` | (a) Full backpack drop vs `1–2` slot secure pouch; (b) 24/7 offline raiding vs raid windows; (c) Lockable breakable vehicles vs owner-only lock; (d) TPP corner-peek policy; (e) Zero skill XP loss on death. | **Before Phases 6–8** |
| **D9** | **FPP Camera Rig & Crash Telemetry** | `[UNRESOLVED]` | Separate FPP viewmodel (cheaper) vs unified true-FPP rig; lightweight self-hosted crash sink vs Firebase Crashlytics. | **Before Phase 1 / Phase 10** |
| **D10** | **Realistic Asset Sourcing Pipeline** | `[UNRESOLVED]` | Confirm verified CC0/permissive asset libraries for post-greybox visuals and audio. | **Before Phase 2 visuals** |

---

*End of AFTERLANE Master Game Design Foundation (`v1.1`). No game code, assets, backend resources, or Phase 0 tasks have been started.*
