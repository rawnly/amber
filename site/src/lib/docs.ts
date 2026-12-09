/**
 * The docs this site publishes, in reading order. The files live in the
 * repository's docs/ directory and are rendered as they are; this is only the
 * sidebar label, the one-line summary, and the order.
 */
export interface DocMeta {
  id: string;
  label: string;
  summary: string;
}

export const docs: DocMeta[] = [
  {
    id: "plugin-authoring",
    label: "Writing a plugin",
    summary: "The spec, the setup function, actions and key bindings, and how to test one.",
  },
  {
    id: "architecture",
    label: "Architecture",
    summary: "The Lua library, the Go command, and the lockfile they share.",
  },
];

export const byId = (id: string) => docs.find((doc) => doc.id === id);
