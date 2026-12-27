import { SeededRng } from "./rng";

export const WORLD_SEED = 133742;
export const GROUND_SIZE = 256;
export const PLAYER_BOUND = 126;
export const TREE_COUNT = 500;
export const ROCK_COUNT = 100;
export const TARGET_COUNT = 50;
export const BUILDING_HALF_W = 5.0;
export const BUILDING_HALF_D = 4.0;
export const WALL_THICKNESS = 0.35;
export const DOOR_HALF_W = 1.1;
export const PLAYER_RADIUS = 0.38;
export const INTERACT_RANGE = 3.5;

export interface TreeData {
  x: number;
  z: number;
  scale: number;
  rotY: number;
  radius: number;
}

export interface RockData {
  x: number;
  z: number;
  sx: number;
  sy: number;
  sz: number;
  rotY: number;
  radius: number;
}

export interface TargetData {
  x: number;
  z: number;
  collected: boolean;
}

export interface WallBox {
  cx: number;
  cz: number;
  hx: number;
  hz: number;
}

export class WorldLayout {
  readonly trees: TreeData[] = [];
  readonly rocks: RockData[] = [];
  readonly targets: TargetData[] = [];
  readonly wallBoxes: WallBox[] = [];

  constructor() {
    this.buildWallColliders();
    this.generateWorld();
  }

  private buildWallColliders(): void {
    const t = WALL_THICKNESS;
    const hw = BUILDING_HALF_W;
    const hd = BUILDING_HALF_D;
    this.wallBoxes.push({ cx: 0, cz: -hd, hx: hw, hz: t * 0.5 });
    this.wallBoxes.push({ cx: -hw, cz: 0, hx: t * 0.5, hz: hd });
    this.wallBoxes.push({ cx: hw, cz: 0, hx: t * 0.5, hz: hd });
    const segW = hw - DOOR_HALF_W;
    this.wallBoxes.push({ cx: -(DOOR_HALF_W + segW * 0.5), cz: hd, hx: segW * 0.5, hz: t * 0.5 });
    this.wallBoxes.push({ cx: DOOR_HALF_W + segW * 0.5, cz: hd, hx: segW * 0.5, hz: t * 0.5 });
  }

  private generateWorld(): void {
    const rng = new SeededRng(WORLD_SEED);

    for (let i = 0; i < TREE_COUNT; i++) {
      let x = 0;
      let z = 0;
      for (let tries = 0; tries < 40; tries++) {
        x = rng.rangeFloat(-122, 122);
        z = rng.rangeFloat(-122, 122);
        if (x * x + z * z > 16 * 16) break;
      }
      const scale = rng.rangeFloat(0.75, 1.35);
      const rotY = rng.rangeFloat(0, Math.PI * 2);
      this.trees.push({ x, z, scale, rotY, radius: 0.28 * scale });
    }

    for (let i = 0; i < ROCK_COUNT; i++) {
      let x = 0;
      let z = 0;
      for (let tries = 0; tries < 40; tries++) {
        x = rng.rangeFloat(-122, 122);
        z = rng.rangeFloat(-122, 122);
        if (x * x + z * z > 10 * 10) break;
      }
      const sx = rng.rangeFloat(0.65, 2.0);
      const sy = rng.rangeFloat(0.55, 1.35);
      const sz = rng.rangeFloat(0.65, 2.0);
      const rotY = rng.rangeFloat(0, Math.PI * 2);
      this.rocks.push({ x, z, sx, sy, sz, rotY, radius: Math.max(sx, sz) * 0.72 });
    }

    this.targets.push({ x: -2.4, z: -1.5, collected: false });
    this.targets.push({ x: 2.4, z: -1.5, collected: false });
    for (let i = 0; i < TARGET_COUNT - 2; i++) {
      let x = 0;
      let z = 0;
      for (let tries = 0; tries < 40; tries++) {
        x = rng.rangeFloat(-98, 98);
        z = rng.rangeFloat(-98, 98);
        if (Math.abs(x) > 8.0 || Math.abs(z) > 7.5) break;
      }
      this.targets.push({ x, z, collected: false });
    }
  }

  resolvePlayerCollision(x: number, z: number): { x: number; z: number } {
    let px = Math.max(-PLAYER_BOUND, Math.min(PLAYER_BOUND, x));
    let pz = Math.max(-PLAYER_BOUND, Math.min(PLAYER_BOUND, z));

    for (const box of this.wallBoxes) {
      const closestX = Math.max(box.cx - box.hx, Math.min(box.cx + box.hx, px));
      const closestZ = Math.max(box.cz - box.hz, Math.min(box.cz + box.hz, pz));
      const dx = px - closestX;
      const dz = pz - closestZ;
      const distSq = dx * dx + dz * dz;
      if (distSq < PLAYER_RADIUS * PLAYER_RADIUS) {
        if (distSq < 1e-6) {
          const penX = box.hx - Math.abs(px - box.cx);
          const penZ = box.hz - Math.abs(pz - box.cz);
          if (penX < penZ) {
            px += (PLAYER_RADIUS + penX) * (px >= box.cx ? 1 : -1);
          } else {
            pz += (PLAYER_RADIUS + penZ) * (pz >= box.cz ? 1 : -1);
          }
        } else {
          const dist = Math.sqrt(distSq);
          const push = PLAYER_RADIUS - dist;
          px += (dx / dist) * push;
          pz += (dz / dist) * push;
        }
      }
    }

    for (const tree of this.trees) {
      const minD = PLAYER_RADIUS + tree.radius;
      const dx = px - tree.x;
      const dz = pz - tree.z;
      const distSq = dx * dx + dz * dz;
      if (distSq < minD * minD && distSq > 1e-6) {
        const dist = Math.sqrt(distSq);
        px += (dx / dist) * (minD - dist);
        pz += (dz / dist) * (minD - dist);
      }
    }

    for (const rock of this.rocks) {
      const minD = PLAYER_RADIUS + rock.radius;
      const dx = px - rock.x;
      const dz = pz - rock.z;
      const distSq = dx * dx + dz * dz;
      if (distSq < minD * minD && distSq > 1e-6) {
        const dist = Math.sqrt(distSq);
        px += (dx / dist) * (minD - dist);
        pz += (dz / dist) * (minD - dist);
      }
    }

    return { x: px, z: pz };
  }
}
