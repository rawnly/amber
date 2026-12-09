import path from "node:path";

interface Options {
  /** Doc file names (without .md) that the site publishes under /docs. */
  published: string[];
  /** Where a link to a file the site does not publish should go. */
  repoBlob: string;
  /** The deploy base, such as "/amber", put in front of /docs links. */
  base?: string;
}

/**
 * The docs are also read on GitHub, so their links are relative to the file:
 * `architecture.md`, `../README.md#-configuration`, `../assets/brand/logo.svg`.
 * On the site those would 404. A published doc becomes /docs/<name>; anything
 * else becomes a link into the repository.
 */
export default function rehypeDocs({ published, repoBlob, base = "" }: Options) {
  const docs = new Set(published);

  return (tree: any, file: any) => {
    const source: string = file?.path ?? file?.history?.[0] ?? "docs/page.md";
    // Every doc lives in docs/, so resolving against it is enough.
    if (path.basename(path.dirname(source)) !== "docs") return;

    const visit = (node: any) => {
      if (node.type === "element" && node.tagName === "a") {
        const href: unknown = node.properties?.href;
        if (typeof href === "string") node.properties.href = rewrite(href);
      }
      for (const child of node.children ?? []) visit(child);
    };

    // The page prints the doc's title above the body, so the markdown's own
    // leading h1 would be the second h1 on the page.
    const firstHeading = tree.children?.findIndex(
      (node: any) => node.type === "element" && node.tagName === "h1",
    );
    if (typeof firstHeading === "number" && firstHeading >= 0) {
      tree.children.splice(firstHeading, 1);
    }

    const rewrite = (href: string) => {
      if (!href.endsWith(".md") && !href.includes(".md#")) return href;

      const [rawTarget, anchor] = href.split("#");
      const resolved = path.posix.normalize(path.posix.join("docs", rawTarget));
      const name = path.posix.basename(resolved, ".md");
      const hash = anchor ? `#${anchor}` : "";

      if (resolved === `docs/${name}.md` && docs.has(name)) return `${base}/docs/${name}${hash}`;
      return `${repoBlob}/${resolved}${hash}`;
    };

    visit(tree);
  };
}
