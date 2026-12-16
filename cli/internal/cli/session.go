package cli

import (
	"context"
	"os"
	"time"

	"github.com/charmbracelet/x/term"

	"github.com/rawnly/amber/cli/internal/amber"
	"github.com/rawnly/amber/cli/internal/engine"
	"github.com/rawnly/amber/cli/internal/rex"
	"github.com/rawnly/amber/cli/internal/ui"
)

// globals are the flags shared by every command.
type globals struct {
	server   string
	noReload bool
	plain    bool
	parallel int
}

// conn is an open Rex connection with Amber's configuration.
type conn struct {
	client  *rex.Client
	info    *amber.Info
	session *ui.Session
}

func (g *globals) connect(ctx context.Context) (*conn, error) {
	dialCtx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()
	client, err := rex.Dial(dialCtx, g.server, Version)
	if err != nil {
		return nil, err
	}
	infoCtx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()
	info, err := amber.Fetch(infoCtx, client)
	if err != nil {
		client.Close()
		return nil, err
	}
	s := &ui.Session{
		Info:    info,
		Backend: engine.New(info, client),
		Refresh: func(ctx context.Context) (*amber.Info, error) { return amber.Fetch(ctx, client) },
	}
	if !g.noReload {
		s.Reload = func(ctx context.Context) ([]rex.Diagnostic, error) {
			ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
			defer cancel()
			return client.ReloadConfig(ctx)
		}
	}
	if info.AutoUpdate {
		s.CheckRelease = func(ctx context.Context) (ui.Release, error) {
			return checkAmberRelease(ctx, Version)
		}
	}
	return &conn{client: client, info: info, session: s}, nil
}

// checkAmberRelease reports a newer Amber release and how to install it. Source
// builds (version "dev") and Homebrew installs are handled by their own tools.
func checkAmberRelease(ctx context.Context, current string) (ui.Release, error) {
	if current == "" || current == "dev" {
		return ui.Release{}, nil
	}
	ctx, cancel := context.WithTimeout(ctx, 15*time.Second)
	defer cancel()
	rel, err := latestRelease(ctx)
	if err != nil {
		return ui.Release{}, err
	}
	newer, err := isNewer(rel.Tag, current)
	if err != nil || !newer {
		return ui.Release{}, err
	}
	command := "amber self-update"
	if exe, err := executablePath(); err == nil && isHomebrewPath(exe) {
		command = "brew upgrade " + brewFormula
	}
	return ui.Release{Tag: rel.Tag, Command: command}, nil
}

func (c *conn) Close() { c.client.Close() }

// interactive reports whether stdin and stdout are terminals.
func interactive() bool {
	return isTerminal(os.Stdout) && isTerminal(os.Stdin)
}

// isTerminal reports whether f is a terminal. A character-device check is not
// enough: /dev/null is one too, and a redirected run must print lines instead
// of opening the window.
func isTerminal(f *os.File) bool {
	return term.IsTerminal(f.Fd())
}
