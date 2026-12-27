export interface FrameStats {
  avgFps: number;
  low1PctFps: number;
  p50Ms: number;
  p95Ms: number;
  p99Ms: number;
  samples: number;
}

export type BenchPhase = "idle" | "warmup" | "recording" | "done";

interface PerfMemory {
  usedJSHeapSize: number;
  jsHeapSizeLimit: number;
}

const BUFFER_SIZE = 600;
const WARMUP_SEC = 120;
const RECORD_SEC = 300;

export class FrameMetrics {
  private ring = new Float32Array(BUFFER_SIZE);
  private ringIdx = 0;
  private ringFilled = 0;
  private recorded: number[] = [];
  phase: BenchPhase = "idle";
  elapsedSec = 0;
  peakHeapMiB: number | null = null;

  pushFrame(frameMs: number): void {
    this.ring[this.ringIdx] = frameMs;
    this.ringIdx = (this.ringIdx + 1) % BUFFER_SIZE;
    this.ringFilled = Math.min(this.ringFilled + 1, BUFFER_SIZE);

    const heap = this.getJsHeapMiB();
    if (heap !== null) {
      this.peakHeapMiB = this.peakHeapMiB === null ? heap : Math.max(this.peakHeapMiB, heap);
    }

    const dtSec = frameMs / 1000;
    if (this.phase === "warmup") {
      this.elapsedSec += dtSec;
      if (this.elapsedSec >= WARMUP_SEC) {
        this.phase = "recording";
        this.elapsedSec = 0;
      }
    } else if (this.phase === "recording") {
      this.elapsedSec += dtSec;
      this.recorded.push(frameMs);
      if (this.elapsedSec >= RECORD_SEC) {
        this.phase = "done";
      }
    }
  }

  startBenchmark(): void {
    this.phase = "warmup";
    this.elapsedSec = 0;
    this.recorded = [];
  }

  getRollingStats(): FrameStats {
    return this.computeStats(this.ring.subarray(0, this.ringFilled));
  }

  getExportStats(): FrameStats {
    if (this.recorded.length > 30) {
      return this.computeStats(this.recorded);
    }
    return this.getRollingStats();
  }

  getJsHeapMiB(): number | null {
    const perf = performance as Performance & { memory?: PerfMemory };
    if (perf.memory && typeof perf.memory.usedJSHeapSize === "number") {
      return perf.memory.usedJSHeapSize / 1048576;
    }
    return null;
  }

  private computeStats(src: ArrayLike<number>): FrameStats {
    const n = src.length;
    if (n === 0) {
      return { avgFps: 0, low1PctFps: 0, p50Ms: 0, p95Ms: 0, p99Ms: 0, samples: 0 };
    }
    const arr: number[] = new Array(n);
    let sum = 0;
    for (let i = 0; i < n; i++) {
      arr[i] = src[i];
      sum += src[i];
    }
    arr.sort((a, b) => a - b);
    const avgMs = sum / n;
    const p50 = arr[Math.min(n - 1, Math.floor(n * 0.5))];
    const p95 = arr[Math.min(n - 1, Math.floor(n * 0.95))];
    const p99 = arr[Math.min(n - 1, Math.floor(n * 0.99))];
    return {
      avgFps: 1000 / Math.max(avgMs, 0.001),
      low1PctFps: 1000 / Math.max(p99, 0.001),
      p50Ms: p50,
      p95Ms: p95,
      p99Ms: p99,
      samples: n
    };
  }
}

export function downloadJson(filename: string, payload: unknown): void {
  const blob = new Blob([JSON.stringify(payload, null, 2)], { type: "application/json" });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = filename;
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
