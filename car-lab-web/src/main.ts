import * as THREE from "three";
import { OrbitControls } from "three/examples/jsm/controls/OrbitControls.js";
import { GLTFLoader } from "three/examples/jsm/loaders/GLTFLoader.js";
import { RoomEnvironment } from "three/examples/jsm/environments/RoomEnvironment.js";
import "./style.css";

interface ExportDiagnostics {
  status?: string;
  error?: string;
  source_script?: string;
  glb_path?: string;
  glb_size_bytes?: number;
  godot_version?: string;
  mesh_count?: number;
  triangle_count?: number;
  material_count?: number;
  material_classes?: Record<string, number>;
  wheel_nodes?: string[];
  wheel_node_count?: number;
  hood_pivot_name?: string;
  hood_supported?: boolean;
  dimensions_m?: { length_z: number; width_x: number; height_y: number };
  raw_y_range_m?: { min: number; max: number };
  missing_dependencies?: string[];
  warnings?: string[];
  exported_at_unix?: number;
}

type ViewPreset = "hero" | "front" | "rear" | "left" | "right" | "top" | "reset";

interface LightPreset {
  name: string;
  bg: number;
  fog: number;
  keyColor: number;
  keyIntensity: number;
  keyPos: [number, number, number];
  fillColor: number;
  fillIntensity: number;
  rimColor: number;
  rimIntensity: number;
  envIntensity: number;
  exposure: number;
  floorColor: number;
}

const LIGHT_PRESETS: LightPreset[] = [
  {
    name: "Studio",
    bg: 0x262b33,
    fog: 0x262b33,
    keyColor: 0xfff8ee,
    keyIntensity: 2.35,
    keyPos: [7.5, 10.5, 6.5],
    fillColor: 0xc2d8ff,
    fillIntensity: 0.9,
    rimColor: 0xe6f0ff,
    rimIntensity: 1.25,
    envIntensity: 0.85,
    exposure: 1.05,
    floorColor: 0x3b4048
  },
  {
    name: "Sunset",
    bg: 0x302421,
    fog: 0x302421,
    keyColor: 0xffb36c,
    keyIntensity: 2.9,
    keyPos: [10.0, 4.0, 5.0],
    fillColor: 0x7aa0d8,
    fillIntensity: 0.72,
    rimColor: 0xffd2a0,
    rimIntensity: 1.15,
    envIntensity: 0.7,
    exposure: 1.08,
    floorColor: 0x37312e
  },
  {
    name: "Rim",
    bg: 0x11151b,
    fog: 0x11151b,
    keyColor: 0xf4f7ff,
    keyIntensity: 1.6,
    keyPos: [6.0, 9.0, 7.0],
    fillColor: 0x5c7296,
    fillIntensity: 0.35,
    rimColor: 0xdfeeff,
    rimIntensity: 2.4,
    envIntensity: 0.45,
    exposure: 1.12,
    floorColor: 0x1d2128
  },
  {
    name: "Night",
    bg: 0x090c12,
    fog: 0x090c12,
    keyColor: 0x9bb4df,
    keyIntensity: 0.95,
    keyPos: [4.5, 11.0, 4.0],
    fillColor: 0x3c5278,
    fillIntensity: 0.3,
    rimColor: 0xc2dafc,
    rimIntensity: 1.55,
    envIntensity: 0.28,
    exposure: 1.18,
    floorColor: 0x141820
  }
];

const MODEL_BASE = `${import.meta.env.BASE_URL}models/`;
const GLB_URL = `${MODEL_BASE}charger_v2.glb`;
const DIAG_URL = `${MODEL_BASE}charger_v2_diagnostics.json`;

// DOM references
const viewport = document.getElementById("viewport") as HTMLDivElement;
const statusBanner = document.getElementById("status-banner") as HTMLElement;
const statusTitle = document.getElementById("status-title") as HTMLElement;
const statusDetail = document.getElementById("status-detail") as HTMLElement;
const diagDrawer = document.getElementById("diag-drawer") as HTMLElement;
const diagContent = document.getElementById("diag-content") as HTMLElement;
const btnDiag = document.getElementById("btn-diag") as HTMLButtonElement;
const btnDiagClose = document.getElementById("btn-diag-close") as HTMLButtonElement;
const btnFullscreen = document.getElementById("btn-fullscreen") as HTMLButtonElement;
const btnLight = document.getElementById("btn-light") as HTMLButtonElement;
const btnHood = document.getElementById("btn-hood") as HTMLButtonElement;
const btnGrid = document.getElementById("btn-grid") as HTMLButtonElement;
const btnSpin = document.getElementById("btn-spin") as HTMLButtonElement;
const camButtons = Array.from(document.querySelectorAll<HTMLButtonElement>(".cam-btn"));

// Renderer
const renderer = new THREE.WebGLRenderer({
  antialias: true,
  powerPreference: "high-performance"
});
renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
renderer.setSize(window.innerWidth, window.innerHeight);
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.05;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
viewport.appendChild(renderer.domElement);

// Scene & Studio IBL
const scene = new THREE.Scene();
scene.background = new THREE.Color(LIGHT_PRESETS[0].bg);
const studioFog = new THREE.Fog(LIGHT_PRESETS[0].fog, 22, 62);
scene.fog = studioFog;

const pmrem = new THREE.PMREMGenerator(renderer);
const roomEnv = new RoomEnvironment();
const envRT = pmrem.fromScene(roomEnv, 0.04);
scene.environment = envRT.texture;
roomEnv.dispose();
pmrem.dispose();

// Camera & OrbitControls (touch pinch zoom + two-finger pan built in)
const camera = new THREE.PerspectiveCamera(42, window.innerWidth / window.innerHeight, 0.08, 200);
camera.position.set(4.6, 2.2, 5.2);

const controls = new OrbitControls(camera, renderer.domElement);
controls.enableDamping = true;
controls.dampingFactor = 0.075;
controls.enablePan = true;
controls.screenSpacePanning = true;
controls.minDistance = 1.6;
controls.maxDistance = 18.0;
controls.maxPolarAngle = Math.PI * 0.495;
controls.target.set(0, 0.72, 0);
controls.touches = {
  ONE: THREE.TOUCH.ROTATE,
  TWO: THREE.TOUCH.DOLLY_PAN
};
controls.update();

// 3-point Studio Lights
const keyLight = new THREE.DirectionalLight(0xfff8ee, 2.35);
keyLight.position.set(7.5, 10.5, 6.5);
keyLight.castShadow = true;
keyLight.shadow.mapSize.set(2048, 2048);
keyLight.shadow.camera.near = 1;
keyLight.shadow.camera.far = 32;
keyLight.shadow.camera.left = -6.5;
keyLight.shadow.camera.right = 6.5;
keyLight.shadow.camera.top = 6.5;
keyLight.shadow.camera.bottom = -6.5;
keyLight.shadow.bias = -0.0005;
keyLight.shadow.normalBias = 0.025;
scene.add(keyLight);

const fillLight = new THREE.DirectionalLight(0xc2d8ff, 0.9);
fillLight.position.set(-7, 4.5, -5.5);
scene.add(fillLight);

const rimLight = new THREE.DirectionalLight(0xe6f0ff, 1.25);
rimLight.position.set(-3, 5.5, -9);
scene.add(rimLight);

const hemiLight = new THREE.HemisphereLight(0xdce6f5, 0x2a2f38, 0.35);
scene.add(hemiLight);

// Neutral Studio Ground Plane + Crisp Canvas Meter Grid
function createGridTexture(): THREE.CanvasTexture {
  const size = 512;
  const c = document.createElement("canvas");
  c.width = size;
  c.height = size;
  const ctx = c.getContext("2d")!;
  ctx.fillStyle = "#5c636e";
  ctx.fillRect(0, 0, size, size);
  ctx.strokeStyle = "rgba(255,255,255,0.12)";
  ctx.lineWidth = 2;
  for (let i = 1; i < 4; i++) {
    const p = (size / 4) * i;
    ctx.beginPath();
    ctx.moveTo(p, 0);
    ctx.lineTo(p, size);
    ctx.moveTo(0, p);
    ctx.lineTo(size, p);
    ctx.stroke();
  }
  ctx.strokeStyle = "rgba(255,255,255,0.34)";
  ctx.lineWidth = 4;
  ctx.strokeRect(0, 0, size, size);

  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(40, 40);
  tex.anisotropy = Math.min(renderer.capabilities.getMaxAnisotropy(), 8);
  return tex;
}

const gridTexture = createGridTexture();
const floorMat = new THREE.MeshStandardMaterial({
  color: LIGHT_PRESETS[0].floorColor,
  map: gridTexture,
  roughness: 0.88,
  metalness: 0.04
});
const floorMesh = new THREE.Mesh(new THREE.PlaneGeometry(80, 80), floorMat);
floorMesh.rotation.x = -Math.PI / 2;
floorMesh.receiveShadow = true;
scene.add(floorMesh);

// Viewer state
let lightIdx = 0;
let gridVisible = true;
let autoSpin = false;
let hoodPivot: THREE.Object3D | null = null;
let hoodBaseRotX = 0;
let hoodOpen = false;
let hoodTargetX = 0;
let modelCenterY = 0.72;
let modelSpan = 5.0;
let camLerpActive = false;
const targetCamPos = new THREE.Vector3();
const targetLookAt = new THREE.Vector3();

let godotDiag: ExportDiagnostics | null = null;
let webStatsText = "Model not loaded yet.";

function applyLightPreset(idx: number): void {
  lightIdx = (idx + LIGHT_PRESETS.length) % LIGHT_PRESETS.length;
  const p = LIGHT_PRESETS[lightIdx];
  scene.background = new THREE.Color(p.bg);
  studioFog.color.setHex(p.fog);
  keyLight.color.setHex(p.keyColor);
  keyLight.intensity = p.keyIntensity;
  keyLight.position.set(...p.keyPos);
  fillLight.color.setHex(p.fillColor);
  fillLight.intensity = p.fillIntensity;
  rimLight.color.setHex(p.rimColor);
  rimLight.intensity = p.rimIntensity;
  scene.environmentIntensity = p.envIntensity;
  renderer.toneMappingExposure = p.exposure;
  floorMat.color.setHex(p.floorColor);
  btnLight.textContent = p.name;
}

function setCameraView(view: ViewPreset): void {
  const actualView = view === "reset" ? "hero" : view;
  const baseDist = Math.max(4.6, Math.min(9.5, modelSpan * 1.28));
  targetLookAt.set(0, modelCenterY, 0);
  autoSpin = false;
  controls.autoRotate = false;
  btnSpin.classList.remove("active");

  switch (actualView) {
    case "hero":
      targetCamPos.set(baseDist * 0.72, modelCenterY + baseDist * 0.34, baseDist * 0.78);
      break;
    case "front":
      targetCamPos.set(0, modelCenterY + baseDist * 0.14, -baseDist * 0.96);
      break;
    case "rear":
      targetCamPos.set(0, modelCenterY + baseDist * 0.16, baseDist * 0.96);
      break;
    case "left":
      targetCamPos.set(-baseDist * 1.05, modelCenterY + baseDist * 0.14, 0);
      break;
    case "right":
      targetCamPos.set(baseDist * 1.05, modelCenterY + baseDist * 0.14, 0);
      break;
    case "top":
      targetCamPos.set(0, modelCenterY + baseDist * 1.25, 0.25);
      break;
  }
  camLerpActive = true;
  for (const b of camButtons) {
    b.classList.toggle("active", b.dataset.view === actualView);
  }
}

controls.addEventListener("start", () => {
  camLerpActive = false;
});

function setStatus(title: string, detail: string, isError: boolean, visible: boolean): void {
  statusTitle.textContent = title;
  statusDetail.textContent = detail;
  statusBanner.classList.toggle("error", isError);
  statusBanner.style.display = visible ? "block" : "none";
}

function renderDiagnostics(): void {
  const parts: string[] = [];
  parts.push(`GLB URL: ${GLB_URL}`);
  parts.push("");
  parts.push("=== Three.js Runtime Stats ===");
  parts.push(webStatsText);

  if (godotDiag) {
    parts.push("");
    parts.push("=== Godot Headless Export ===");
    parts.push(`Status: ${godotDiag.status ?? "unknown"}`);
    if (godotDiag.godot_version) parts.push(`Godot: ${godotDiag.godot_version}`);
    if (godotDiag.source_script) parts.push(`Source: ${godotDiag.source_script}`);
    if (typeof godotDiag.glb_size_bytes === "number") {
      parts.push(`GLB Size: ${(godotDiag.glb_size_bytes / 1024).toFixed(1)} KB (${godotDiag.glb_size_bytes} B)`);
    }
    if (typeof godotDiag.mesh_count === "number") parts.push(`Meshes: ${godotDiag.mesh_count}`);
    if (typeof godotDiag.triangle_count === "number") parts.push(`Triangles: ${godotDiag.triangle_count}`);
    if (typeof godotDiag.material_count === "number") parts.push(`Materials: ${godotDiag.material_count}`);
    if (godotDiag.dimensions_m) {
      const d = godotDiag.dimensions_m;
      parts.push(`Dims (L×W×H): ${d.length_z.toFixed(2)} × ${d.width_x.toFixed(2)} × ${d.height_y.toFixed(2)} m`);
    }
    if (godotDiag.wheel_nodes && godotDiag.wheel_nodes.length > 0) {
      parts.push(`Wheel Nodes (${godotDiag.wheel_nodes.length}): ${godotDiag.wheel_nodes.slice(0, 10).join(", ")}`);
    }
    if (godotDiag.hood_pivot_name) parts.push(`Hood Pivot: ${godotDiag.hood_pivot_name}`);
    if (godotDiag.error) parts.push(`Export Error: ${godotDiag.error}`);
    if (godotDiag.warnings && godotDiag.warnings.length > 0) {
      parts.push(`Warnings:\n- ${godotDiag.warnings.join("\n- ")}`);
    }
    if (godotDiag.missing_dependencies && godotDiag.missing_dependencies.length > 0) {
      parts.push(`Missing Deps:\n- ${godotDiag.missing_dependencies.join("\n- ")}`);
    }
  } else {
    parts.push("");
    parts.push("Godot export diagnostics JSON not found.");
  }

  diagContent.textContent = parts.join("\n");
}

function findHoodPivot(root: THREE.Object3D): THREE.Object3D | null {
  const stack: THREE.Object3D[] = [root];
  while (stack.length > 0) {
    const obj = stack.pop();
    if (!obj) continue;
    const lower = obj.name.toLowerCase();
    if (lower.includes("hood") && (lower.includes("pivot") || lower.includes("hinge"))) {
      return obj;
    }
    for (let i = obj.children.length - 1; i >= 0; i--) {
      stack.push(obj.children[i]);
    }
  }
  return null;
}

function inspectLoadedModel(root: THREE.Object3D): void {
  let meshCount = 0;
  let triCount = 0;
  const matSet = new Set<THREE.Material>();
  const texSet = new Set<THREE.Texture>();
  const wheelNodes: string[] = [];

  const detectedHoodPivot = findHoodPivot(root);
  hoodPivot = detectedHoodPivot;
  hoodOpen = false;
  if (detectedHoodPivot) {
    hoodBaseRotX = detectedHoodPivot.rotation.x;
    hoodTargetX = hoodBaseRotX;
  }

  root.traverse((obj) => {
    const lower = obj.name.toLowerCase();
    if (
      (lower.includes("wheel") || lower.includes("tire") || lower.includes("rim")) &&
      !lower.includes("steering")
    ) {
      wheelNodes.push(obj.name);
    }
    if (obj instanceof THREE.Mesh) {
      meshCount += 1;
      const geom = obj.geometry;
      if (geom.index) {
        triCount += geom.index.count / 3;
      } else if (geom.attributes.position) {
        triCount += geom.attributes.position.count / 3;
      }
      const mats = Array.isArray(obj.material) ? obj.material : [obj.material];
      let hasTransparent = false;
      for (const m of mats) {
        matSet.add(m);
        if (m.transparent && m.opacity < 0.85) hasTransparent = true;
        if (m instanceof THREE.MeshStandardMaterial) {
          if (m.map) texSet.add(m.map);
          if (m.normalMap) texSet.add(m.normalMap);
          if (m.roughnessMap) texSet.add(m.roughnessMap);
          if (m.metalnessMap) texSet.add(m.metalnessMap);
          if (geom.attributes.color && !m.vertexColors) {
            m.vertexColors = true;
            m.needsUpdate = true;
          }
        }
      }
      const skipShadow = hasTransparent || lower.includes("halo") || lower.includes("cone");
      obj.castShadow = !skipShadow;
      obj.receiveShadow = !lower.includes("halo") && !lower.includes("cone");
    }
  });

  // Compute combined Box3 and ground flush on Y = 0
  root.updateMatrixWorld(true);
  const box = new THREE.Box3().setFromObject(root);
  const size = new THREE.Vector3();
  const center = new THREE.Vector3();
  box.getSize(size);
  box.getCenter(center);

  if (Number.isFinite(box.min.y)) {
    root.position.y -= box.min.y;
    root.position.x -= center.x;
    root.position.z -= center.z;
    root.updateMatrixWorld(true);
  }
  const groundedBox = new THREE.Box3().setFromObject(root);
  groundedBox.getSize(size);
  groundedBox.getCenter(center);

  modelCenterY = Math.max(0.45, center.y);
  modelSpan = Math.max(size.x, size.z, 3.6);

  btnHood.disabled = detectedHoodPivot === null;
  btnHood.textContent = detectedHoodPivot ? "Hood: Closed" : "Hood: N/A";
  btnHood.classList.remove("active");

  const wSample = wheelNodes.slice(0, 12).join(", ");
  webStatsText = [
    `Status: LOADED`,
    `Meshes: ${meshCount}`,
    `Triangles: ${Math.round(triCount)}`,
    `Unique Materials: ${matSet.size}`,
    `Textures: ${texSet.size}`,
    `Dimensions (L×W×H): ${size.z.toFixed(2)} × ${size.x.toFixed(2)} × ${size.y.toFixed(2)} m`,
    `Grounded Y: ${groundedBox.min.y.toFixed(3)} .. ${groundedBox.max.y.toFixed(3)} m`,
    `Wheel Nodes (${wheelNodes.length}): ${wSample || "none"}`,
    `Hood Pivot: ${detectedHoodPivot ? detectedHoodPivot.name : "not detected"}`
  ].join("\n");

  renderDiagnostics();
  setCameraView("hero");
}

async function fetchDiagnostics(): Promise<void> {
  try {
    const resp = await fetch(DIAG_URL, { cache: "no-store" });
    if (resp.ok) {
      godotDiag = (await resp.json()) as ExportDiagnostics;
    }
  } catch {
    godotDiag = null;
  }
  renderDiagnostics();
}

function loadExportedCharger(): void {
  const loader = new GLTFLoader();
  loader.load(
    GLB_URL,
    (gltf) => {
      scene.add(gltf.scene);
      inspectLoadedModel(gltf.scene);
      setStatus("", "", false, false);
    },
    (evt) => {
      if (evt.total > 0) {
        const pct = Math.min(100, Math.round((evt.loaded / evt.total) * 100));
        setStatus("Loading exported GLB…", `${pct}% (${(evt.loaded / 1024).toFixed(0)} KB)`, false, true);
      }
    },
    () => {
      const exportErr = godotDiag?.error ? `\n\nGodot Export Error:\n${godotDiag.error}` : "";
      webStatsText = "Status: FAILED (GLB not found or failed to parse)";
      renderDiagnostics();
      setStatus(
        "No Exported Charger GLB Found",
        `Expected: ${GLB_URL}\n\nThis viewer NEVER renders a fake replacement car.\nRun GitHub Actions → "Export Car Lab GLB & Deploy Browser Preview" once godot/scripts/development/car_lab/charger_v2_drivable_car.gd is present on main.${exportErr}`,
        true,
        true
      );
      diagDrawer.hidden = false;
      btnDiag.setAttribute("aria-expanded", "true");
    }
  );
}

// UI bindings
btnDiag.addEventListener("click", () => {
  const nextHidden = !diagDrawer.hidden;
  diagDrawer.hidden = nextHidden;
  btnDiag.setAttribute("aria-expanded", String(!nextHidden));
  btnDiag.classList.toggle("active", !nextHidden);
});

btnDiagClose.addEventListener("click", () => {
  diagDrawer.hidden = true;
  btnDiag.setAttribute("aria-expanded", "false");
  btnDiag.classList.remove("active");
});

btnFullscreen.addEventListener("click", async () => {
  try {
    if (!document.fullscreenElement) {
      await document.documentElement.requestFullscreen();
      btnFullscreen.textContent = "Exit";
      btnFullscreen.classList.add("active");
    } else {
      await document.exitFullscreen();
      btnFullscreen.textContent = "Full";
      btnFullscreen.classList.remove("active");
    }
  } catch {
    btnFullscreen.textContent = "N/A";
  }
});

document.addEventListener("fullscreenchange", () => {
  const fs = Boolean(document.fullscreenElement);
  btnFullscreen.textContent = fs ? "Exit" : "Full";
  btnFullscreen.classList.toggle("active", fs);
});

btnLight.addEventListener("click", () => applyLightPreset(lightIdx + 1));

btnGrid.addEventListener("click", () => {
  gridVisible = !gridVisible;
  floorMat.map = gridVisible ? gridTexture : null;
  floorMat.needsUpdate = true;
  btnGrid.classList.toggle("active", gridVisible);
});

btnSpin.addEventListener("click", () => {
  autoSpin = !autoSpin;
  controls.autoRotate = autoSpin;
  controls.autoRotateSpeed = 1.1;
  btnSpin.classList.toggle("active", autoSpin);
});

btnHood.addEventListener("click", () => {
  if (!hoodPivot) return;
  hoodOpen = !hoodOpen;
  hoodTargetX = hoodOpen ? hoodBaseRotX + THREE.MathUtils.degToRad(56) : hoodBaseRotX;
  btnHood.textContent = hoodOpen ? "Hood: Open" : "Hood: Closed";
  btnHood.classList.toggle("active", hoodOpen);
});

function isViewPreset(value: string): value is ViewPreset {
  return (
    value === "hero" ||
    value === "front" ||
    value === "rear" ||
    value === "left" ||
    value === "right" ||
    value === "top" ||
    value === "reset"
  );
}

for (const btn of camButtons) {
  btn.addEventListener("click", () => {
    const raw = btn.dataset.view ?? "hero";
    setCameraView(isViewPreset(raw) ? raw : "hero");
  });
}

window.addEventListener("resize", () => {
  const w = window.innerWidth;
  const h = window.innerHeight;
  camera.aspect = w / h;
  camera.updateProjectionMatrix();
  renderer.setSize(w, h);
});

window.addEventListener("keydown", (e) => {
  if (e.repeat) return;
  switch (e.key.toLowerCase()) {
    case "1":
    case "r":
      setCameraView("hero");
      break;
    case "2":
      setCameraView("front");
      break;
    case "3":
      setCameraView("rear");
      break;
    case "4":
      setCameraView("left");
      break;
    case "5":
      setCameraView("right");
      break;
    case "6":
      setCameraView("top");
      break;
    case "h":
      btnHood.click();
      break;
    case "g":
      btnLight.click();
      break;
    case "t":
      btnSpin.click();
      break;
  }
});

// Main loop
const clock = new THREE.Clock();
function animate(): void {
  requestAnimationFrame(animate);
  const dt = Math.min(clock.getDelta(), 0.05);
  if (camLerpActive) {
    const alpha = 1 - Math.exp(-8.5 * dt);
    camera.position.lerp(targetCamPos, alpha);
    controls.target.lerp(targetLookAt, alpha);
    if (camera.position.distanceTo(targetCamPos) < 0.025 && controls.target.distanceTo(targetLookAt) < 0.015) {
      camLerpActive = false;
    }
  }
  if (hoodPivot) {
    const ha = 1 - Math.exp(-9.0 * dt);
    hoodPivot.rotation.x = THREE.MathUtils.lerp(hoodPivot.rotation.x, hoodTargetX, ha);
  }
  controls.update();
  renderer.render(scene, camera);
}

applyLightPreset(0);
void fetchDiagnostics().finally(() => loadExportedCharger());
animate();
