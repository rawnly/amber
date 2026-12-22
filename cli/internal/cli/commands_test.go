package cli

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"strings"
	"testing"
	"time"

	"github.com/rawnly/amber/cli/internal/amber"
	"github.com/rawnly/amber/cli/internal/engine"
	"github.com/rawnly/amber/cli/internal/ui"
)

type fakeCheckBackend struct {
	states map[string]engine.State
	checks map[string]engine.Check
	errs   map[string]error
}

func (f *fakeCheckBackend) Run(context.Context, engine.Op, *amber.Plugin, engine.Emit) (engine.Result, error) {
	return engine.Result{}, nil
}

func (f *fakeCheckBackend) Check(_ context.Context, p *amber.Plugin, _ engine.Emit) (engine.Check, error) {
	if err := f.errs[p.Name]; err != nil {
		return engine.Check{Plugin: p.Name}, err
	}
	return f.checks[p.Name], nil
}

func (f *fakeCheckBackend) State(_ context.Context, p *amber.Plugin) engine.State {
	if st, ok := f.states[p.Name]; ok {
		return st
	}
	return engine.State{Plugin: p.Name, Installed: true}
}

func (f *fakeCheckBackend) CleanPlan(context.Context, bool) ([]engine.CleanItem, error) {
	return nil, nil
}

func (f *fakeCheckBackend) Clean(context.Context, []engine.CleanItem) error {
	return nil
}

func TestOutdatedCommandHasJSONFlag(t *testing.T) {
	cmd := outdatedCommand(&globals{})
	if f := cmd.Flags().Lookup("json"); f == nil {
		t.Fatal("outdated command is missing --json flag")
	}
}

func TestWriteOutdatedJSONOrderAndFields(t *testing.T) {
	when := time.Date(2026, 12, 20, 14, 0, 0, 0, time.UTC)
	cur := strings.Repeat("a", 40)
	tgt := strings.Repeat("b", 40)
	same := strings.Repeat("c", 40)

	s := &ui.Session{
		Info: &amber.Info{Plugins: []amber.Plugin{
			{Name: "alice/first", Enabled: true, Version: "^1.2.0"},
			{Name: "bob/second", Enabled: true},
			{Name: "carol/missing", Enabled: true},
			{Name: "me/local", Enabled: true, LocalPath: true},
			{Name: "old/disabled", Enabled: false},
		}},
		Backend: &fakeCheckBackend{
			states: map[string]engine.State{
				"alice/first":   {Plugin: "alice/first", Installed: true},
				"bob/second":    {Plugin: "bob/second", Installed: true},
				"carol/missing": {Plugin: "carol/missing", Installed: false},
			},
			checks: map[string]engine.Check{
				"alice/first": {
					Plugin:    "alice/first",
					Current:   cur,
					Target:    tgt,
					TargetRef: "v1.4.0",
					Outdated:  true,
					Commits: []engine.Commit{{
						Hash:    tgt,
						Subject: "fix: handle detached head",
						Author:  "Alice",
						When:    when,
					}},
				},
				"bob/second": {
					Plugin:    "bob/second",
					Current:   same,
					Target:    same,
					TargetRef: "origin/main",
					Outdated:  false,
				},
			},
		},
	}

	var buf bytes.Buffer
	if err := writeOutdatedJSON(context.Background(), &buf, s, "", 4); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	var got []outdatedItem
	if err := json.Unmarshal(buf.Bytes(), &got); err != nil {
		t.Fatalf("invalid JSON: %v\n%s", err, buf.String())
	}
	if len(got) != 2 {
		t.Fatalf("got %d items, want 2: %s", len(got), buf.String())
	}
	if got[0].Name != "alice/first" || got[0].Version != "^1.2.0" || !got[0].Outdated || got[0].TargetRef != "v1.4.0" {
		t.Fatalf("unexpected first item: %+v", got[0])
	}
	if len(got[0].Commits) != 1 || got[0].Commits[0].Hash != tgt || got[0].Commits[0].Subject != "fix: handle detached head" || !got[0].Commits[0].When.Equal(when) {
		t.Fatalf("unexpected commits: %+v", got[0].Commits)
	}
	if got[1].Name != "bob/second" || got[1].Outdated || got[1].Current != same || len(got[1].Commits) != 0 {
		t.Fatalf("unexpected second item: %+v", got[1])
	}
}

func TestWriteOutdatedJSONEmptyArray(t *testing.T) {
	s := &ui.Session{
		Info:    &amber.Info{},
		Backend: &fakeCheckBackend{},
	}
	var buf bytes.Buffer
	if err := writeOutdatedJSON(context.Background(), &buf, s, "", 2); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if strings.TrimSpace(buf.String()) != "[]" {
		t.Fatalf("got %q, want []", buf.String())
	}
}

func TestWriteOutdatedJSONSingleTarget(t *testing.T) {
	hash := strings.Repeat("d", 40)
	s := &ui.Session{
		Info: &amber.Info{Plugins: []amber.Plugin{
			{Name: "alice/one", Enabled: true},
			{Name: "bob/two", Enabled: true},
		}},
		Backend: &fakeCheckBackend{
			checks: map[string]engine.Check{
				"bob/two": {Plugin: "bob/two", Current: hash, Target: hash, TargetRef: "origin/main"},
			},
		},
	}
	var buf bytes.Buffer
	if err := writeOutdatedJSON(context.Background(), &buf, s, "bob/two", 2); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	var got []outdatedItem
	if err := json.Unmarshal(buf.Bytes(), &got); err != nil {
		t.Fatalf("invalid JSON: %v", err)
	}
	if len(got) != 1 || got[0].Name != "bob/two" {
		t.Fatalf("got %+v, want only bob/two", got)
	}
}

func TestWriteOutdatedJSONUnknownTargetErrors(t *testing.T) {
	s := &ui.Session{
		Info:    &amber.Info{},
		Backend: &fakeCheckBackend{},
	}
	var buf bytes.Buffer
	err := writeOutdatedJSON(context.Background(), &buf, s, "nobody/missing", 2)
	if err == nil || !strings.Contains(err.Error(), "unknown plugin") {
		t.Fatalf("got err=%v, want unknown plugin error", err)
	}
	if buf.Len() != 0 {
		t.Fatalf("expected empty stdout on target error, got %q", buf.String())
	}
}

func TestWriteOutdatedJSONPerPluginError(t *testing.T) {
	hash := strings.Repeat("e", 40)
	s := &ui.Session{
		Info: &amber.Info{Plugins: []amber.Plugin{
			{Name: "alice/ok", Enabled: true},
			{Name: "carol/broken", Enabled: true},
		}},
		Backend: &fakeCheckBackend{
			checks: map[string]engine.Check{
				"alice/ok": {Plugin: "alice/ok", Current: hash, Target: hash, TargetRef: "origin/main"},
			},
			errs: map[string]error{
				"carol/broken": errors.New("could not resolve host"),
			},
		},
	}
	var buf bytes.Buffer
	err := writeOutdatedJSON(context.Background(), &buf, s, "", 2)
	if !errors.Is(err, ui.ErrFailed) {
		t.Fatalf("got err=%v, want ui.ErrFailed", err)
	}
	var got []outdatedItem
	if err := json.Unmarshal(buf.Bytes(), &got); err != nil {
		t.Fatalf("stdout must remain valid JSON on per-plugin error: %v\n%s", err, buf.String())
	}
	if len(got) != 2 || got[0].Error != "" || got[1].Name != "carol/broken" || got[1].Error != "could not resolve host" {
		t.Fatalf("unexpected items: %+v", got)
	}
}
