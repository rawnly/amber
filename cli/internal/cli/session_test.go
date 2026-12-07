package cli

import (
	"os"
	"testing"
)

// /dev/null is a character device, so os.ModeCharDevice cannot answer this:
// amber redirecting stdout must print lines, not open the window.
func TestIsTerminalRejectsDevNull(t *testing.T) {
	f, err := os.OpenFile(os.DevNull, os.O_RDWR, 0)
	if err != nil {
		t.Fatal(err)
	}
	defer f.Close()
	if isTerminal(f) {
		t.Error("/dev/null is not a terminal; interactive() would open the window for a redirected run")
	}
}
