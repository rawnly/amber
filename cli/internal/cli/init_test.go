package cli

import (
	"os/exec"
	"strings"
	"testing"
)

func TestInitCodeAddsDirOnce(t *testing.T) {
	dir := `/tmp/it's a $dir\x/.amber/bin`
	for _, shell := range initShells {
		code, err := initCode(shell, dir)
		if err != nil {
			t.Fatal(err)
		}
		bin, err := exec.LookPath(shell)
		if err != nil {
			t.Logf("%s not installed; skipping", shell)
			continue
		}
		// Source twice: the second run must not add the directory again.
		script := code + code
		if shell == "fish" {
			script += "string join \\n $PATH\n"
		} else {
			script += "printf '%s\\n' \"$PATH\" | tr : '\\n'\n"
		}
		out, err := exec.Command(bin, "-c", script).CombinedOutput()
		if err != nil {
			t.Fatalf("%s: %v\n%s", shell, err, out)
		}
		lines := strings.Split(strings.TrimSpace(string(out)), "\n")
		if lines[0] != dir {
			t.Errorf("%s: PATH starts with %q, want %q", shell, lines[0], dir)
		}
		count := 0
		for _, line := range lines {
			if line == dir {
				count++
			}
		}
		if count != 1 {
			t.Errorf("%s: directory appears %d times in PATH", shell, count)
		}
	}
}

func TestInitRejectsUnknownShell(t *testing.T) {
	if _, err := initCode("pwsh", "/x"); err == nil || !strings.Contains(err.Error(), "unsupported shell") {
		t.Fatalf("got %v", err)
	}
}

func TestDefaultRootFollowsXDG(t *testing.T) {
	t.Setenv("XDG_DATA_HOME", "/data")
	if root, _ := defaultRoot(); root != "/data/rex/plugins" {
		t.Fatalf("got %q", root)
	}
	t.Setenv("XDG_DATA_HOME", "")
	t.Setenv("HOME", "/home/me")
	if root, _ := defaultRoot(); root != "/home/me/.local/share/rex/plugins" {
		t.Fatalf("got %q", root)
	}
	// The XDG spec says to ignore a relative value, as amber.lua does.
	t.Setenv("XDG_DATA_HOME", "data")
	if root, _ := defaultRoot(); root != "/home/me/.local/share/rex/plugins" {
		t.Fatalf("got %q", root)
	}
}
