export interface InputCallbacks {
  onInteract: () => void;
  onToggleCycle: () => void;
  onToggleShadows: () => void;
  onZoom: (delta: number) => void;
  onCameraDrag: (dx: number, dy: number) => void;
  onStartBench: () => void;
  onExportJson: () => void;
}

export class HudInputController {
  moveX = 0;
  moveY = 0;
  sprintActive = false;

  private keys = new Set<string>();
  private joyId: number | null = null;
  private joyOriginX = 0;
  private joyOriginY = 0;
  private joyRadius = 52;
  private dragId: number | null = null;
  private dragLastX = 0;
  private dragLastY = 0;

  private metricsCard: HTMLDivElement;
  private metricsText: HTMLDivElement;
  private budgetFill: HTMLDivElement;
  private statusEl: HTMLDivElement;
  private promptEl: HTMLDivElement;
  private joyKnob: HTMLDivElement;
  private sprintBtn: HTMLButtonElement;
  private shadowBtn: HTMLButtonElement;
  private cycleBtn: HTMLButtonElement;
  private benchBtn: HTMLButtonElement;

  constructor(canvas: HTMLCanvasElement, root: HTMLElement, engineTitle: string, cb: InputCallbacks) {
    this.metricsCard = document.createElement("div");
    this.metricsCard.className = "metrics-card";
    const title = document.createElement("div");
    title.className = "metrics-title";
    title.textContent = engineTitle;
    this.metricsText = document.createElement("div");
    this.metricsText.textContent = "Initializing...";
    const track = document.createElement("div");
    track.className = "budget-track";
    this.budgetFill = document.createElement("div");
    this.budgetFill.className = "budget-fill";
    track.appendChild(this.budgetFill);
    const settingsEl = document.createElement("div");
    settingsEl.className = "metrics-settings";
    settingsEl.textContent = "Seed 133742 · 256m · 500T/100R/50I · DPR≤1.5 · 1024px shd";
    this.statusEl = document.createElement("div");
    this.statusEl.className = "metrics-note";
    this.statusEl.textContent = "Prototype only — not yet tested on physical Redmi Note 7 Pro";
    this.metricsCard.append(title, this.metricsText, track, settingsEl, this.statusEl);
    root.appendChild(this.metricsCard);

    const rotateHint = document.createElement("div");
    rotateHint.className = "rotate-hint";
    rotateHint.textContent = "Rotate phone to landscape for consistent benchmark view";
    root.appendChild(rotateHint);

    // Top-right controls
    const topBar = document.createElement("div");
    topBar.className = "top-actions";
    this.benchBtn = this.makeBtn("2m Run", cb.onStartBench);
    const jsonBtn = this.makeBtn("JSON", cb.onExportJson);
    this.shadowBtn = this.makeBtn("Shd:ON", cb.onToggleShadows);
    this.cycleBtn = this.makeBtn("Sky:ON", cb.onToggleCycle);
    const fsBtn = this.makeBtn("FS", () => this.toggleFullscreen());
    const hudBtn = this.makeBtn("HUD", () => this.metricsCard.classList.toggle("collapsed"));
    topBar.append(this.benchBtn, jsonBtn, this.shadowBtn, this.cycleBtn, fsBtn, hudBtn);
    root.appendChild(topBar);

    this.promptEl = document.createElement("div");
    this.promptEl.className = "prompt";
    this.promptEl.textContent = "Tap Interact [E] to collect target";
    root.appendChild(this.promptEl);

    const joyBase = document.createElement("div");
    joyBase.className = "joy-base";
    this.joyKnob = document.createElement("div");
    this.joyKnob.className = "joy-knob";
    joyBase.appendChild(this.joyKnob);
    root.appendChild(joyBase);

    const bottomBar = document.createElement("div");
    bottomBar.className = "bottom-actions";
    const zoomOut = this.makeBtn("-", () => cb.onZoom(1.6));
    const zoomIn = this.makeBtn("+", () => cb.onZoom(-1.6));
    this.sprintBtn = this.makeBtn("Sprint", () => {
      this.sprintActive = !this.sprintActive;
      this.sprintBtn.classList.toggle("active", this.sprintActive);
      this.sprintBtn.textContent = this.sprintActive ? "Run*" : "Sprint";
    });
    const interactBtn = this.makeBtn("Interact", cb.onInteract);
    bottomBar.append(zoomOut, zoomIn, this.sprintBtn, interactBtn);
    root.appendChild(bottomBar);

    this.bindEvents(canvas, cb);
  }

  private makeBtn(label: string, onClick: () => void): HTMLButtonElement {
    const btn = document.createElement("button");
    btn.className = "hud-btn";
    btn.type = "button";
    btn.textContent = label;
    btn.addEventListener("click", (e) => {
      e.stopPropagation();
      onClick();
    });
    return btn;
  }

  private bindEvents(canvas: HTMLCanvasElement, cb: InputCallbacks): void {
    window.addEventListener("keydown", (e) => {
      this.keys.add(e.code);
      if (e.code === "KeyE" || e.code === "Space") cb.onInteract();
      if (e.code === "KeyP") cb.onToggleCycle();
    });
    window.addEventListener("keyup", (e) => this.keys.delete(e.code));

    canvas.addEventListener("contextmenu", (e) => e.preventDefault());
    canvas.addEventListener("touchstart", (e) => e.preventDefault(), { passive: false });
    canvas.addEventListener("touchmove", (e) => e.preventDefault(), { passive: false });
    window.addEventListener("gesturestart", (e) => e.preventDefault());

    canvas.addEventListener(
      "wheel",
      (e) => {
        e.preventDefault();
        cb.onZoom(Math.sign(e.deltaY) * 1.1);
      },
      { passive: false }
    );

    canvas.addEventListener("pointerdown", (e) => {
      canvas.setPointerCapture(e.pointerId);
      const isTouch = e.pointerType === "touch";
      if (isTouch && e.clientX < window.innerWidth * 0.42 && e.clientY > window.innerHeight * 0.35 && this.joyId === null) {
        this.joyId = e.pointerId;
        this.joyOriginX = e.clientX;
        this.joyOriginY = e.clientY;
      } else if (this.dragId === null) {
        this.dragId = e.pointerId;
        this.dragLastX = e.clientX;
        this.dragLastY = e.clientY;
      }
    });

    canvas.addEventListener("pointermove", (e) => {
      if (e.pointerId === this.joyId) {
        let ox = e.clientX - this.joyOriginX;
        let oy = e.clientY - this.joyOriginY;
        const len = Math.hypot(ox, oy);
        if (len > this.joyRadius) {
          ox = (ox / len) * this.joyRadius;
          oy = (oy / len) * this.joyRadius;
        }
        this.moveX = ox / this.joyRadius;
        this.moveY = oy / this.joyRadius;
        this.joyKnob.style.transform = `translate(${ox * 0.65}px, ${oy * 0.65}px)`;
      } else if (e.pointerId === this.dragId) {
        cb.onCameraDrag(e.clientX - this.dragLastX, e.clientY - this.dragLastY);
        this.dragLastX = e.clientX;
        this.dragLastY = e.clientY;
      }
    });

    const release = (e: PointerEvent) => {
      if (e.pointerId === this.joyId) {
        this.joyId = null;
        this.moveX = 0;
        this.moveY = 0;
        this.joyKnob.style.transform = "translate(0px, 0px)";
      } else if (e.pointerId === this.dragId) {
        this.dragId = null;
      }
    };
    canvas.addEventListener("pointerup", release);
    canvas.addEventListener("pointercancel", release);
  }

  getCombinedMove(): { x: number; y: number; sprinting: boolean } {
    let x = this.moveX;
    let y = this.moveY;
    if (this.keys.has("KeyW") || this.keys.has("ArrowUp")) y -= 1;
    if (this.keys.has("KeyS") || this.keys.has("ArrowDown")) y += 1;
    if (this.keys.has("KeyA") || this.keys.has("ArrowLeft")) x -= 1;
    if (this.keys.has("KeyD") || this.keys.has("ArrowRight")) x += 1;
    const len = Math.hypot(x, y);
    if (len > 1) {
      x /= len;
      y /= len;
    }
    return { x, y, sprinting: this.sprintActive || this.keys.has("ShiftLeft") || this.keys.has("ShiftRight") };
  }

  setPromptVisible(visible: boolean): void {
    this.promptEl.classList.toggle("visible", visible);
  }

  setStatus(text: string): void {
    this.statusEl.textContent = text;
  }

  setBenchLabel(text: string): void {
    this.benchBtn.textContent = text;
  }

  setShadowLabel(enabled: boolean): void {
    this.shadowBtn.textContent = enabled ? "Shd:ON" : "Shd:OFF";
  }

  setCycleLabel(enabled: boolean): void {
    this.cycleBtn.textContent = enabled ? "Sky:ON" : "Sky:OFF";
  }

  private async toggleFullscreen(): Promise<void> {
    try {
      if (!document.fullscreenElement) {
        await document.documentElement.requestFullscreen();
        const orientation = screen.orientation as ScreenOrientation & { lock?: (mode: string) => Promise<void> };
        if (orientation && typeof orientation.lock === "function") {
          orientation.lock("landscape").catch(() => {});
        }
      } else {
        await document.exitFullscreen();
      }
    } catch {
      this.setStatus("Fullscreen unavailable on this browser");
    }
  }

  updateMetrics(text: string, frameMs: number): void {
    this.metricsText.textContent = text;
    const pct = Math.min(100, Math.max(4, (frameMs / 50) * 100));
    this.budgetFill.style.width = `${pct.toFixed(1)}%`;
    this.budgetFill.style.background = frameMs <= 33.3 ? "#3dc773" : "#eb5746";
  }
}
