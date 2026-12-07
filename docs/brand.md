# brand

amber is where rex plugins stay put. the drop holds a plugin at one commit, the lockfile remembers it, and `amber install` is the only moment anything changes.

> what you lock is what you load. nothing moves unless you say so.

## logo

the mark is an amber drop with a dark inclusion: the plugin, held at its commit.

| file | use |
|---|---|
| [`assets/brand/logo.svg`](../assets/brand/logo.svg) | amber drop. on dark and light backgrounds. |
| [`assets/brand/logo-ink.svg`](../assets/brand/logo-ink.svg) | ink drop with an amber inclusion. on amber backgrounds. |
| [`assets/brand/readme-header-dark.png`](../assets/brand/readme-header-dark.png), [`readme-header-light.png`](../assets/brand/readme-header-light.png) | readme header: drop and wordmark, transparent, 1200×240 at 2x. |
| [`assets/brand/social-card.png`](../assets/brand/social-card.png) | github social preview, 1280×640 at 2x. |

- don't stretch, rotate, recolour, outline or add effects to the mark.
- the wordmark is "amber", lowercase, set in jetbrains mono extrabold with -4% letter spacing.

## palette

amber on warm black, as defined in `cli/internal/ui/theme.go`. contrast ratios are wcag, against the background in each table.

### dark

| name | hex | use |
|---|---|---|
| amber | `#FFB000` | badge and active button background, accent text. 9.4:1 on ink |
| ink | `#1C1B1A` | background, and text on amber |
| text | `#E6E1DC` | text. 13.2:1 |
| muted | `#9A9590` | paths, hints, secondary text. 5.8:1 |
| faint | `#4A4744` | dividers, empty progress |
| button | `#2E2C2A` | inactive button background |
| ok | `#8BC37A` | installed, updated |
| fail | `#E8686A` | errors |
| ref | `#7AA8E8` | branches and tags |
| commit | `#C49AE8` | commit hashes |
| local | `#6CC4C4` | local plugins |
| warn | `#E8C468` | warnings, updates available |

### light

| name | hex | use |
|---|---|---|
| amber | `#FFB000` | badge and active button background only. 1.7:1 as text, so never as text |
| amber deep | `#9A5B00` | amber as a text colour. 5.1:1 on paper |
| paper | `#FAF7F2` | background in graphics and docs |
| ink | `#1C1B1A` | text, and text on amber. 16.1:1 |
| muted | `#6B6661` | secondary text. 5.3:1 |
| faint | `#A6A29E` | dividers, hints, empty progress. neutral enough to stay grey on 16 colours |
| button | `#E7E1D8` | inactive button background |
| ok | `#4A7F3A` | 4.5:1 |
| fail | `#D02B2B` | 4.8:1 |
| ref | `#3A6EB0` | 4.9:1 |
| commit | `#9A4A9A` | 5.1:1 |
| local | `#237A7A` | 4.8:1 |
| warn | `#857500` | 4.3:1 |

the logo's highlight is `#FFD780`.

the plugin window asks the terminal for its background and colour count, and picks the palette to match. on 256 colours amber becomes 214 (`#FFAF00`), practically the same.

### 16 colours

left alone, amber would land on bright red (9), the colour of failures. so on 16 colours amber is pinned to yellow (3), like the installer's ansi 33:

| | amber block | amber text | warn | fail |
|---|---|---|---|---|
| dark | yellow (3) | yellow (3) | bright yellow (11) | bright red (9) |
| light | yellow (3) | terminal foreground | yellow (3) | bright red (9) |

yellow text reads poorly on light backgrounds, so there amber text (keys, cursor, spinner, progress) drops to the terminal's own foreground, and warn keeps yellow. the other light status colours also land on ansi colours of their own: ok 2, ref 4, commit 5, local 6.

## in the terminal

the title badge is the wordmark: `◉ amber` in ink on amber.

- `◉` (U+25C9) is the brand glyph: the drop and its inclusion in one character. single width, no nerd font needed.
- it goes in the badge only. never in lists, where `●` `○` `◆` `◌` already mean installed, missing, local and disabled.
- amber is a block, warn is text. on 16 colours both can be yellow; the badge and buttons stay recognisable as blocks, and warnings carry `↑` or `!`.

## type

one monospace: [jetbrains mono](https://www.jetbrains.com/lp/mono/) (ofl). extrabold for the wordmark, medium and regular for everything else. inter only for long text on a site or in docs, never in the logo.

## tone

lowercase, dry, a little self-aware. say what happened and stop.

| like this | not like this |
|---|---|
| installed 3 plugins. nothing else changed. | 🚀 blazingly fast plugin management! |
| lazy.nvim, but for rex :) | the standard plugin manager for rex. |
| config load never installs. `amber install` does. | your plugins, preserved for 40 million years |

no hype, no superlatives, no comparisons with other tools.
