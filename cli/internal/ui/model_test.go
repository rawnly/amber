package ui

import (
	"context"
	"encoding/base64"
	"errors"
	"fmt"
	"os"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	"charm.land/bubbles/v2/spinner"
	tea "charm.land/bubbletea/v2"
	"charm.land/lipgloss/v2"
	"github.com/charmbracelet/x/ansi"

	"github.com/rawnly/amber/cli/internal/amber"
	"github.com/rawnly/amber/cli/internal/engine"
	"github.com/rawnly/amber/cli/internal/rex"
)

type fakeBackend struct {
	mu   sync.Mutex
	runs []string
	fail map[string]bool
}

func (f *fakeBackend) Run(_ context.Context, op engine.Op, p *amber.Plugin, emit engine.Emit) (engine.Result, error) {
	f.mu.Lock()
	f.runs = append(f.runs, string(op)+" "+p.Name)
	f.mu.Unlock()
	emit(engine.Event{Plugin: p.Name, Op: op, Stage: "fetching", Progress: 0.5})
	emit(engine.Event{Plugin: p.Name, Op: op, Progress: -1, Line: "From github.com:" + p.Name})
	if f.fail[p.Name] {
		return engine.Result{}, errors.New("not possible to fast-forward, aborting")
	}
	return engine.Result{Plugin: p.Name, Op: op, Status: engine.StatusUpdated,
		From: strings.Repeat("a", 40), To: strings.Repeat("b", 40),
		Commits: []engine.Commit{{Hash: strings.Repeat("b", 40), Subject: "fix: resize", When: time.Now().Add(-2 * time.Hour)}}}, nil
}

func (f *fakeBackend) Check(context.Context, *amber.Plugin, engine.Emit) (engine.Check, error) {
	return engine.Check{}, nil
}

func (f *fakeBackend) State(_ context.Context, p *amber.Plugin) engine.State {
	return engine.State{Plugin: p.Name, Installed: p.Name != "rawnly/pooh", Head: strings.Repeat("9", 40),
		Locked: strings.Repeat("9", 40), Branch: "main"}
}

func (f *fakeBackend) CleanPlan(context.Context, bool) ([]engine.CleanItem, error) { return nil, nil }
func (f *fakeBackend) Clean(context.Context, []engine.CleanItem) error             { return nil }

func testSession(b *fakeBackend) *Session {
	reloads := 0
	return &Session{
		Info: &amber.Info{Root: "/plugins", Plugins: []amber.Plugin{
			{Name: "rawnly/bracco", Enabled: true, Version: "feature/rex_plugin", LoadStatus: "loaded"},
			{Name: "rawnly/sex", Enabled: true, LoadStatus: "loaded", Build: []amber.BuildStep{{Type: "shell", Command: "make"}}},
			{Name: "rawnly/pooh", Enabled: true, LoadStatus: "missing"},
			{Name: "me/dev", Enabled: true, LocalPath: true, Dir: "/src/dev", LoadStatus: "loaded"},
			{Name: "old/thing", Enabled: false},
		}},
		Backend: b,
		Reload: func(context.Context) ([]rex.Diagnostic, error) {
			reloads++
			return nil, nil
		},
	}
}

// drive feeds msg to the model and runs the resulting commands until the
// model settles, like the Bubble Tea runtime would.
func drive(t *testing.T, m *model, msg tea.Msg) {
	t.Helper()
	queue := []tea.Msg{msg}
	for steps := 0; len(queue) > 0; steps++ {
		if steps > 500 {
			t.Fatal("model did not settle")
		}
		next := queue[0]
		queue = queue[1:]
		_, cmd := m.Update(next)
		queue = append(queue, runCmd(m, cmd)...)
	}
}

func runCmd(m *model, cmd tea.Cmd) []tea.Msg {
	if cmd == nil {
		return nil
	}
	// Commands that block (the event listener, timers) are dropped after a
	// moment; the test delivers events itself.
	done := make(chan tea.Msg, 1)
	go func() { done <- cmd() }()
	var msg tea.Msg
	select {
	case msg = <-done:
	case <-time.After(100 * time.Millisecond):
		return nil
	}
	switch msg := msg.(type) {
	case tea.BatchMsg:
		var out []tea.Msg
		for _, c := range msg {
			out = append(out, runCmd(m, c)...)
		}
		return out
	case nil, spinner.TickMsg:
		return nil
	}
	return []tea.Msg{msg}
}

func newTestModel(b *fakeBackend, op Op) *model {
	m := newModel(Options{Connect: func(context.Context) (*Session, error) { return testSession(b), nil }, Op: op, Version: "v0.2.0"})
	m.width, m.height = 110, 40
	return m
}

func TestUpdateAllShowsResultsAndReloads(t *testing.T) {
	b := &fakeBackend{fail: map[string]bool{"rawnly/sex": true}}
	m := newTestModel(b, OpUpdate)
	drive(t, m, connectedMsg{s: testSession(b)})
	// Events arrive on the channel; deliver what was sent.
	for len(m.events) > 0 {
		drive(t, m, <-m.events)
	}
	if len(b.runs) != 2 { // installed managed plugins only
		t.Fatalf("runs = %v", b.runs)
	}
	out := ansi.Strip(m.render())
	for _, want := range []string{"Failed (1)", "Updated (1)", "rawnly/sex", "not possible to fast-forward", "aaaaaaa → bbbbbbb", "Not installed (1)", "Local (1)", "Disabled (1)"} {
		if !strings.Contains(out, want) {
			t.Errorf("render is missing %q", want)
		}
	}
	if m.failures() != 1 || m.busy() {
		t.Fatalf("failures=%d busy=%v", m.failures(), m.busy())
	}
	if os.Getenv("AMBER_UI_SNAPSHOT") != "" {
		os.WriteFile(os.Getenv("AMBER_UI_SNAPSHOT"), []byte(m.render()), 0o644)
	}
}

func TestKeysRunOnePlugin(t *testing.T) {
	b := &fakeBackend{}
	m := newTestModel(b, OpNone)
	drive(t, m, connectedMsg{s: testSession(b)})
	m.cursor = 0
	target := m.current().p.Name
	drive(t, m, tea.KeyPressMsg{Code: 'u', Text: "u"})
	if len(b.runs) != 1 || b.runs[0] != "update "+target {
		t.Fatalf("runs = %v", b.runs)
	}
	drive(t, m, tea.KeyPressMsg{Code: tea.KeyEnter})
	if !m.current().expanded {
		t.Fatal("enter did not expand the plugin")
	}
	if !strings.Contains(ansi.Strip(m.render()), "fix: resize") {
		t.Fatal("details do not list the new commits")
	}
}

func TestActionsViewListsPluginsAndFiles(t *testing.T) {
	b := &fakeBackend{}
	s := testSession(b)
	s.Info.Actions = []amber.ActionInfo{
		{Name: "amber_install", Title: "Amber: Install Plugins", Args: "plugin?", Kind: amber.ActionFromAmber, Source: "amber"},
		{Name: "smart_splits_focus", Title: "Smart Splits: Focus Pane", Description: "Focus the pane in a direction.",
			Args: "direction, key?", Kind: amber.ActionFromPlugin, Source: "rawnly/smart-splits-backend-rex"},
		{Name: "popup", Title: "Toggle Popup", Kind: amber.ActionFromFile, Source: "/cfg/actions/popup.lua"},
	}
	m := newTestModel(b, OpNone)
	drive(t, m, connectedMsg{s: s})
	drive(t, m, tea.KeyPressMsg{Code: 'A', Text: "A"})
	if m.view != viewActions {
		t.Fatalf("view = %d, want actions", m.view)
	}
	out := ansi.Strip(m.render())
	for _, want := range []string{
		"Actions (A)", "Actions: 3", "Amber: 1", "Plugins: 1", "Files: 1",
		"amber (1)", "Amber: Install Plugins", "amber_install",
		"rawnly/smart-splits-backend-rex", "Smart Splits: Focus Pane", "smart_splits_focus",
		"direction, key?", "Focus the pane in a direction.",
		"from /cfg/actions/popup.lua", "Toggle Popup",
	} {
		if !strings.Contains(out, want) {
			t.Errorf("actions view is missing %q", want)
		}
	}
	drive(t, m, tea.KeyPressMsg{Code: tea.KeyEscape})
	if m.view != viewHome {
		t.Fatalf("esc left the actions view: view = %d", m.view)
	}
}

func TestActionsViewShowsFiveThenExpands(t *testing.T) {
	b := &fakeBackend{}
	s := testSession(b)
	add := func(kind, source, prefix string, n int) {
		for i := 1; i <= n; i++ {
			s.Info.Actions = append(s.Info.Actions, amber.ActionInfo{
				Name:  fmt.Sprintf("%s_%d", prefix, i),
				Title: fmt.Sprintf("%s %d", prefix, i),
				Kind:  kind, Source: source,
			})
		}
	}
	add(amber.ActionFromPlugin, "DeepanshuMishraa/leaf", "leaf", 7)
	add(amber.ActionFromFile, "/cfg/actions/notes.lua", "note", 6)
	m := newTestModel(b, OpNone)
	drive(t, m, connectedMsg{s: s})
	drive(t, m, tea.KeyPressMsg{Code: 'A', Text: "A"})

	out := ansi.Strip(m.render())
	for _, want := range []string{"DeepanshuMishraa/leaf (7)", "leaf 1", "leaf 5", "note 1", "note 5"} {
		if !strings.Contains(out, want) {
			t.Fatalf("collapsed view is missing %q:\n%s", want, out)
		}
	}
	for _, hidden := range []string{"leaf 6", "note 6"} {
		if strings.Contains(out, hidden) {
			t.Fatalf("collapsed view shows %q:\n%s", hidden, out)
		}
	}
	if !strings.Contains(out, "… 2 more · enter to expand") || !strings.Contains(out, "… 1 more · enter to expand") {
		t.Fatalf("collapsed view has no expander:\n%s", out)
	}

	drive(t, m, tea.KeyPressMsg{Code: tea.KeyEnter})
	if out := ansi.Strip(m.render()); !strings.Contains(out, "leaf 7") || strings.Contains(out, "… 2 more") || !strings.Contains(out, "… 1 more") {
		t.Fatalf("enter did not expand only the first source:\n%s", out)
	}

	drive(t, m, tea.KeyPressMsg{Code: 'j', Text: "j"})
	drive(t, m, tea.KeyPressMsg{Code: tea.KeyEnter})
	out = ansi.Strip(m.render())
	if !strings.Contains(out, "note 6") || strings.Contains(out, "enter to expand") {
		t.Fatalf("the second source did not expand:\n%s", out)
	}

	drive(t, m, tea.KeyPressMsg{Code: tea.KeyEnter})
	if out := ansi.Strip(m.render()); strings.Contains(out, "note 6") || !strings.Contains(out, "… 1 more") {
		t.Fatalf("enter did not collapse again:\n%s", out)
	}
}

func TestActionsViewKeepsItsOwnCursor(t *testing.T) {
	b := &fakeBackend{}
	s := testSession(b)
	s.Info.Actions = []amber.ActionInfo{
		{Name: "a_one", Title: "A One", Kind: amber.ActionFromPlugin, Source: "rawnly/bracco"},
		{Name: "b_one", Title: "B One", Kind: amber.ActionFromPlugin, Source: "rawnly/sex"},
	}
	m := newTestModel(b, OpNone)
	drive(t, m, connectedMsg{s: s})
	first := m.current().p.Name

	drive(t, m, tea.KeyPressMsg{Code: 'A', Text: "A"})
	drive(t, m, tea.KeyPressMsg{Code: 'j', Text: "j"})
	if m.actionCursor != 1 {
		t.Fatalf("actionCursor = %d, want 1", m.actionCursor)
	}
	drive(t, m, tea.KeyPressMsg{Code: tea.KeyEscape})
	if m.cursor != 0 || m.current().p.Name != first {
		t.Fatalf("the actions cursor moved the plugin cursor to %q", m.current().p.Name)
	}
}

func TestActionsViewPagesToTheEndOfALongSource(t *testing.T) {
	b := &fakeBackend{}
	s := testSession(b)
	for i := 1; i <= 24; i++ {
		s.Info.Actions = append(s.Info.Actions, amber.ActionInfo{
			Name:        fmt.Sprintf("leaf_%d", i),
			Title:       fmt.Sprintf("Leaf %d", i),
			Description: fmt.Sprintf("What leaf %d does.", i),
			Kind:        amber.ActionFromPlugin,
			Source:      "DeepanshuMishraa/leaf",
		})
	}
	m := newTestModel(b, OpNone)
	drive(t, m, connectedMsg{s: s})
	drive(t, m, tea.KeyPressMsg{Code: 'A', Text: "A"})
	drive(t, m, tea.KeyPressMsg{Code: tea.KeyEnter}) // expand the only source
	if out := ansi.Strip(m.render()); strings.Contains(out, "leaf_24") {
		t.Fatal("the whole source is already on screen; the test proves nothing")
	}
	for range 4 {
		drive(t, m, tea.KeyPressMsg{Code: 'd', Mod: tea.ModCtrl})
	}
	out := ansi.Strip(m.render())
	if !strings.Contains(out, "leaf_24") {
		t.Fatalf("paging down never reaches the last action:\n%s", out)
	}
	if m.scroll == 0 {
		t.Fatal("paging did not scroll")
	}
	// The cursor keys take the scroll back to the cursor.
	drive(t, m, tea.KeyPressMsg{Code: 'g', Text: "g"})
	if out := ansi.Strip(m.render()); !strings.Contains(out, "DeepanshuMishraa/leaf (24)") {
		t.Fatalf("g did not scroll back to the first source:\n%s", out)
	}
}

func TestReloadReplacesTheActionList(t *testing.T) {
	b := &fakeBackend{}
	s := testSession(b)
	s.Info.Actions = []amber.ActionInfo{{Name: "gone_soon", Title: "Gone Soon", Kind: amber.ActionFromFile, Source: "/cfg/actions/a.lua"}}
	m := newTestModel(b, OpNone)
	drive(t, m, connectedMsg{s: s})
	m.session.Reload = s.Reload
	drive(t, m, reloadMsg{info: &amber.Info{Actions: []amber.ActionInfo{
		{Name: "fresh", Title: "Fresh", Kind: amber.ActionFromFile, Source: "/cfg/actions/b.lua"},
	}}})

	drive(t, m, tea.KeyPressMsg{Code: 'A', Text: "A"})
	out := ansi.Strip(m.render())
	if !strings.Contains(out, "Fresh") || strings.Contains(out, "Gone Soon") {
		t.Fatalf("reload did not replace the actions:\n%s", out)
	}
}

func TestActionsViewSaysWhenThereAreNone(t *testing.T) {
	m := newTestModel(&fakeBackend{}, OpNone)
	drive(t, m, connectedMsg{s: testSession(&fakeBackend{})})
	drive(t, m, tea.KeyPressMsg{Code: 'A', Text: "A"})
	if out := ansi.Strip(m.render()); !strings.Contains(out, "No actions were registered.") {
		t.Fatalf("empty actions view: %s", out)
	}
}

func TestRenderFitsWidth(t *testing.T) {
	b := &fakeBackend{}
	m := newTestModel(b, OpNone)
	m.width = 60
	s := testSession(b)
	s.Info.Actions = []amber.ActionInfo{
		{Name: "leaf_pr", Title: "Leaf: Pull Requests & Issues", Description: strings.Repeat("A long description of what this action does. ", 4),
			Args: "target", Kind: amber.ActionFromPlugin, Source: "DeepanshuMishraa/leaf"},
		{Name: "popup", Title: "Toggle Popup", Kind: amber.ActionFromFile,
			Source: "/Users/someone/.config/rex/actions/a-very-long-directory-name/popup.lua"},
	}
	drive(t, m, connectedMsg{s: s})
	check := func(name string) {
		t.Helper()
		for i, line := range strings.Split(m.render(), "\n") {
			if w := lipgloss.Width(line); w > 60 {
				t.Errorf("%s: line %d is %d cells wide: %q", name, i, w, line)
			}
		}
	}
	check("home")
	drive(t, m, tea.KeyPressMsg{Code: 'A', Text: "A"})
	check("actions")
}

// slowBackend holds a job until cancelled, then takes a moment to clean up.
type slowBackend struct {
	fakeBackend
	started  chan struct{}
	finished bool
}

func (s *slowBackend) Run(ctx context.Context, _ engine.Op, _ *amber.Plugin, _ engine.Emit) (engine.Result, error) {
	close(s.started)
	<-ctx.Done()
	time.Sleep(50 * time.Millisecond)
	s.finished = true
	return engine.Result{}, ctx.Err()
}

func TestStopWaitsForRunningJobs(t *testing.T) {
	b := &slowBackend{started: make(chan struct{})}
	m := newModel(Options{})
	m.session = &Session{Info: &amber.Info{}, Backend: b}
	p := &amber.Plugin{Name: "a/b"}
	go m.runJob(job{op: OpUpdate, name: p.Name}, p)()
	<-b.started
	m.stop()
	if !b.finished {
		t.Fatal("stop returned before the running job cleaned up")
	}
	if msg := m.runJob(job{op: OpUpdate, name: p.Name}, p)().(jobDoneMsg); msg.err == nil {
		t.Fatal("a job started after stop ran")
	}
}

// outdatedBackend reports a pending update for every check.
type outdatedBackend struct{ fakeBackend }

func (o *outdatedBackend) Check(context.Context, *amber.Plugin, engine.Emit) (engine.Check, error) {
	return engine.Check{
		Current:   strings.Repeat("a", 40),
		Target:    strings.Repeat("c", 40),
		TargetRef: "v2.0.0",
		Outdated:  true,
	}, nil
}

// focus puts the cursor on the named plugin wherever the sections placed it.
func focus(t *testing.T, m *model, name string) {
	t.Helper()
	for i, r := range m.order() {
		if r.p.Name == name {
			m.cursor = i
			return
		}
	}
	t.Fatalf("%s is not in the list", name)
}

// driveCollect is drive, but returns the raw terminal strings written while
// the model settles.
func driveCollect(m *model, msg tea.Msg) []string {
	var raw []string
	queue := []tea.Msg{msg}
	for steps := 0; len(queue) > 0 && steps < 500; steps++ {
		next := queue[0]
		queue = queue[1:]
		_, cmd := m.Update(next)
		for _, out := range runCmd(m, cmd) {
			if r, ok := out.(tea.RawMsg); ok {
				if s, ok := r.Msg.(string); ok {
					raw = append(raw, s)
				}
				continue
			}
			queue = append(queue, out)
		}
	}
	return raw
}

func TestAutoUpdateChecksOnOpenAndNotifies(t *testing.T) {
	b := &outdatedBackend{}
	m := newModel(Options{Connect: func(context.Context) (*Session, error) { return nil, nil }, Op: OpNone, Version: "v0.2.0"})
	m.width, m.height = 110, 40
	s := testSession(&b.fakeBackend)
	s.Backend = b
	s.Info.AutoUpdate = true
	s.Info.NativeNotifications = true
	s.CheckRelease = func(context.Context) (Release, error) {
		return Release{Tag: "v0.3.0", Command: "amber self-update"}, nil
	}
	raw := driveCollect(m, connectedMsg{s: s})
	for len(m.events) > 0 {
		raw = append(raw, driveCollect(m, <-m.events)...)
	}
	if m.busy() {
		t.Fatal("the automatic check did not finish")
	}
	checked := 0
	for _, r := range m.rows {
		if r.check != nil {
			checked++
		}
	}
	if checked != 2 { // rawnly/bracco and rawnly/sex; pooh is not installed
		t.Fatalf("checked %d plugins, want 2", checked)
	}
	out := ansi.Strip(m.render())
	for _, want := range []string{"Updates available (2)", "Amber v0.3.0 available", "amber self-update"} {
		if !strings.Contains(out, want) {
			t.Errorf("render is missing %q:\n%s", want, out)
		}
	}
	joined := strings.Join(raw, "")
	if !strings.Contains(joined, "\x1b]9;Amber: 2 plugin updates available and Amber v0.3.0 is available\a") {
		t.Errorf("no OSC 9 notification sent; raw output: %q", joined)
	}
}

func TestAutoUpdateDisabledSkipsChecks(t *testing.T) {
	b := &outdatedBackend{}
	m := newModel(Options{Connect: func(context.Context) (*Session, error) { return nil, nil }, Op: OpNone, Version: "v0.2.0"})
	m.width, m.height = 110, 40
	s := testSession(&b.fakeBackend)
	s.Backend = b
	s.Info.AutoUpdate = false
	s.Info.NativeNotifications = true
	releaseCalled := false
	s.CheckRelease = func(context.Context) (Release, error) {
		releaseCalled = true
		return Release{Tag: "v0.3.0", Command: "amber self-update"}, nil
	}
	raw := driveCollect(m, connectedMsg{s: s})
	if releaseCalled {
		t.Fatal("release check ran with auto_update disabled")
	}
	for _, r := range m.rows {
		if r.check != nil {
			t.Fatalf("%s was checked with auto_update disabled", r.p.Name)
		}
	}
	if strings.Contains(strings.Join(raw, ""), "\x1b]9;") {
		t.Fatal("notification sent with auto_update disabled")
	}
}

func TestAutoUpdateWithoutNativeNotifications(t *testing.T) {
	b := &outdatedBackend{}
	m := newModel(Options{Connect: func(context.Context) (*Session, error) { return nil, nil }, Op: OpNone, Version: "v0.2.0"})
	m.width, m.height = 110, 40
	s := testSession(&b.fakeBackend)
	s.Backend = b
	s.Info.AutoUpdate = true
	s.CheckRelease = func(context.Context) (Release, error) {
		return Release{Tag: "v0.3.0", Command: "amber self-update"}, nil
	}
	raw := driveCollect(m, connectedMsg{s: s})
	for len(m.events) > 0 {
		raw = append(raw, driveCollect(m, <-m.events)...)
	}
	if strings.Contains(strings.Join(raw, ""), "\x1b]9;") {
		t.Fatal("OSC 9 notification sent with native_notifications disabled")
	}
	if !strings.Contains(ansi.Strip(m.render()), "Amber v0.3.0 available") {
		t.Fatal("the in-window Amber update banner is missing")
	}
}

func TestCheckResultReplacesAnEarlierUpdate(t *testing.T) {
	b := &fakeBackend{}
	m := newTestModel(b, OpNone)
	s := testSession(b)
	s.Backend = &outdatedBackend{}
	drive(t, m, connectedMsg{s: s})

	focus(t, m, "rawnly/sex")
	drive(t, m, tea.KeyPressMsg{Code: 'u', Text: "u"})
	for len(m.events) > 0 {
		drive(t, m, <-m.events)
	}
	if r := m.byName["rawnly/sex"]; r.result == nil {
		t.Fatal("no update result recorded")
	}

	focus(t, m, "rawnly/sex")
	drive(t, m, tea.KeyPressMsg{Code: 'c', Text: "c"})
	for len(m.events) > 0 {
		drive(t, m, <-m.events)
	}
	r := m.byName["rawnly/sex"]
	if r.check == nil || !r.check.Outdated {
		t.Fatalf("check result not recorded: %+v", r.check)
	}
	out := ansi.Strip(m.render())
	if !strings.Contains(out, "Updates available (1)") {
		t.Errorf("the check result is hidden; no Updates available section:\n%s", out)
	}
	if strings.Contains(out, "updated aaaaaaa") {
		t.Errorf("the row still shows the earlier update:\n%s", out)
	}
}

func TestRenderFitsWidthWithCounters(t *testing.T) {
	b := &fakeBackend{}
	m := newTestModel(b, OpNone)
	m.width, m.height = 60, 40
	drive(t, m, connectedMsg{s: testSession(b)})
	m.byName["rawnly/sex"].err, m.byName["rawnly/sex"].errOp = errors.New("not possible to fast-forward, aborting"), OpUpdate
	for i, line := range strings.Split(m.render(), "\n") {
		if w := lipgloss.Width(line); w > 60 {
			t.Errorf("line %d is %d cells wide: %q", i, w, ansi.Strip(line))
		}
	}
}

func TestRenderFitsWidthWithAnUnbreakablePath(t *testing.T) {
	m := newModel(Options{})
	m.width, m.height = 80, 24
	m.connErr = errors.New("dial unix " + strings.Repeat("/very-long-path-segment", 8) + "/control.sock: connect: no such file or directory")
	for i, line := range strings.Split(m.render(), "\n") {
		if w := lipgloss.Width(line); w > 80 {
			t.Errorf("line %d is %d cells wide: %q", i, w, ansi.Strip(line))
		}
	}
}

// A plugin that is missing its module carries the module tree path in
// LoadError; the details view wraps it at w-20 and cannot break the path.
func TestRenderFitsWidthWithAMissingPluginsPath(t *testing.T) {
	b := &fakeBackend{}
	m := newTestModel(b, OpNone)
	m.width, m.height = 80, 40
	s := testSession(b)
	s.Info.Root = "/Users/federicovitale/.local/share/rex/plugins"
	s.Info.Plugins[1].Dir = s.Info.Root + "/rawnly/smart-splits-backend-rex"
	s.Info.Plugins[1].LoadStatus = "missing"
	s.Info.Plugins[1].LoadError = "module smart_splits not found in " + s.Info.Plugins[1].Dir + "/rex/lua"
	drive(t, m, connectedMsg{s: s})
	m.byName["rawnly/sex"].expanded = true
	for i, line := range strings.Split(m.render(), "\n") {
		if w := lipgloss.Width(line); w > 80 {
			t.Errorf("line %d is %d cells wide: %q", i, w, ansi.Strip(line))
		}
	}
}

func TestCursorStaysVisibleInAOneLineBody(t *testing.T) {
	b := &fakeBackend{}
	m := newTestModel(b, OpNone)
	m.width, m.height = 80, 7
	drive(t, m, connectedMsg{s: testSession(b)})
	m.render()
	if m.bodyHeight != 1 {
		t.Fatalf("bodyHeight = %d, want 1", m.bodyHeight)
	}
	cur := m.order()[1]
	m.cursor = 1
	out := ansi.Strip(m.render())
	seen := false
	for _, line := range strings.Split(out, "\n") {
		if strings.Contains(line, "›") {
			seen = true
			if !strings.Contains(line, cur.p.Name) {
				t.Fatalf("the cursor is not on %s:\n%s", cur.p.Name, out)
			}
		}
	}
	if !seen {
		t.Fatalf("no cursor row on screen:\n%s", out)
	}
}

// reports drives msg like drive, and returns the program status sequences
// the window sent to the terminal, decoded to "state msg".
func reports(t *testing.T, m *model, msg tea.Msg) []string {
	t.Helper()
	var out []string
	queue := []tea.Msg{msg}
	for steps := 0; len(queue) > 0; steps++ {
		if steps > 500 {
			t.Fatal("model did not settle")
		}
		next := queue[0]
		queue = queue[1:]
		if raw, ok := next.(tea.RawMsg); ok {
			out = append(out, decodeReport(t, fmt.Sprint(raw.Msg)))
			continue
		}
		_, cmd := m.Update(next)
		queue = append(queue, runCmd(m, cmd)...)
	}
	return out
}

func decodeReport(t *testing.T, seq string) string {
	t.Helper()
	body, ok := strings.CutPrefix(seq, "\x1b]7501;")
	if !ok {
		t.Fatalf("not a program status report: %q", seq)
	}
	state, msg := "", ""
	for _, pair := range strings.Split(strings.TrimSuffix(body, "\x1b\\"), ":") {
		k, v, _ := strings.Cut(pair, "=")
		switch k {
		case "state":
			state = v
		case "msg":
			b, err := base64.StdEncoding.DecodeString(v)
			if err != nil {
				t.Fatal(err)
			}
			msg = string(b)
		}
	}
	return strings.TrimSpace(state + " " + msg)
}

func TestProgramStatusFollowsABatch(t *testing.T) {
	b := &fakeBackend{fail: map[string]bool{"rawnly/sex": true}}
	m := newTestModel(b, OpUpdate)
	got := reports(t, m, connectedMsg{s: testSession(b)})
	for len(m.events) > 0 {
		got = append(got, reports(t, m, <-m.events)...)
	}
	if len(got) == 0 || got[0] != "working Updating plugins (0/2)" {
		t.Fatalf("first report = %q", got)
	}
	if last := got[len(got)-1]; last != "error Done: 1 failed, 1 updated · reloaded Rex config" {
		t.Fatalf("last report = %q (all: %q)", last, got)
	}
	if !slices.Contains(got, "working Reloading Rex config") {
		t.Errorf("no reload report in %q", got)
	}
}

func TestProgramStatusAsksBeforeCleaning(t *testing.T) {
	m := newTestModel(&fakeBackend{}, OpNone)
	if got := reports(t, m, connectedMsg{s: testSession(&fakeBackend{})}); len(got) != 0 {
		t.Fatalf("an idle window reported %q", got)
	}
	m.view, m.cleanItems = viewClean, []engine.CleanItem{{Kind: engine.CleanOrphan, Path: "/plugins/x"}}
	if got := reports(t, m, tea.KeyPressMsg{Code: 'j'}); !slices.Equal(got, []string{"blocked Remove 1 item(s)?"}) {
		t.Fatalf("reports = %q", got)
	}
	if got := reports(t, m, tea.KeyPressMsg{Code: tea.KeyEscape}); !slices.Equal(got, []string{"idle"}) {
		t.Fatalf("leaving the confirmation reported %q", got)
	}
}
