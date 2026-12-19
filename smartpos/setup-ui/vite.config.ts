import path from "node:path"
import tailwindcss from "@tailwindcss/vite"
import react from "@vitejs/plugin-react"
import { defineConfig } from "vite"

export default defineConfig({
  base: "/setup/",
  plugins: [react(), tailwindcss()],
  resolve: {
    alias: {
      "@": path.resolve(import.meta.dirname, "./src"),
    },
  },
  build: {
    outDir: "../api/www",
    emptyOutDir: true,
  },
  server: {
    port: 5173,
    proxy: {
      "/setup/login": "http://127.0.0.1:9000",
      "/setup/filiais": "http://127.0.0.1:9000",
      "/setup/caixas": "http://127.0.0.1:9000",
      "/setup/caixa": "http://127.0.0.1:9000",
      "/setup/logo.png": "http://127.0.0.1:9000",
      "/setup/jota.png": "http://127.0.0.1:9000",
      "/status": "http://127.0.0.1:9000",
    },
  },
})
