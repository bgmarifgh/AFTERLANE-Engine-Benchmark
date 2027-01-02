class_name NaturalNoise
extends RefCounted

## AFTERLANE Phase 9 — Deterministic Pure-GDScript 2D Noise Utilities
## Zero heap allocations per sample; fast enough for 64-sector terrain & biome generation.
## Provides quintic-smoothed value noise, fBM, ridged multifractal, and domain-warped fBM
## so hills, valleys, rocky ridges, meadows, and forest groves flow seamlessly across sectors.

static func hash_2d(ix: int, iz: int, seed_val: int = 0) -> float:
	var h: int = ((ix * 374761393) + (iz * 668265263) + (seed_val * 1442695041)) & 0x7FFFFFFF
	h = ((h ^ (h >> 13)) & 0x7FFFFFFF) * 1274126177
	h = h & 0x7FFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0x7FFFFFFF) / 2147483647.0

static func value_2d(x: float, z: float, seed_val: int = 0) -> float:
	var ix: int = int(floor(x))
	var iz: int = int(floor(z))
	var fx: float = x - float(ix)
	var fz: float = z - float(iz)
	# Quintic smoothstep eliminates grid-line derivative creases
	var ux: float = fx * fx * fx * (fx * (fx * 6.0 - 15.0) + 10.0)
	var uz: float = fz * fz * fz * (fz * (fz * 6.0 - 15.0) + 10.0)
	var a: float = hash_2d(ix, iz, seed_val)
	var b: float = hash_2d(ix + 1, iz, seed_val)
	var c: float = hash_2d(ix, iz + 1, seed_val)
	var d: float = hash_2d(ix + 1, iz + 1, seed_val)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uz)

static func signed_2d(x: float, z: float, seed_val: int = 0) -> float:
	return value_2d(x, z, seed_val) * 2.0 - 1.0

static func fbm_2d(x: float, z: float, octaves: int = 4, seed_val: int = 0) -> float:
	var sum: float = 0.0
	var amp: float = 0.5
	var norm: float = 0.0
	var freq: float = 1.0
	for i in range(octaves):
		sum += value_2d(x * freq, z * freq, seed_val + i * 1013) * amp
		norm += amp
		amp *= 0.5
		freq *= 2.03
	if norm <= 0.0001:
		return 0.5
	return sum / norm

static func ridged_2d(x: float, z: float, octaves: int = 4, seed_val: int = 0) -> float:
	var sum: float = 0.0
	var amp: float = 0.55
	var norm: float = 0.0
	var freq: float = 1.0
	var weight: float = 1.0
	for i in range(octaves):
		var n: float = signed_2d(x * freq, z * freq, seed_val + i * 1571)
		var r: float = 1.0 - absf(n)
		r = r * r * weight
		weight = clampf(r * 1.4, 0.25, 1.0)
		sum += r * amp
		norm += amp
		amp *= 0.5
		freq *= 2.07
	if norm <= 0.0001:
		return 0.0
	return clampf(sum / norm, 0.0, 1.0)

static func warped_fbm_2d(x: float, z: float, warp_amp: float = 0.45, octaves: int = 3, seed_val: int = 0) -> float:
	var wx: float = signed_2d(x * 0.72 + 11.3, z * 0.72 - 7.1, seed_val + 311) * warp_amp
	var wz: float = signed_2d(x * 0.72 - 5.9, z * 0.72 + 17.4, seed_val + 647) * warp_amp
	return fbm_2d(x + wx, z + wz, octaves, seed_val + 907)
