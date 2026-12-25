import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";

export default defineConfig({
  plugins: [react(), tailwindcss()],
  server: {
    port: 5173,
    strictPort: true,
    fs: {
      // Allow importing the canonical synthetic sample JSON from ../samples
      // for the explicit development mock mode.
      allow: [".."],
    },
  },
  preview: {
    port: 4173,
    strictPort: true,
  },
});
