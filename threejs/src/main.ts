import "./style.css";
import * as THREE from "three";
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

function makeGridTexture(): THREE.CanvasTexture {
  const size = 256;
  const c = document.createElement("canvas");
  c.width = size;
  c.height = size;
  const ctx = c.getContext("2d")!;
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
  const tex = new THREE.CanvasTexture(c);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(32, 32);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function boot(): void {
  const bootStart = performance.now();
  const canvas = document.getElementById("render-canvas") as HTMLCanvasElement;
  const hudRoot = document.getElementById("hud-root") as HTMLElement;

  const gl = canvas.getContext("webgl2", { antialias: false, powerPreference: "high-performance" });
  if (!gl) {
    showFatalError(hudRoot, "WebGL 2 is not available on this browser/device. Benchmark aborted.");
    return;
  }

  let contextLostCount = 0;
  let contextLostBanner: HTMLDivElement | null = null;
  canvas.addEventListener("webglcontextlost", (e) => {
    e.preventDefault();
    contextLostCount++;
    if (!contextLostBanner) {
      contextLostBanner = document.createElement("div");
      contextLostBanner.className = "error-banner";
      contextLostBanner.textContent = "WebGL 2 context lost on this device. Record this event in BENCHMARK_PROTOCOL.md.";
      hudRoot.appendChild(contextLostBanner);
    }
  });
  canvas.addEventListener("webglcontextrestored", () => {
    if (contextLostBanner) {
      contextLostBanner.remove();
      contextLostBanner = null;
    }
  });

  const renderer = new THREE.WebGLRenderer({ canvas, context: gl, antialias: false });
  const dpr = Math.min(window.devicePixelRatio || 1, 1.5);
  renderer.setPixelRatio(dpr);
  renderer.setSize(window.innerWidth, window.innerHeight, false);
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFShadowMap;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.0;

  const scene = new THREE.Scene();
  const fog = new THREE.FogExp2(0x708494, 0.0055);
  scene.fog = fog;
  scene.background = new THREE.Color(0x708494);

  const camera = new THREE.PerspectiveCamera(62, window.innerWidth / window.innerHeight, 0.2, 360);

  const hemi = new THREE.HemisphereLight(0x98afc4, 0x3b4036, 0.65);
  scene.add(hemi);

  const sun = new THREE.DirectionalLight(0xfff2dc, 1.55);
  sun.castShadow = true;
  sun.shadow.mapSize.set(1024, 1024);
  sun.shadow.camera.near = 1;
  sun.shadow.camera.far = 260;
  sun.shadow.camera.left = -95;
  sun.shadow.camera.right = 95;
  sun.shadow.camera.top = 95;
  sun.shadow.camera.bottom = -95;
  sun.shadow.bias = -0.0005;
  scene.add(sun);

  const layout = new WorldLayout();
  const metrics = new FrameMetrics();

  // Ground
  const groundMat = new THREE.MeshStandardMaterial({ map: makeGridTexture(), roughness: 0.96, metalness: 0.0 });
  const ground = new THREE.Mesh(new THREE.PlaneGeometry(GROUND_SIZE, GROUND_SIZE), groundMat);
  ground.rotation.x = -Math.PI / 2;
  ground.receiveShadow = true;
  scene.add(ground);

  // Abandoned building
  const building = new THREE.Group();
  const concreteMat = new THREE.MeshStandardMaterial({ color: 0x75736b, roughness: 0.9 });
  const darkConcreteMat = new THREE.MeshStandardMaterial({ color: 0x595752, roughness: 0.95 });
  const rustMat = new THREE.MeshStandardMaterial({ color: 0x613d2e, roughness: 0.88 });
  const woodMat = new THREE.MeshStandardMaterial({ color: 0x6b4f33, roughness: 0.9 });

  const addBox = (w: number, h: number, d: number, x: number, y: number, z: number, mat: THREE.Material) => {
    const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat);
    m.position.set(x, y, z);
    m.castShadow = true;
    m.receiveShadow = true;
    building.add(m);
  };

  const h = 3.6;
  const t = WALL_THICKNESS;
  const hw = BUILDING_HALF_W;
  const hd = BUILDING_HALF_D;
  addBox(hw * 2 + 0.4, 0.12, hd * 2 + 0.4, 0, 0.06, 0, darkConcreteMat);
  addBox(3.6, h, t, -3.2, h * 0.5, -hd, concreteMat);
  addBox(3.6, h, t, 3.2, h * 0.5, -hd, concreteMat);
  addBox(2.8, 1.1, t, 0, 0.55, -hd, concreteMat);
  addBox(2.8, 1.0, t, 0, h - 0.5, -hd, concreteMat);
  addBox(t, h, hd * 2, -hw, h * 0.5, 0, concreteMat);
  addBox(t, h, hd * 2, hw, h * 0.5, 0, concreteMat);
  const segW = hw - DOOR_HALF_W;
  addBox(segW, h, t, -(DOOR_HALF_W + segW * 0.5), h * 0.5, hd, concreteMat);
  addBox(segW, h, t, DOOR_HALF_W + segW * 0.5, h * 0.5, hd, concreteMat);
  addBox(DOOR_HALF_W * 2, 1.3, t, 0, h - 0.65, hd, concreteMat);
  addBox(11.0, 0.22, 9.0, 0, h + 0.11, 0, rustMat);
  addBox(1.8, 0.75, 0.9, 0, 0.43, -2.5, woodMat);
  scene.add(building);

  // 500 Trees (InstancedMesh: trunks + canopies)
  const trunkGeo = new THREE.CylinderGeometry(0.2, 0.28, 4.0, 6);
  const trunkMat = new THREE.MeshStandardMaterial({ color: 0x5c4330, roughness: 0.95 });
  const trunks = new THREE.InstancedMesh(trunkGeo, trunkMat, layout.trees.length);
  trunks.castShadow = true;
  trunks.receiveShadow = true;

  const canopyGeo = new THREE.ConeGeometry(2.1, 5.5, 6);
  const canopyMat = new THREE.MeshStandardMaterial({ color: 0x2e4a34, roughness: 0.92 });
  const canopies = new THREE.InstancedMesh(canopyGeo, canopyMat, layout.trees.length);
  canopies.castShadow = true;
  canopies.receiveShadow = true;

  const dummy = new THREE.Object3D();
  for (let i = 0; i < layout.trees.length; i++) {
    const tr = layout.trees[i];
    dummy.position.set(tr.x, 2.0 * tr.scale, tr.z);
    dummy.rotation.set(0, tr.rotY, 0);
    dummy.scale.set(tr.scale, tr.scale, tr.scale);
    dummy.updateMatrix();
    trunks.setMatrixAt(i, dummy.matrix);

    dummy.position.set(tr.x, 5.2 * tr.scale, tr.z);
    dummy.updateMatrix();
    canopies.setMatrixAt(i, dummy.matrix);
  }
  trunks.instanceMatrix.needsUpdate = true;
  canopies.instanceMatrix.needsUpdate = true;
  scene.add(trunks, canopies);

  // 100 Rocks (InstancedMesh)
  const rockGeo = new THREE.IcosahedronGeometry(0.72, 1);
  const rockMat = new THREE.MeshStandardMaterial({ color: 0x6a6d70, roughness: 0.95, flatShading: true });
  const rocks = new THREE.InstancedMesh(rockGeo, rockMat, layout.rocks.length);
  rocks.castShadow = true;
  rocks.receiveShadow = true;
  for (let i = 0; i < layout.rocks.length; i++) {
    const r = layout.rocks[i];
    dummy.position.set(r.x, r.sy * 0.42, r.z);
    dummy.rotation.set(0, r.rotY, 0);
    dummy.scale.set(r.sx, r.sy, r.sz);
    dummy.updateMatrix();
    rocks.setMatrixAt(i, dummy.matrix);
  }
  rocks.instanceMatrix.needsUpdate = true;
  scene.add(rocks);

  // 50 Interaction Targets
  const targetGeo = new THREE.BoxGeometry(0.75, 0.75, 0.75);
  const targetIdleMat = new THREE.MeshStandardMaterial({
    color: 0xe39a2b,
    emissive: 0x8c520d,
    emissiveIntensity: 0.45,
    roughness: 0.5
  });
  const targetDoneMat = new THREE.MeshStandardMaterial({
    color: 0x2f8d88,
    emissive: 0x0d3838,
    emissiveIntensity: 0.35,
    roughness: 0.5
  });
  const targetMeshes: THREE.Mesh[] = layout.targets.map((td) => {
    const m = new THREE.Mesh(targetGeo, targetIdleMat);
    m.position.set(td.x, 0.65, td.z);
    m.castShadow = true;
    scene.add(m);
    return m;
  });

  // Player character
  const player = new THREE.Group();
  player.position.set(0, 0, 12);
  const body = new THREE.Mesh(
    new THREE.CapsuleGeometry(PLAYER_RADIUS, 0.68, 4, 8),
    new THREE.MeshStandardMaterial({ color: 0x3d5a70, roughness: 0.7 })
  );
  body.position.y = 0.85;
  body.castShadow = true;
  const head = new THREE.Mesh(
    new THREE.SphereGeometry(0.24, 10, 8),
    new THREE.MeshStandardMaterial({ color: 0xc2ad99, roughness: 0.8 })
  );
  head.position.y = 1.72;
  head.castShadow = true;
  const visor = new THREE.Mesh(
    new THREE.BoxGeometry(0.32, 0.1, 0.14),
    new THREE.MeshStandardMaterial({ color: 0xeba32e, roughness: 0.4 })
  );
  visor.position.set(0, 1.74, -0.2);
  player.add(body, head, visor);
  scene.add(player);

  let yaw = 0;
  let pitch = THREE.MathUtils.degToRad(18);
  let camDist = 8.5;
  let dayProgress = 0.3;
  let cycleEnabled = true;
  let shadowsEnabled = true;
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

  const hud = new HudInputController(canvas, hudRoot, "AFTERLANE BENCH · THREE.JS (WebGL 2)", {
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
      sun.castShadow = shadowsEnabled;
      renderer.shadowMap.enabled = shadowsEnabled;
      hud.setShadowLabel(shadowsEnabled);
    },
    onZoom: (delta) => {
      camDist = THREE.MathUtils.clamp(camDist + delta, 4, 16);
    },
    onCameraDrag: (dx, dy) => {
      yaw -= dx * 0.0065;
      pitch = THREE.MathUtils.clamp(pitch + dy * 0.0055, THREE.MathUtils.degToRad(-5), THREE.MathUtils.degToRad(65));
    },
    onStartBench: () => {
      metrics.startBenchmark();
      hud.setBenchLabel("Warmup..");
      hud.setStatus("2m warm-up active (excluded from score)");
    },
    onExportJson: () => {
      const payload = {
        engine: "threejs",
        renderer: "webgl2",
        webgl_version: gl.getParameter(gl.VERSION),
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
        draw_calls: renderer.info.render.calls,
        triangles: renderer.info.render.triangles,
        shadows_enabled: shadowsEnabled,
        targets_collected: collected,
        context_lost_count: contextLostCount,
        benchmark_phase: metrics.phase,
        recording_duration_sec: metrics.elapsedSec,
        stats: metrics.getExportStats(),
        timestamp_iso: new Date().toISOString()
      };
      downloadJson(`threejs_benchmark_${Date.now()}.json`, payload);
      hud.setStatus("JSON report downloaded");
    }
  });

  const nightSky = new THREE.Color(0x0d121c);
  const duskSky = new THREE.Color(0x7a5742);
  const daySky = new THREE.Color(0x708494);
  const nightSunCol = new THREE.Color(0x8ca6e6);
  const daySunCol = new THREE.Color(0xfff2dc);
  const tmpSky = new THREE.Color();

  const applyDayNight = (p: number) => {
    const angle = p * Math.PI * 2 - Math.PI * 0.5;
    const elev = Math.sin(angle);
    sun.position.set(Math.cos(angle) * 65, Math.max(elev, 0.08) * 75, -40);
    const dayF = THREE.MathUtils.clamp((elev + 0.15) / 0.85, 0, 1);
    tmpSky.copy(nightSky).lerp(duskSky, THREE.MathUtils.clamp(dayF * 2, 0, 1));
    tmpSky.lerp(daySky, THREE.MathUtils.clamp((dayF - 0.35) * 1.6, 0, 1));
    scene.background = tmpSky;
    fog.color.copy(tmpSky);
    hemi.intensity = THREE.MathUtils.lerp(0.22, 0.72, dayF);
    sun.intensity = THREE.MathUtils.lerp(0.25, 1.55, dayF);
    sun.color.copy(nightSunCol).lerp(daySunCol, dayF);
  };
  applyDayNight(dayProgress);

  window.addEventListener("resize", () => {
    camera.aspect = window.innerWidth / window.innerHeight;
    camera.updateProjectionMatrix();
    renderer.setSize(window.innerWidth, window.innerHeight, false);
  });

  let lastTs = performance.now();
  let hudTimer = 0;
  let lastPhase: BenchPhase = "idle";
  const fmtTimer = (sec: number) => {
    const s = Math.max(0, Math.ceil(sec));
    return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
  };
  const focus = new THREE.Vector3();
  const desiredCam = new THREE.Vector3();
  const lookTarget = new THREE.Vector3();

  const tick = (now: number) => {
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
      let diff = targetYaw - player.rotation.y;
      while (diff > Math.PI) diff -= Math.PI * 2;
      while (diff < -Math.PI) diff += Math.PI * 2;
      player.rotation.y += diff * Math.min(1, dt * 12);
    }

    focus.set(player.position.x, 1.45, player.position.z);
    desiredCam.set(
      focus.x + Math.sin(yaw) * Math.cos(pitch) * camDist,
      Math.max(0.6, focus.y + Math.sin(pitch) * camDist),
      focus.z + Math.cos(yaw) * Math.cos(pitch) * camDist
    );
    camera.position.lerp(desiredCam, Math.min(1, dt * 14));
    lookTarget.copy(focus);
    camera.lookAt(lookTarget);

    const spinT = now * 0.0011;
    for (let i = 0; i < targetMeshes.length; i++) {
      if (!layout.targets[i].collected) targetMeshes[i].rotation.y = spinT + i * 0.2;
    }

    renderer.render(scene, camera);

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
          `Draws: ${renderer.info.render.calls} · Tris: ${renderer.info.render.triangles}\n` +
          `Load: ${loadTimeMs.toFixed(0)} ms · Targets: ${collected} / 50\n` +
          `Cycle: ${Math.floor(dayProgress * 100)}% · Lost: ${contextLostCount}`,
        dtMs
      );
    }

    requestAnimationFrame(tick);
  };

  requestAnimationFrame(tick);
}

boot();
