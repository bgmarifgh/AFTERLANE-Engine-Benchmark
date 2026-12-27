import { defineConfig } from "vite";

export default defineConfig({
  base: process.env.PAGES_BASE_PATH || "./",
  build: {
    target: "es2022",
    outDir: "dist",
    sourcemap: false,
    chunkSizeWarningLimit: 1800
  },
  server: {
    host: "0.0.0.0",
    port: 5174
  }
});
