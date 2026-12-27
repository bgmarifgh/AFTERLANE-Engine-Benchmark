import "./style.css";
import { Engine } from "@babylonjs/core/Engines/engine";
import { Scene } from "@babylonjs/core/scene";
import { TransformNode } from "@babylonjs/core/Meshes/transformNode";
import { MeshBuilder } from "@babylonjs/core/Meshes/meshBuilder";
import { Mesh } from "@babylonjs/core/Meshes/mesh";
import { StandardMaterial } from "@babylonjs/core/Materials/standardMaterial";
import { DynamicTexture } from "@babylonjs/core/Materials/Textures/dynamicTexture";
import { DirectionalLight } from "@babylonjs/core/Lights/directionalLight";
import { HemisphericLight } from "@babylonjs/core/Lights/hemisphericLight";
import { ShadowGenerator } from "@babylonjs/core/Lights/Shadows/shadowGenerator";
import { TargetCamera } from "@babylonjs/core/Cameras/targetCamera";
import { Color3, Color4 } from "@babylonjs/core/Maths/math.color";
import { Matrix, Quaternion, Vector3 } from "@babylonjs/core/Maths/math.vector";
import { SceneInstrumentation } from "@babylonjs/core/Instrumentation/sceneInstrumentation";
import "@babylonjs/core/Lights/Shadows/shadowGeneratorSceneComponent";
import "@babylonjs/core/Meshes/thinInstanceMesh";

import {
  BUILDING_HALF_D,
  BUILDING_HALF_W,
  DOOR_HALF_W,
  GROUND_SIZE,
  INTERACT_RANGE,
  PLAYER_RADIUS,
  WALL_THICKNESS,
  WorldLayout
} from "./worldLayout";
import { BenchPhase, FrameMetrics, downloadJson } from "./metrics";
import { HudInputController } from "./input";

const CYCLE_DURATION = 120;
const WALK_SPEED = 6.0;
const SPRINT_SPEED = 10.0;

function showFatalError(root: HTMLElement, msg: string): void {
  const div = document.createElement("div");
  div.className = "error-banner";
  div.textContent = msg;
  root.appendChild(div);
}

function clamp(v: number, minV: number, maxV: number): number {
  return Math.max(minV, Math.min(maxV, v));
}

function lerp(a: number, b: number, t: number): number {
  return a + (b - a) * t;
}

function makeGridTexture(scene: Scene): DynamicTexture {
  const size = 256;
  const tex = new DynamicTexture("ground-grid", { width: size, height: size }, scene, true);
  const ctx = tex.getContext();
  for (let y = 0; y < 4; y++) {
    for (let x = 0; x < 4; x++) {
      ctx.fillStyle = (x + y) % 2 === 0 ? "#4d5247" : "#454a40";
      ctx.fillRect(x * 64, y * 64, 64, 64);
    }
  }
  ctx.strokeStyle = "#5c6154";
  ctx.lineWidth = 2;
  for (let i = 0; i <= 4; i++) {
    ctx.beginPath();
    ctx.moveTo(i * 64, 0);
    ctx.lineTo(i * 64, size);
    ctx.stroke();
    ctx.beginPath();
    ctx.moveTo(0, i * 64);
    ctx.lineTo(size, i * 64);
    ctx.stroke();
  }
  tex.uScale = 32;
  tex.vScale = 32;
  tex.update(true);
  return tex;
}

function boot(): void {
  const bootStart = performance.now();
  const canvas = document.getElementById("render-canvas") as HTMLCanvasElement;
  const hudRoot = document.getElementById("hud-root") as HTMLElement;

  let engine: Engine;
  try {
    engine = new Engine(canvas, false, {
      powerPreference: "high-performance",
      stencil: false,
      disableWebGL2Support: false
    });
  } catch (err) {
    showFatalError(
      hudRoot,
      `WebGL 2 initialization failed on this browser/device: ${err instanceof Error ? err.message : String(err)}`
    );
    return;
  }

  if (engine.webGLVersion !== 2) {
    showFatalError(hudRoot, "WebGL 2 is not available on this browser/device. Benchmark aborted.");
    engine.dispose();
    return;
  }

  let contextLostCount = 0;
  let contextLostBanner: HTMLDivElement | null = null;
  engine.onContextLostObservable.add(() => {
    contextLostCount++;
    if (!contextLostBanner) {
      contextLostBanner = document.createElement("div");
      contextLostBanner.className = "error-banner";
      contextLostBanner.textContent = "WebGL 2 context lost on this device. Record this event in BENCHMARK_PROTOCOL.md.";
      hudRoot.appendChild(contextLostBanner);
    }
  });
  engine.onContextRestoredObservable.add(() => {
    if (contextLostBanner) {
      contextLostBanner.remove();
      contextLostBanner = null;
    }
  });

  const dpr = Math.min(window.devicePixelRatio || 1, 1.5);
  engine.setHardwareScalingLevel(1 / dpr);

  const scene = new Scene(engine);
  // Match Godot 4 and Three.js right-handed Y-up coordinate system
  scene.useRightHandedSystem = true;
  scene.clearColor = new Color4(0.44, 0.52, 0.58, 1);
  scene.fogMode = Scene.FOGMODE_EXP2;
  scene.fogDensity = 0.0055;
  scene.fogColor = new Color3(0.44, 0.52, 0.58);

  const instr = new SceneInstrumentation(scene);
  instr.captureFrameTime = false;

  const camera = new TargetCamera("tp-camera", new Vector3(0, 4, 20), scene);
  camera.fov = (62 * Math.PI) / 180;
  camera.minZ = 0.2;
  camera.maxZ = 360;

  const hemi = new HemisphericLight("hemi", new Vector3(0, 1, 0), scene);
  hemi.groundColor = new Color3(0.23, 0.25, 0.21);
  hemi.intensity = 0.65;

  const sun = new DirectionalLight("sun", new Vector3(-0.6, -0.7, 0.4), scene);
  sun.position = new Vector3(60, 70, -40);
  sun.intensity = 1.55;
  sun.autoCalcShadowZBounds = false;
  sun.shadowOrthoScale = 0.9;
  sun.shadowMinZ = 1;
  sun.shadowMaxZ = 240;

  let shadowsEnabled = true;
  const shadowGen = new ShadowGenerator(1024, sun);
  shadowGen.useBlurExponentialShadowMap = false;
  shadowGen.usePercentageCloserFiltering = true;
  shadowGen.bias = 0.001;

  const layout = new WorldLayout();
  const metrics = new FrameMetrics();

  // Ground
  const ground = MeshBuilder.CreateGround("ground", { width: GROUND_SIZE, height: GROUND_SIZE, subdivisions: 1 }, scene);
  const groundMat = new StandardMaterial("ground-mat", scene);
  groundMat.diffuseTexture = makeGridTexture(scene);
  groundMat.specularColor = Color3.Black();
  ground.material = groundMat;
  ground.receiveShadows = true;

  // Abandoned building
  const buildingRoot = new TransformNode("building", scene);
  const makeMat = (name: string, hex: string) => {
    const m = new StandardMaterial(name, scene);
    m.diffuseColor = Color3.FromHexString(hex);
    m.specularColor = Color3.Black();
    return m;
  };
  const concreteMat = makeMat("concrete", "#75736b");
  const darkConcreteMat = makeMat("concrete-dark", "#595752");
  const rustMat = makeMat("rust", "#613d2e");
  const woodMat = makeMat("wood", "#6b4f33");

  const addBox = (name: string, w: number, h: number, d: number, x: number, y: number, z: number, mat: StandardMaterial) => {
    const b = MeshBuilder.CreateBox(name, { width: w, height: h, depth: d }, scene);
    b.position.set(x, y, z);
    b.material = mat;
    b.parent = buildingRoot;
    b.receiveShadows = true;
    shadowGen.addShadowCaster(b);
  };

  const h = 3.6;
  const t = WALL_THICKNESS;
  const hw = BUILDING_HALF_W;
  const hd = BUILDING_HALF_D;
  addBox("floor", hw * 2 + 0.4, 0.12, hd * 2 + 0.4, 0, 0.06, 0, darkConcreteMat);
  addBox("back-l", 3.6, h, t, -3.2, h * 0.5, -hd, concreteMat);
  addBox("back-r", 3.6, h, t, 3.2, h * 0.5, -hd, concreteMat);
  addBox("back-b", 2.8, 1.1, t, 0, 0.55, -hd, concreteMat);
  addBox("back-t", 2.8, 1.0, t, 0, h - 0.5, -hd, concreteMat);
  addBox("side-l", t, h, hd * 2, -hw, h * 0.5, 0, concreteMat);
  addBox("side-r", t, h, hd * 2, hw, h * 0.5, 0, concreteMat);
  const segW = hw - DOOR_HALF_W;
  addBox("front-l", segW, h, t, -(DOOR_HALF_W + segW * 0.5), h * 0.5, hd, concreteMat);
  addBox("front-r", segW, h, t, DOOR_HALF_W + segW * 0.5, h * 0.5, hd, concreteMat);
  addBox("front-t", DOOR_HALF_W * 2, 1.3, t, 0, h - 0.65, hd, concreteMat);
  addBox("roof", 11.0, 0.22, 9.0, 0, h + 0.11, 0, rustMat);
  addBox("crate", 1.8, 0.75, 0.9, 0, 0.43, -2.5, woodMat);

  // 500 Trees (Thin Instances: trunks + canopies)
  const trunkMesh = MeshBuilder.CreateCylinder(
    "tree-trunks",
    { diameterTop: 0.4, diameterBottom: 0.56, height: 4.0, tessellation: 6 },
    scene
  );
  trunkMesh.material = makeMat("trunk-mat", "#5c4330");
  trunkMesh.receiveShadows = true;

  const canopyMesh = MeshBuilder.CreateCylinder(
    "tree-canopies",
    { diameterTop: 0.0, diameterBottom: 4.2, height: 5.5, tessellation: 6 },
    scene
  );
  canopyMesh.material = makeMat("canopy-mat", "#2e4a34");
  canopyMesh.receiveShadows = true;

  const trunkMatrices = new Float32Array(layout.trees.length * 16);
  const canopyMatrices = new Float32Array(layout.trees.length * 16);
  const tmpMat = new Matrix();
  const tmpQuat = new Quaternion();
  const tmpScale = new Vector3();
  const tmpPos = new Vector3();

  for (let i = 0; i < layout.trees.length; i++) {
    const tr = layout.trees[i];
    Quaternion.FromEulerAnglesToRef(0, tr.rotY, 0, tmpQuat);
    tmpScale.set(tr.scale, tr.scale, tr.scale);
    tmpPos.set(tr.x, 2.0 * tr.scale, tr.z);
    Matrix.ComposeToRef(tmpScale, tmpQuat, tmpPos, tmpMat);
    tmpMat.copyToArray(trunkMatrices, i * 16);

    tmpPos.set(tr.x, 5.2 * tr.scale, tr.z);
    Matrix.ComposeToRef(tmpScale, tmpQuat, tmpPos, tmpMat);
    tmpMat.copyToArray(canopyMatrices, i * 16);
  }
  trunkMesh.thinInstanceSetBuffer("matrix", trunkMatrices, 16, true);
  canopyMesh.thinInstanceSetBuffer("matrix", canopyMatrices, 16, true);
  trunkMesh.alwaysSelectAsActiveMesh = true;
  canopyMesh.alwaysSelectAsActiveMesh = true;
  shadowGen.addShadowCaster(trunkMesh);
  shadowGen.addShadowCaster(canopyMesh);

  // 100 Rocks (Thin Instances)
  const rockMesh = MeshBuilder.CreateIcoSphere("rocks", { radius: 0.72, subdivisions: 1, flat: true }, scene);
  rockMesh.material = makeMat("rock-mat", "#6a6d70");
  rockMesh.receiveShadows = true;
  const rockMatrices = new Float32Array(layout.rocks.length * 16);
  for (let i = 0; i < layout.rocks.length; i++) {
    const r = layout.rocks[i];
    Quaternion.FromEulerAnglesToRef(0, r.rotY, 0, tmpQuat);
    tmpScale.set(r.sx, r.sy, r.sz);
    tmpPos.set(r.x, r.sy * 0.42, r.z);
    Matrix.ComposeToRef(tmpScale, tmpQuat, tmpPos, tmpMat);
    tmpMat.copyToArray(rockMatrices, i * 16);
  }
  rockMesh.thinInstanceSetBuffer("matrix", rockMatrices, 16, true);
  rockMesh.alwaysSelectAsActiveMesh = true;
  shadowGen.addShadowCaster(rockMesh);

  // 50 Interaction Targets
  const targetIdleMat = makeMat("target-idle", "#e39a2b");
  targetIdleMat.emissiveColor = new Color3(0.42, 0.24, 0.04);
  const targetDoneMat = makeMat("target-done", "#2f8d88");
  targetDoneMat.emissiveColor = new Color3(0.05, 0.22, 0.22);

  const targetMeshes: Mesh[] = layout.targets.map((td, idx) => {
    const m = MeshBuilder.CreateBox(`target-${idx}`, { size: 0.75 }, scene);
    m.position.set(td.x, 0.65, td.z);
    m.material = targetIdleMat;
    shadowGen.addShadowCaster(m);
    return m;
  });

  // Player character
  const player = new TransformNode("player", scene);
  player.position.set(0, 0, 12);
  const body = MeshBuilder.CreateCapsule("player-body", { radius: PLAYER_RADIUS, height: 1.4, tessellation: 8 }, scene);
  body.position.y = 0.85;
  body.material = makeMat("body-mat", "#3d5a70");
  body.parent = player;
  shadowGen.addShadowCaster(body);

  const head = MeshBuilder.CreateSphere("player-head", { diameter: 0.48, segments: 8 }, scene);
  head.position.y = 1.72;
  head.material = makeMat("head-mat", "#c2ad99");
  head.parent = player;
  shadowGen.addShadowCaster(head);

  const visor = MeshBuilder.CreateBox("player-visor", { width: 0.32, height: 0.1, depth: 0.14 }, scene);
  visor.position.set(0, 1.74, -0.2);
  visor.material = makeMat("visor-mat", "#eba32e");
  visor.parent = player;

  let yaw = 0;
  let pitch = (18 * Math.PI) / 180;
  let camDist = 8.5;
  let playerYaw = 0;
  let dayProgress = 0.3;
  let cycleEnabled = true;
  let collected = 0;
  let loadTimeMs = 0;
  let firstFrameDone = false;

  const findNearestTarget = (): number => {
    let best = -1;
    let bestD2 = INTERACT_RANGE * INTERACT_RANGE;
    for (let i = 0; i < layout.targets.length; i++) {
      const td = layout.targets[i];
      if (td.collected) continue;
      const dx = player.position.x - td.x;
      const dz = player.position.z - td.z;
      const d2 = dx * dx + dz * dz;
      if (d2 < bestD2) {
        bestD2 = d2;
        best = i;
      }
    }
    return best;
  };

  const hud = new HudInputController(canvas, hudRoot, "AFTERLANE BENCH · BABYLON.JS (WebGL 2)", {
    onInteract: () => {
      const idx = findNearestTarget();
      if (idx >= 0) {
        layout.targets[idx].collected = true;
        targetMeshes[idx].material = targetDoneMat;
        collected++;
      }
    },
    onToggleCycle: () => {
      cycleEnabled = !cycleEnabled;
      hud.setCycleLabel(cycleEnabled);
    },
    onToggleShadows: () => {
      shadowsEnabled = !shadowsEnabled;
      sun.shadowEnabled = shadowsEnabled;
      hud.setShadowLabel(shadowsEnabled);
    },
    onZoom: (delta) => {
      camDist = clamp(camDist + delta, 4, 16);
    },
    onCameraDrag: (dx, dy) => {
      yaw -= dx * 0.0065;
      pitch = clamp(pitch + dy * 0.0055, (-5 * Math.PI) / 180, (65 * Math.PI) / 180);
    },
    onStartBench: () => {
      metrics.startBenchmark();
      hud.setBenchLabel("Warmup..");
      hud.setStatus("2m warm-up active (excluded from score)");
    },
    onExportJson: () => {
      const gl = engine._gl;
      const payload = {
        engine: "babylonjs",
        renderer: "webgl2",
        webgl_version: gl ? gl.getParameter(gl.VERSION) : "unknown",
        user_agent: navigator.userAgent,
        benchmark_config: {
          seed: 133742,
          ground_m: 256,
          trees: 500,
          rocks: 100,
          buildings: 1,
          targets: 50,
          shadow_map_size: 1024,
          cycle_duration_sec: CYCLE_DURATION,
          dpr_cap: 1.5
        },
        viewport_css: [window.innerWidth, window.innerHeight],
        canvas_px: [canvas.width, canvas.height],
        screen_orientation: window.innerWidth >= window.innerHeight ? "landscape" : "portrait",
        fullscreen: Boolean(document.fullscreenElement),
        device_pixel_ratio_applied: dpr,
        load_time_ms: loadTimeMs,
        js_heap_mib: metrics.getJsHeapMiB(),
        peak_js_heap_mib: metrics.peakHeapMiB,
        draw_calls: instr.drawCallsCounter.current,
        active_indices: scene.getActiveIndices(),
        shadows_enabled: shadowsEnabled,
        targets_collected: collected,
        context_lost_count: contextLostCount,
        benchmark_phase: metrics.phase,
        recording_duration_sec: metrics.elapsedSec,
        stats: metrics.getExportStats(),
        timestamp_iso: new Date().toISOString()
      };
      downloadJson(`babylonjs_benchmark_${Date.now()}.json`, payload);
      hud.setStatus("JSON report downloaded");
    }
  });

  const nightSky = new Color3(0.05, 0.07, 0.11);
  const duskSky = new Color3(0.48, 0.34, 0.26);
  const daySky = new Color3(0.44, 0.52, 0.58);
  const nightSun = new Color3(0.55, 0.65, 0.9);
  const daySun = new Color3(1.0, 0.95, 0.86);
  const tmpSkyA = new Color3();
  const tmpSky = new Color3();

  const applyDayNight = (p: number) => {
    const angle = p * Math.PI * 2 - Math.PI * 0.5;
    const elev = Math.sin(angle);
    const sx = Math.cos(angle) * 65;
    const sy = Math.max(elev, 0.08) * 75;
    const sz = -40;
    sun.position.set(sx, sy, sz);
    sun.direction.set(-sx, -sy, -sz).normalize();
    const dayF = clamp((elev + 0.15) / 0.85, 0, 1);
    Color3.LerpToRef(nightSky, duskSky, clamp(dayF * 2, 0, 1), tmpSkyA);
    Color3.LerpToRef(tmpSkyA, daySky, clamp((dayF - 0.35) * 1.6, 0, 1), tmpSky);
    scene.clearColor.set(tmpSky.r, tmpSky.g, tmpSky.b, 1);
    scene.fogColor.copyFrom(tmpSky);
    hemi.intensity = lerp(0.22, 0.72, dayF);
    sun.intensity = lerp(0.25, 1.55, dayF);
    Color3.LerpToRef(nightSun, daySun, dayF, sun.diffuse);
  };
  applyDayNight(dayProgress);

  window.addEventListener("resize", () => engine.resize());

  let lastTs = performance.now();
  let hudTimer = 0;
  let lastPhase: BenchPhase = "idle";
  const fmtTimer = (sec: number) => {
    const s = Math.max(0, Math.ceil(sec));
    return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
  };
  const focus = new Vector3();
  const desiredCam = new Vector3();

  engine.runRenderLoop(() => {
    const now = performance.now();
    const dtMs = Math.max(0.1, now - lastTs);
    lastTs = now;
    const dt = Math.min(dtMs / 1000, 0.1);

    if (cycleEnabled) {
      dayProgress = (dayProgress + dt / CYCLE_DURATION) % 1;
      applyDayNight(dayProgress);
    }

    const mv = hud.getCombinedMove();
    const speed = mv.sprinting ? SPRINT_SPEED : WALK_SPEED;
    if (mv.x !== 0 || mv.y !== 0) {
      const fx = -Math.sin(yaw);
      const fz = -Math.cos(yaw);
      const rx = Math.cos(yaw);
      const rz = -Math.sin(yaw);
      const wx = rx * mv.x - fx * mv.y;
      const wz = rz * mv.x - fz * mv.y;
      const len = Math.hypot(wx, wz) || 1;
      const next = layout.resolvePlayerCollision(
        player.position.x + (wx / len) * speed * dt,
        player.position.z + (wz / len) * speed * dt
      );
      player.position.x = next.x;
      player.position.z = next.z;
      const targetYaw = Math.atan2(-(wx / len), -(wz / len));
      let diff = targetYaw - playerYaw;
      while (diff > Math.PI) diff -= Math.PI * 2;
      while (diff < -Math.PI) diff += Math.PI * 2;
      playerYaw += diff * Math.min(1, dt * 12);
      player.rotation.y = playerYaw;
    }

    focus.set(player.position.x, 1.45, player.position.z);
    desiredCam.set(
      focus.x + Math.sin(yaw) * Math.cos(pitch) * camDist,
      Math.max(0.6, focus.y + Math.sin(pitch) * camDist),
      focus.z + Math.cos(yaw) * Math.cos(pitch) * camDist
    );
    Vector3.LerpToRef(camera.position, desiredCam, Math.min(1, dt * 14), camera.position);
    camera.setTarget(focus);

    const spinT = now * 0.0011;
    for (let i = 0; i < targetMeshes.length; i++) {
      if (!layout.targets[i].collected) targetMeshes[i].rotation.y = spinT + i * 0.2;
    }

    scene.render();

    if (!firstFrameDone) {
      loadTimeMs = performance.now() - bootStart;
      firstFrameDone = true;
    }

    metrics.pushFrame(dtMs);
    if (metrics.phase !== lastPhase) {
      lastPhase = metrics.phase;
      if (metrics.phase === "recording") {
        hud.setStatus("Recording frames (auto-finishes at 5m)");
      } else if (metrics.phase === "done") {
        hud.setBenchLabel("Done");
        hud.setStatus("Run complete — tap JSON to download");
      }
    }

    hud.setPromptVisible(findNearestTarget() >= 0);

    hudTimer += dt;
    if (hudTimer >= 0.25) {
      hudTimer = 0;
      if (metrics.phase === "warmup") {
        hud.setBenchLabel(`W ${fmtTimer(120 - metrics.elapsedSec)}`);
      } else if (metrics.phase === "recording") {
        hud.setBenchLabel(`R ${fmtTimer(300 - metrics.elapsedSec)}`);
      }
      const s = metrics.getRollingStats();
      const heap = metrics.getJsHeapMiB();
      const memStr = heap === null ? "N/A" : `${heap.toFixed(1)} MiB JS`;
      hud.updateMetrics(
        `FPS: ${s.avgFps.toFixed(1)} (1% low: ${s.low1PctFps.toFixed(1)}) · ${dtMs.toFixed(1)} ms\n` +
          `P50/P95/P99: ${s.p50Ms.toFixed(1)} / ${s.p95Ms.toFixed(1)} / ${s.p99Ms.toFixed(1)} ms\n` +
          `Heap: ${memStr} · Res: ${canvas.width}×${canvas.height}\n` +
          `Draws: ${instr.drawCallsCounter.current} · Idx: ${scene.getActiveIndices()}\n` +
          `Load: ${loadTimeMs.toFixed(0)} ms · Targets: ${collected} / 50\n` +
          `Cycle: ${Math.floor(dayProgress * 100)}% · Lost: ${contextLostCount}`,
        dtMs
      );
    }
  });
}

boot();
