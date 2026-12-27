class_name SurvivalState
extends RefCounted

## Single-session local survival state for the Phase 3 vertical slice.
## No multiplayer, cloud sync, or persistent server simulation is implemented here.

var health: float = 100.0
var stamina: float = 100.0
var hunger: float = 92.0
var thirst: float = 88.0

var wood: int = 1
var scrap: int = 0
var rations: int = 1
var water: int = 1
var medkits: int = 0
var total_collected: int = 0

var campfire_lit: bool = false
var is_near_fire: bool = false
var is_exhausted: bool = false

const HUNGER_DRAIN_PER_SEC: float = 0.16
const THIRST_DRAIN_PER_SEC: float = 0.22
const STAMINA_DRAIN_SPRINT: float = 17.0
const STAMINA_REGEN_IDLE: float = 14.0
const STAMINA_REGEN_WALK: float = 6.0
const STARVE_DAMAGE_PER_SEC: float = 1.2
const CAMPFIRE_HEAL_PER_SEC: float = 0.8

func update(delta: float, is_moving: bool, is_sprinting: bool, player_xz: Vector2) -> bool:
	## Returns true if player is actively allowed to sprint this tick.
	var can_sprint: bool = is_sprinting and is_moving and not is_exhausted and stamina > 0.5
	if can_sprint:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN_SPRINT * delta)
		if stamina <= 0.1:
			is_exhausted = true
	else:
		var regen: float = STAMINA_REGEN_WALK if is_moving else STAMINA_REGEN_IDLE
		stamina = minf(100.0, stamina + regen * delta)
		if is_exhausted and stamina >= 22.0:
			is_exhausted = false

	hunger = maxf(0.0, hunger - HUNGER_DRAIN_PER_SEC * delta)
	thirst = maxf(0.0, thirst - THIRST_DRAIN_PER_SEC * delta)

	var fire_dist: float = player_xz.distance_to(WorldLayout.CAMPFIRE_POS)
	is_near_fire = campfire_lit and fire_dist <= WorldLayout.CAMPFIRE_WARMTH_RANGE

	if hunger <= 0.0 or thirst <= 0.0:
		health = maxf(0.0, health - STARVE_DAMAGE_PER_SEC * delta)
	elif is_near_fire and health < 100.0 and hunger > 30.0 and thirst > 30.0:
		health = minf(100.0, health + CAMPFIRE_HEAL_PER_SEC * delta)

	return can_sprint

func collect_pickup(p_type: int) -> String:
	total_collected += 1
	match p_type:
		0:
			wood += 2
			return "+2 Wood Scrap"
		1:
			scrap += 2
			return "+2 Salvage Metal"
		2:
			rations += 1
			return "+1 Ration Pack"
		3:
			water += 1
			return "+1 Water Canteen"
		4:
			medkits += 1
			return "+1 Medkit"
		_:
			return "Collected item"

func use_ration() -> String:
	if rations <= 0:
		return "No rations in bag"
	if hunger >= 99.0:
		return "Not hungry"
	rations -= 1
	hunger = minf(100.0, hunger + 28.0)
	return "Ate Ration (+28 Food)"

func use_water() -> String:
	if water <= 0:
		return "No water in bag"
	if thirst >= 99.0:
		return "Not thirsty"
	water -= 1
	thirst = minf(100.0, thirst + 32.0)
	return "Drank Water (+32 Water)"

func use_medkit() -> String:
	if medkits <= 0:
		return "No medkits in bag"
	if health >= 99.0:
		return "Health already full"
	medkits -= 1
	health = minf(100.0, health + 30.0)
	return "Used Medkit (+30 HP)"

func toggle_campfire() -> String:
	if campfire_lit:
		campfire_lit = false
		return "Campfire extinguished"
	if wood <= 0:
		return "Need 1 Wood to light fire"
	wood -= 1
	campfire_lit = true
	return "Campfire lit (-1 Wood)"
