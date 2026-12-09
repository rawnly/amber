import { highlightLines } from "./highlight.ts";

/**
 * Colours ```lua blocks in Markdown with the same highlighter as the homepage,
 * so the docs and the homepage agree. Astro's own Shiki pass skips Lua
 * (`excludeLangs` in astro.config.mjs) and leaves a plain
 * `<pre><code class="language-lua">` for this plugin.
 */
export default function rehypeLua() {
  return (tree: any) => {
    const visit = (node: any) => {
      if (node.type === "element" && node.tagName === "pre") {
        const code = node.children?.find((child: any) => child.tagName === "code");
        const classes: unknown = code?.properties?.className;
        if (Array.isArray(classes) && classes.includes("language-lua")) {
          const source = text(code).replace(/\n$/, "");
          code.children = highlightLines(source, "lua").flatMap((line, index) => [
            ...(index > 0 ? [{ type: "text", value: "\n" }] : []),
            ...line.map((span) =>
              span.colour
                ? {
                    type: "element",
                    tagName: "span",
                    properties: { style: `color:${span.colour}` },
                    children: [{ type: "text", value: span.text }],
                  }
                : { type: "text", value: span.text },
            ),
          ]);
          return;
        }
      }
      for (const child of node.children ?? []) visit(child);
    };
    visit(tree);
  };
}

const text = (node: any): string =>
  node.type === "text" ? node.value : (node.children ?? []).map(text).join("");
