import { createHighlighter, type ThemeRegistration } from "shiki";

// Rex's Juniper Smoke theme (rawnly/rex-themes), coloured the way base16-nvim
// and Neovim's Lua treesitter queries colour it, so code on the site looks like
// it does in the editor.
export const juniper = {
  fg: "#ccd5cd", // base05: text, operators, punctuation, table keys
  comment: "#5d6a5f", // base03
  variable: "#d59090", // base08: locals and identifiers
  number: "#e3cea4", // base09
  type: "#d3bb8b", // base0A
  string: "#99bd9b", // base0B
  func: "#8ea8c0", // base0D: calls, and the braces of a table constructor
  keyword: "#b39cbb", // base0E
};

/**
 * The same palette as a Shiki theme, for the languages that need no context
 * (shell, JSON) in the docs' Markdown. Lua goes through `highlight` instead.
 */
export const juniperTheme: ThemeRegistration = {
  name: "juniper-smoke",
  type: "dark",
  colors: { "editor.background": "#1f1f1f", "editor.foreground": juniper.fg },
  tokenColors: [
    { settings: { foreground: juniper.fg } },
    { scope: ["comment", "punctuation.definition.comment"], settings: { foreground: juniper.comment } },
    { scope: ["string", "punctuation.definition.string"], settings: { foreground: juniper.string } },
    { scope: ["constant.numeric", "constant.language"], settings: { foreground: juniper.number } },
    { scope: ["keyword.operator"], settings: { foreground: juniper.fg } },
    // Shell arguments are unquoted strings to the grammar; Neovim shows them as text.
    { scope: ["string.unquoted.argument", "constant.other.option"], settings: { foreground: juniper.fg } },
    { scope: ["keyword", "storage"], settings: { foreground: juniper.keyword } },
    { scope: ["entity.name.function", "support.function"], settings: { foreground: juniper.func } },
    { scope: ["support.type.property-name"], settings: { foreground: juniper.variable } },
    { scope: ["variable"], settings: { foreground: juniper.variable } },
    { scope: ["entity.name.type", "support.type"], settings: { foreground: juniper.type } },
  ],
};

// The TextMate grammar is coarser than treesitter: locals and table keys are
// both `variable.other`, and braces carry no scope. Lua tokens are coloured
// from their scopes plus a little context instead of through a Shiki theme.
const highlighter = await createHighlighter({ themes: [juniperTheme], langs: ["lua"] });

type Piece = { text: string; scope: string };

/** A run of highlighted text; `colour` is unset for whitespace. */
export type Span = { text: string; colour?: string };

function colourOf(piece: Piece, previous: Piece | undefined, next: Piece | undefined): string {
  const { scope, text } = piece;
  if (scope.includes("comment")) return juniper.comment;
  if (scope.includes("string")) return juniper.string;
  if (scope.includes("constant.numeric")) return juniper.number;
  if (scope.includes("constant.language")) return juniper.number;
  if (scope.includes("keyword.operator")) return juniper.fg;
  if (scope.includes("keyword")) return juniper.keyword;
  if (scope.includes("function")) return juniper.func;
  if (scope.includes("variable")) {
    // `key = value` inside a table is a field; a local is followed by `=` too,
    // but comes right after `local`.
    const isField = next?.text === "=" && !previous?.scope.includes("keyword.local");
    return isField ? juniper.fg : juniper.variable;
  }
  if (text === "{" || text === "}") return juniper.func;
  return juniper.fg;
}

/** Lua source as lines of coloured spans. */
export function highlightLines(code: string, lang: "lua"): Span[][] {
  const { tokens } = highlighter.codeToTokens(code, {
    lang,
    theme: "juniper-smoke",
    includeExplanation: true,
  });

  return tokens.map((line) => {
    // Split unscoped runs such as ` } },` into single characters, so braces
    // and other punctuation can take different colours.
    const pieces: Piece[] = line.flatMap((token) =>
      (token.explanation ?? []).flatMap((part) => {
        const scope = part.scopes.map((s) => s.scopeName).join(" ");
        if (part.scopes.length > 1) return [{ text: part.content, scope }];
        return part.content
          .split(/(\s+|[{}(),.[\]])/)
          .filter(Boolean)
          .map((text) => ({ text, scope }));
      }),
    );
    const solid = pieces.filter((piece) => piece.text.trim());

    return pieces.map((piece) => {
      if (!piece.text.trim()) return { text: piece.text };
      const index = solid.indexOf(piece);
      return { text: piece.text, colour: colourOf(piece, solid[index - 1], solid[index + 1]) };
    });
  });
}

const escape = (text: string) =>
  text.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;");

/** The highlighted lines of `code`, as the inner markup of a `<code>`. */
export function highlight(code: string, lang: "lua"): string {
  return highlightLines(code, lang)
    .map((line) =>
      line
        .map((span) =>
          span.colour ? `<span style="color:${span.colour}">${escape(span.text)}</span>` : span.text,
        )
        .join(""),
    )
    .join("\n");
}
