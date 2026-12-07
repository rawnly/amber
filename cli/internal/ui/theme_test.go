package ui

import (
	"image/color"
	"strings"
	"testing"

	tea "charm.land/bubbletea/v2"
	"charm.land/lipgloss/v2"
	"github.com/charmbracelet/colorprofile"
	"github.com/charmbracelet/x/ansi"
)

// On 16 colours the terminal shows whatever ANSI colour a palette entry
// converts to, so amber must not convert to the colour of failures, and amber
// text must not share warn's colour.
func TestSixteenColoursKeepAmberApartFromFail(t *testing.T) {
	t.Cleanup(func() {
		SetColorProfile(colorprofile.TrueColor)
		SetDarkBackground(true)
	})
	SetColorProfile(colorprofile.ANSI)
	to16 := colorprofile.ANSI.Convert

	for _, dark := range []bool{true, false} {
		SetDarkBackground(dark)
		accent, fail, warn := to16(colorAccent), to16(colorRed), to16(colorYellow)
		if accent != ansi.Yellow {
			t.Errorf("dark=%v: accent = %v, want ANSI yellow", dark, accent)
		}
		if accent == fail {
			t.Errorf("dark=%v: accent and fail are both %v", dark, accent)
		}
		if _, plain := colorAccentText.(lipgloss.NoColor); !plain {
			text := to16(colorAccentText)
			if text == fail || text == warn {
				t.Errorf("dark=%v: accent text %v matches fail %v or warn %v", dark, text, fail, warn)
			}
		}
		if warn == ansi.Red || warn == ansi.BrightRed {
			t.Errorf("dark=%v: warn is red (%v)", dark, warn)
		}
		for name, grey := range map[string]color.Color{"muted": colorMuted, "faint": colorFaint} {
			if g := to16(grey); g == warn || g == accent {
				t.Errorf("dark=%v: %s text %v looks like warn or amber", dark, name, g)
			}
		}
	}

	SetColorProfile(colorprofile.TrueColor)
	if !sameColor(colorAccent, lipgloss.Color("#FFB000")) {
		t.Errorf("truecolor accent = %v", colorAccent)
	}
}

func sameColor(a, b color.Color) bool {
	r1, g1, b1, a1 := a.RGBA()
	r2, g2, b2, a2 := b.RGBA()
	return r1 == r2 && g1 == g2 && b1 == b2 && a1 == a2
}

func TestSetDarkBackgroundSwitchesPalette(t *testing.T) {
	t.Cleanup(func() { SetDarkBackground(true) })

	SetDarkBackground(false)
	if !sameColor(colorText, lipgloss.Color("#1C1B1A")) {
		t.Errorf("light text = %v, want ink", colorText)
	}
	if !sameColor(colorAccentText, lipgloss.Color("#9A5B00")) {
		t.Errorf("light accent text = %v, want amber deep", colorAccentText)
	}
	if !sameColor(colorAccent, lipgloss.Color("#FFB000")) || !sameColor(colorInk, lipgloss.Color("#1C1B1A")) {
		t.Error("the title badge must stay ink on amber on light backgrounds")
	}

	SetDarkBackground(true)
	if !sameColor(colorText, lipgloss.Color("#E6E1DC")) {
		t.Errorf("dark text = %v", colorText)
	}
	if !sameColor(colorMuted, lipgloss.Color("#9A9590")) {
		t.Errorf("dark muted = %v", colorMuted)
	}
	if !sameColor(colorAccentText, colorAccent) {
		t.Error("dark accent text should be the amber accent")
	}
}

func TestWindowFollowsTerminalBackground(t *testing.T) {
	t.Cleanup(func() { SetDarkBackground(true) })
	m := newModel(Options{})
	m.Update(tea.BackgroundColorMsg{Color: lipgloss.Color("#FAF7F2")})
	if !sameColor(colorText, lipgloss.Color("#1C1B1A")) {
		t.Fatalf("after a light background, text = %v", colorText)
	}
	if !sameColor(m.spin.Style.GetForeground(), lipgloss.Color("#9A5B00")) {
		t.Errorf("spinner kept the dark accent: %v", m.spin.Style.GetForeground())
	}
}

func TestTitleBadgeCarriesBrandGlyph(t *testing.T) {
	m := newModel(Options{})
	header := ansi.Strip(m.renderHeader(80))
	if !strings.Contains(header, iconBrand+" amber") {
		t.Fatalf("header %q lacks %q", header, iconBrand+" amber")
	}
}
