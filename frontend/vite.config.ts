import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import { resolve } from "path";

// Builds a single self-contained bundle into the engine's asset builds dir so
// hosts need no Node. Fixed filenames let the SPA shell reference them under
// both Propshaft and Sprockets.
export default defineConfig({
  plugins: [react()],
  build: {
    outDir: resolve(__dirname, "../app/assets/builds/huddle_chat"),
    emptyOutDir: true,
    rollupOptions: {
      input: resolve(__dirname, "src/main.tsx"),
      output: {
        format: "iife",
        name: "HuddleChatApp",
        inlineDynamicImports: true,
        entryFileNames: "huddle_chat.js",
        assetFileNames: "huddle_chat.[ext]",
      },
    },
  },
  server: {
    port: 5173,
    proxy: {
      "/chat/api": "http://localhost:3000",
    },
  },
});
