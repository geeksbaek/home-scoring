import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";
import path from "path";

export default defineConfig({
  plugins: [react(), tailwindcss()],
  base: "/home-scoring/",
  // 맥미니용 화면(scripts/build-macmini.sh)에는 자료를 넣지 않는다 — 맥미니가 배포할 때 합친다
  publicDir: process.env.HOME_SCORING_SHELL ? false : "public",
  resolve: {
    alias: {
      "@": path.resolve(__dirname, "./src"),
    },
  },
});
