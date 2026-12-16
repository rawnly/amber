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
    id: "configuration",
    label: "Configuration",
    summary: "Spec and setup options, versions and the lockfile, imports, builds, and subdirectories.",
  },
  {
    id: "window",
    label: "Using Amber",
    summary: "CLI commands, the plugin window, key bindings, Rex actions, and the update check.",
  },
  {
    id: "troubleshooting",
    label: "Troubleshooting",
    summary: "Common failures and their fixes.",
  },
  {
    id: "architecture",
    label: "Architecture",
    summary: "The Lua library, the Go command, and the lockfile they share.",
  },
];

export const byId = (id: string) => docs.find((doc) => doc.id === id);
