package ui

import (
	"image/color"

	"charm.land/lipgloss/v2"
	"github.com/charmbracelet/colorprofile"
	"github.com/charmbracelet/x/ansi"
)

// Palette: an amber accent on warm greys, with the usual status colours, in a
// dark and a light variant (docs/brand.md). Amber as a background, behind ink
// text, is the same in both; as a text colour it darkens on light backgrounds.
var (
	colorAccent     color.Color // amber as a background: title badge, active button
	colorAccentText color.Color // amber as a text colour
	colorInk        color.Color // text on amber
	colorMuted      color.Color
	colorFaint      color.Color
	colorButton     color.Color
	colorText       color.Color
	colorGreen      color.Color
	colorRed        color.Color
	colorBlue       color.Color
	colorPurple     color.Color
	colorCyan       color.Color
	colorYellow     color.Color
)

var (
	styleTitle        lipgloss.Style
	styleButton       lipgloss.Style
	styleButtonActive lipgloss.Style
	styleKey          lipgloss.Style
	styleSection      lipgloss.Style
	styleCount        lipgloss.Style
	styleName         lipgloss.Style
	styleCursor       lipgloss.Style
	styleDim          lipgloss.Style
	styleFaint        lipgloss.Style
	styleHash         lipgloss.Style
	styleRef          lipgloss.Style
	styleOK           lipgloss.Style
	styleErr          lipgloss.Style
	styleWarn         lipgloss.Style
	styleLocal        lipgloss.Style
	styleAccent       lipgloss.Style
	styleBarOn        lipgloss.Style
	styleBarOff       lipgloss.Style
)

var (
	themeDark    = true
	themeProfile = colorprofile.TrueColor
)

func init() { applyTheme() }

// SetDarkBackground picks the palette for a dark or a light terminal
// background. The window calls it when the terminal reports its background;
// plain output keeps the dark palette unless the command detected a light one.
func SetDarkBackground(dark bool) {
	themeDark = dark
	applyTheme()
}

// SetColorProfile tells the palette how many colours the terminal has. Only
// 16-colour terminals change anything: there the nearest colour to amber is
// bright red, the colour of failures, so the accent is pinned to ANSI yellow
// instead, like the installer's. Other profiles downsample on output.
func SetColorProfile(p colorprofile.Profile) {
	themeProfile = p
	applyTheme()
}

func applyTheme() {
	pick := lipgloss.LightDark(themeDark)
	c := func(light, dark string) color.Color { return pick(lipgloss.Color(light), lipgloss.Color(dark)) }

	colorAccent = lipgloss.Color("#FFB000")
	colorAccentText = c("#9A5B00", "#FFB000")
	if themeProfile == colorprofile.ANSI {
		// Yellow (3) rather than bright yellow (11), which dark warn text
		// already lands on. Yellow text reads poorly on light backgrounds,
		// so there amber text falls back to the terminal's own foreground.
		colorAccent = ansi.Yellow
		colorAccentText = pick(lipgloss.NoColor{}, ansi.Yellow)
	}
	colorInk = lipgloss.Color("#1C1B1A")
	colorMuted = c("#6B6661", "#9A9590")
	colorFaint = c("#A6A29E", "#4A4744")
	colorButton = c("#E7E1D8", "#2E2C2A")
	colorText = c("#1C1B1A", "#E6E1DC")
	colorGreen = c("#4A7F3A", "#8BC37A")
	colorRed = c("#D02B2B", "#E8686A")
	colorBlue = c("#3A6EB0", "#7AA8E8")
	colorPurple = c("#9A4A9A", "#C49AE8")
	colorCyan = c("#237A7A", "#6CC4C4")
	colorYellow = c("#857500", "#E8C468")

	styleTitle = lipgloss.NewStyle().Bold(true).Foreground(colorInk).Background(colorAccent).Padding(0, 1)
	styleButton = lipgloss.NewStyle().Foreground(colorText).Background(colorButton).Padding(0, 1)
	styleButtonActive = lipgloss.NewStyle().Bold(true).Foreground(colorInk).Background(colorAccent).Padding(0, 1)
	styleKey = lipgloss.NewStyle().Foreground(colorAccentText)
	styleSection = lipgloss.NewStyle().Bold(true).Foreground(colorText)
	styleCount = lipgloss.NewStyle().Foreground(colorMuted)
	styleName = lipgloss.NewStyle().Foreground(colorText)
	styleCursor = lipgloss.NewStyle().Bold(true).Foreground(colorAccentText)
	styleDim = lipgloss.NewStyle().Foreground(colorMuted)
	styleFaint = lipgloss.NewStyle().Foreground(colorFaint)
	styleHash = lipgloss.NewStyle().Foreground(colorPurple)
	styleRef = lipgloss.NewStyle().Foreground(colorBlue)
	styleOK = lipgloss.NewStyle().Foreground(colorGreen)
	styleErr = lipgloss.NewStyle().Foreground(colorRed)
	styleWarn = lipgloss.NewStyle().Foreground(colorYellow)
	styleLocal = lipgloss.NewStyle().Foreground(colorCyan)
	styleAccent = lipgloss.NewStyle().Foreground(colorAccentText)
	styleBarOn = lipgloss.NewStyle().Foreground(colorAccentText)
	styleBarOff = lipgloss.NewStyle().Foreground(colorFaint)
}

// iconBrand is the brand glyph, the drop with its inclusion. It belongs in
// the window's title badge only, never in lists, where the icons below carry
// meaning.
const iconBrand = "◉"

// Icons, chosen to read without a Nerd Font.
const (
	iconInstalled = "●"
	iconMissing   = "○"
	iconFailed    = "✗"
	iconOutdated  = "↑"
	iconUpdated   = "✓"
	iconLocal     = "◆"
	iconDisabled  = "◌"
	iconBuild     = "⚙"
	iconCursor    = "›"
)
