# Brand

amber is a plugin manager for Rex. The drop holds a plugin at one commit, the lockfile remembers it, and `amber install` is the only moment anything changes.

> Config load never installs. Nothing moves until you say so.

## Logo

The mark is an amber drop with a dark inclusion: the plugin, held at its commit.

| File | Use |
|---|---|
| [`assets/brand/logo.svg`](../assets/brand/logo.svg) | Amber drop. On dark and light backgrounds. |
| [`assets/brand/logo-ink.svg`](../assets/brand/logo-ink.svg) | Ink drop with an amber inclusion. On amber backgrounds. |
| [`assets/brand/readme-header-dark.png`](../assets/brand/readme-header-dark.png), [`readme-header-light.png`](../assets/brand/readme-header-light.png) | README header: drop and wordmark, transparent, 1200×240 at 2x. |
| [`assets/brand/social-card.png`](../assets/brand/social-card.png) | GitHub social preview, 1280×640 at 2x. |

- Don't stretch, rotate, recolour, outline or add effects to the mark.
- The wordmark is "amber", always lowercase, set in JetBrains Mono with -4% letter spacing: extrabold in the logo images, bold on the website.

## Palette

Amber on warm black, as defined in `cli/internal/ui/theme.go`. Contrast ratios are WCAG, against the background in each table. The website uses the same accent and status colours on neutral surfaces; see [Website](#website).

### Dark

| Name | Hex | Use |
|---|---|---|
| amber | `#FFB000` | Badge and active button background, accent text. 9.4:1 on ink |
| ink | `#1C1B1A` | Background, and text on amber |
| text | `#E6E1DC` | Text. 13.2:1 |
| muted | `#9A9590` | Paths, hints, secondary text. 5.8:1 |
| faint | `#4A4744` | Dividers, empty progress |
| button | `#2E2C2A` | Inactive button background |
| ok | `#8BC37A` | Installed, updated |
| fail | `#E8686A` | Errors |
| ref | `#7AA8E8` | Branches and tags |
| commit | `#C49AE8` | Commit hashes |
| local | `#6CC4C4` | Local plugins |
| warn | `#E8C468` | Warnings, updates available |

### Light

| Name | Hex | Use |
|---|---|---|
| amber | `#FFB000` | Badge and active button background only. 1.7:1 as text, so never as text |
| amber deep | `#9A5B00` | Amber as a text colour. 5.1:1 on paper |
| paper | `#FAF7F2` | Background in graphics and docs |
| ink | `#1C1B1A` | Text, and text on amber. 16.1:1 |
| muted | `#6B6661` | Secondary text. 5.3:1 |
| faint | `#A6A29E` | Dividers, hints, empty progress. Neutral enough to stay grey on 16 colours |
| button | `#E7E1D8` | Inactive button background |
| ok | `#4A7F3A` | 4.5:1 |
| fail | `#D02B2B` | 4.8:1 |
| ref | `#3A6EB0` | 4.9:1 |
| commit | `#9A4A9A` | 5.1:1 |
| local | `#237A7A` | 4.8:1 |
| warn | `#857500` | 4.3:1 |

The logo's highlight is `#FFD780`.

The plugin window asks the terminal for its background and colour count, and picks the palette to match. On 256 colours amber becomes 214 (`#FFAF00`), practically the same.

### 16 colours

Left alone, amber would land on bright red (9), the colour of failures. So on 16 colours amber is pinned to yellow (3), like the installer's ANSI 33:

| | Amber block | Amber text | Warn | Fail |
|---|---|---|---|---|
| Dark | yellow (3) | yellow (3) | bright yellow (11) | bright red (9) |
| Light | yellow (3) | terminal foreground | yellow (3) | bright red (9) |

Yellow text reads poorly on light backgrounds, so there amber text (keys, cursor, spinner, progress) drops to the terminal's own foreground, and warn keeps yellow. The other light status colours also land on ANSI colours of their own: ok 2, ref 4, commit 5, local 6.

## In the terminal

The title badge is the wordmark: `◉ amber` in ink on amber.

- `◉` (U+25C9) is the brand glyph: the drop and its inclusion in one character. single width, no Nerd Font needed.
- It goes in the badge only. Never in lists, where `●` `○` `◆` `◌` already mean installed, missing, local and disabled.
- Amber is a block, warn is text. On 16 colours both can be yellow; the badge and buttons stay recognisable as blocks, and warnings carry `↑` or `!`.

## Website

The site in `site/` is dark only. Its tokens live in `site/src/styles/global.css`.

| Name | Hex | Use |
|---|---|---|
| bg | `#181818` | Page background |
| panel | `#1F1F1F` | Cards, code blocks, the install box, the footer |
| button | `#272727` | Buttons, hover backgrounds, the current item |
| line | `#313131` | Rings around cards and panels |

- Backgrounds are flat. The one gradient is on the hero heading's text, `#FFFFFF` to `#9B9B9B`, left to right.
- Cards get a ring all the way around, never a border on one side.
- Font sizes, spacing and corner radii come from Tailwind's default scales. Headings are bold at most.
- Everything that moves uses one curve, `cubic-bezier(0.32, 0.72, 0, 1)`. Sections fade up once as they scroll into view; buttons and cards shrink to 98% when pressed. Reduced motion turns movement off.
- Code is coloured with Rex's Juniper Smoke theme, as Neovim shows it: purple keywords, red locals, blue calls and table braces, green strings, yellow numbers. The colours and the Lua rules live in `site/src/lib/highlight.ts`.

## Type

One monospace: [JetBrains Mono](https://www.jetbrains.com/lp/mono/) (OFL). Extrabold for the logo's wordmark, bold for headings on the site, medium and regular for everything else. Inter only for long text on the site or in docs, never in the logo.

## Tone

Dry, a little self-aware. Say what happened and stop. Sentence case for headings, labels and buttons; the name stays lowercase, "amber", even at the start of a sentence.

| Like this | Not like this |
|---|---|
| Installed 3 plugins. Nothing else changed. | 🚀 Blazingly fast plugin management! |
| Config load never installs. `amber install` does. | Your plugins, preserved for 40 million years |
| Familiar at a glance. | The standard plugin manager for Rex. |

No hype, no superlatives. Name other tools only to credit them, as the footer credits lazy.nvim; don't compare against them.
