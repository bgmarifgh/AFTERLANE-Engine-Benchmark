class_name SeededRng
extends RefCounted

## Bit-exact Mulberry32 PRNG matching the Three.js and Babylon.js TypeScript implementations.
var _state: int

func _init(seed_value: int) -> void:
	_state = seed_value & 0xFFFFFFFF

static func imul32(a: int, b: int) -> int:
	var ua: int = a & 0xFFFFFFFF
	var ub: int = b & 0xFFFFFFFF
	var a_hi: int = (ua >> 16) & 0xFFFF
	var a_lo: int = ua & 0xFFFF
	var b_hi: int = (ub >> 16) & 0xFFFF
	var b_lo: int = ub & 0xFFFF
	var lo: int = a_lo * b_lo
	var mid: int = ((a_hi * b_lo + a_lo * b_hi) & 0xFFFF) << 16
	return (lo + mid) & 0xFFFFFFFF

func next_float() -> float:
	_state = (_state + 0x6D2B79F5) & 0xFFFFFFFF
	var t: int = _state
	t = imul32(t ^ (t >> 15), t | 1)
	t = (t ^ ((t + imul32(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF
	var out: int = (t ^ (t >> 14)) & 0xFFFFFFFF
	return float(out) / 4294967296.0

func range_float(min_val: float, max_val: float) -> float:
	return min_val + (max_val - min_val) * next_float()

static func hash_sector_seed(world_seed: int, sx: int, sz: int) -> int:
	## Deterministic 32-bit sector seed independent of load/unload order.
	var h: int = (world_seed ^ 0x9E3779B9) & 0xFFFFFFFF
	h = imul32(h ^ ((sx + 1024) & 0xFFFFFFFF), 0x85EBCA6B)
	h = h ^ (h >> 13)
	h = imul32(h ^ ((sz + 1024) & 0xFFFFFFFF), 0xC2B2AE35)
	h = h ^ (h >> 16)
	return h & 0xFFFFFFFF

