// @ts-check
import { defineConfig } from "astro/config";
import tailwindcss from "@tailwindcss/vite";
import rehypeDocs from "./src/lib/rehype-docs.ts";
import rehypeLua from "./src/lib/rehype-lua.ts";
import { juniperTheme } from "./src/lib/highlight.ts";
import { docs } from "./src/lib/docs.ts";

// Served by GitHub Pages as a project site, under /amber.
const site = "https://rawnly.github.io";
const base = "/amber";

export default defineConfig({
  site,
  base,
  markdown: {
    // Code in the docs uses Rex's Juniper Smoke colours, like the homepage.
    // Lua needs context the theme cannot express, so rehype-lua colours it.
    syntaxHighlight: { type: "shiki", excludeLangs: ["lua"] },
    shikiConfig: { theme: juniperTheme },
    rehypePlugins: [
      rehypeLua,
      [
        rehypeDocs,
        {
          published: docs.map((doc) => doc.id),
          repoBlob: "https://github.com/rawnly/amber/blob/main",
          base,
        },
      ],
    ],
  },
  vite: {
    plugins: [tailwindcss()],
  },
});
