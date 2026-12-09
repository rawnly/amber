import { defineCollection } from "astro:content";
import { glob } from "astro/loaders";

// The site renders the repository's own docs, so there is one copy of them.
// They carry no frontmatter (GitHub would print it); titles and order come from
// src/lib/docs.ts instead. brand.md stays in the repository only.
const docs = defineCollection({
  loader: glob({ pattern: ["*.md", "!brand.md"], base: "../docs" }),
});

export const collections = { docs };
