import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";

export default defineConfig({
  plugins: [react()],
  clearScreen: false,
  server: {
    host: "127.0.0.1",
    port: 1420,
    strictPort: true,
    // Rust sources and build artifacts are watched by Tauri, not Vite.
    // Watching Cargo's running build scripts causes EBUSY on Windows.
    watch: { ignored: ["**/src-tauri/**"] },
  },
  build: { target: ["es2022", "chrome105", "safari15"] },
});
