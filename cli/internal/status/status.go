// Package status tells the terminal what Amber is doing with the Program
// Status Protocol (OSC 7501): working on plugins, waiting for a confirmation,
// done, or failed. Terminals that do not know the sequence ignore it.
//
// Spec: https://www.superlogical.com/rex/docs/build/program-status
package status

import (
	"encoding/base64"
	"fmt"
	"io"
	"strings"
	"unicode"
	"unicode/utf8"
)

// State is a Program Status Protocol state.
type State string

const (
	Idle    State = "idle"
	Working State = "working"
	Done    State = "done"
	Blocked State = "blocked"
	Error   State = "error"
)

// KindPermission is the blocked kind for a yes/no confirmation.
const KindPermission = "permission"

// app identifies Amber's records to the terminal.
const app = "amber"

// maxMsg is the protocol's limit on a decoded msg.
const maxMsg = 2048

// Report is one status report for the root record.
type Report struct {
	State State
	// Kind says what a Blocked report waits for; ignored for other states.
	Kind string
	// Progress is 0–100 for Working and Blocked; negative means unknown.
	Progress int
	// Msg is one line about what Amber is doing, waiting for, or finished.
	Msg string
}

// Sequence encodes r as an OSC 7501 report.
func (r Report) Sequence() string {
	var b strings.Builder
	b.WriteString("\x1b]7501;state=")
	b.WriteString(string(r.State))
	if r.State == Blocked && r.Kind != "" {
		b.WriteString(":kind=" + r.Kind)
	}
	if (r.State == Working || r.State == Blocked) && r.Progress >= 0 {
		fmt.Fprintf(&b, ":progress=%d", min(r.Progress, 100))
	}
	b.WriteString(":app=" + app)
	if msg := oneLine(r.Msg); msg != "" {
		b.WriteString(":msg=" + base64.StdEncoding.EncodeToString([]byte(msg)))
	}
	b.WriteString("\x1b\\")
	return b.String()
}

// Write sends r to w.
func Write(w io.Writer, r Report) {
	_, _ = io.WriteString(w, r.Sequence())
}

// oneLine replaces control characters, which would make the terminal discard
// the report, and cuts the text to the protocol's length limit.
func oneLine(s string) string {
	s = strings.Map(func(r rune) rune {
		if unicode.IsControl(r) {
			return ' '
		}
		return r
	}, strings.ToValidUTF8(s, "?"))
	s = strings.TrimSpace(s)
	if len(s) <= maxMsg {
		return s
	}
	s = s[:maxMsg]
	for !utf8.ValidString(s) {
		s = s[:len(s)-1]
	}
	return s
}
