package ui

import (
	"context"
	"errors"
	"fmt"
	"io"
	"os"
	"runtime"
	"sync"

	tea "charm.land/bubbletea/v2"
	"charm.land/lipgloss/v2"
	"github.com/charmbracelet/x/term"

	"github.com/rawnly/amber/cli/internal/amber"
	"github.com/rawnly/amber/cli/internal/engine"
	"github.com/rawnly/amber/cli/internal/status"
)

// ErrFailed reports that at least one plugin operation failed; details were
// already shown.
var ErrFailed = errors.New("some plugins failed")

// Run shows the full-screen interface until the user quits.
func Run(opts Options) error {
	m := newModel(opts)
	final, err := tea.NewProgram(m).Run()
	m.stop()
	if err != nil {
		return err
	}
	fm := final.(*model)
	if fm.interrupted() {
		// Cancelled by the user: the protocol asks for idle, not a stale "working".
		status.Write(os.Stdout, status.Report{State: status.Idle})
	}
	if fm.connErr != nil {
		return fm.connErr
	}
	if fm.failures() > 0 {
		return ErrFailed
	}
	return nil
}

// Parallel reads several plugins' local state at once. Git state reads are
// process-bound, so they leave the CPU mostly idle; the default is one worker
// per CPU.
func Parallel(parallel int) int {
	if parallel <= 0 {
		return runtime.NumCPU()
	}
	return parallel
}

// States reads local state for every plugin concurrently instead of one after
// another. Each read is independent and touches no shared files.
func States(ctx context.Context, s *Session, plugins []amber.Plugin, parallel int) map[string]engine.State {
	states := make(map[string]engine.State, len(plugins))
	var mu sync.Mutex
	var wg sync.WaitGroup
	sem := make(chan struct{}, Parallel(parallel))
	for i := range plugins {
		p := &plugins[i]
		wg.Add(1)
		go func(p *amber.Plugin) {
			defer wg.Done()
			sem <- struct{}{}
			defer func() { <-sem }()
			st := s.Backend.State(ctx, p)
			mu.Lock()
			states[p.Name] = st
			mu.Unlock()
		}(p)
	}
	wg.Wait()
	return states
}

// CheckOutcome is the result of checking one plugin for updates.
type CheckOutcome struct {
	Plugin *amber.Plugin
	Check  engine.Check
	Err    error
}

// RunChecks checks the selected plugins concurrently and returns one outcome
// per plugin in declaration order.
func RunChecks(ctx context.Context, s *Session, target string, parallel int) ([]CheckOutcome, error) {
	plugins, err := selectPlugins(ctx, s, OpCheck, target, parallel)
	if err != nil {
		return nil, err
	}
	out := make([]CheckOutcome, len(plugins))
	var wg sync.WaitGroup
	sem := make(chan struct{}, Parallel(parallel))
	for i, p := range plugins {
		wg.Add(1)
		go func(i int, p *amber.Plugin) {
			defer wg.Done()
			sem <- struct{}{}
			defer func() { <-sem }()
			c, err := s.Backend.Check(ctx, p, func(engine.Event) {})
			out[i] = CheckOutcome{Plugin: p, Check: c, Err: err}
		}(i, p)
	}
	wg.Wait()
	return out, nil
}

// RunPlain runs an operation without the full-screen interface, printing one
// line per plugin; for pipes, logs, and CI.
func RunPlain(ctx context.Context, w io.Writer, s *Session, op Op, target string, parallel int, reload bool) error {
	plugins, err := selectPlugins(ctx, s, op, target, parallel)
	if err != nil {
		return err
	}
	if len(plugins) == 0 {
		lipgloss.Fprintf(w, "%s nothing to %s\n", styleDim.Render("·"), op)
		return nil
	}
	parallel = Parallel(parallel)
	var (
		mu      sync.Mutex
		wg      sync.WaitGroup
		failed  int
		changed bool
		sem     = make(chan struct{}, parallel)
	)
	report := terminalReporter(w)
	finished := 0
	report(status.Report{State: status.Working, Progress: 0, Msg: fmt.Sprintf("%s plugins (0/%d)", opVerb[op], len(plugins))})
	nameWidth := 0
	for _, p := range plugins {
		nameWidth = max(nameWidth, len(p.Name))
	}
	for _, p := range plugins {
		wg.Add(1)
		go func(p *amber.Plugin) {
			defer wg.Done()
			sem <- struct{}{}
			defer func() { <-sem }()
			var line string
			if op == OpCheck {
				c, err := s.Backend.Check(ctx, p, func(engine.Event) {})
				line = plainCheck(c, err)
				if err != nil {
					mu.Lock()
					failed++
					mu.Unlock()
				}
			} else {
				res, err := s.Backend.Run(ctx, engine.Op(op), p, func(engine.Event) {})
				line = plainResult(op, res, err)
				mu.Lock()
				if err != nil {
					failed++
				} else if changedStatus(res.Status) {
					changed = true
				}
				mu.Unlock()
			}
			mu.Lock()
			lipgloss.Fprintf(w, "%s  %s\n", styleName.Render(fmt.Sprintf("%-*s", nameWidth, p.Name)), line)
			finished++
			report(status.Report{
				State:    status.Working,
				Progress: finished * 100 / len(plugins),
				Msg:      fmt.Sprintf("%s plugins (%d/%d)", opVerb[op], finished, len(plugins)),
			})
			mu.Unlock()
		}(p)
	}
	wg.Wait()

	if changed && reload && s.Reload != nil {
		diags, err := s.Reload(ctx)
		if err != nil {
			lipgloss.Fprintln(w, styleErr.Render(iconFailed+" Rex reload failed: "+err.Error()))
			failed++
		} else {
			lipgloss.Fprintln(w, styleOK.Render(iconUpdated+" Reloaded Rex config"))
			for _, d := range diags {
				lipgloss.Fprintf(w, "  %s %s %s\n", styleWarn.Render(d.Severity), styleDim.Render(d.Source), d.Message)
			}
		}
	}
	switch {
	case ctx.Err() != nil:
		report(status.Report{State: status.Idle})
	case failed > 0:
		report(status.Report{State: status.Error, Msg: fmt.Sprintf("amber %s: %d failed", op, failed)})
	default:
		report(status.Report{State: status.Done, Msg: fmt.Sprintf("amber %s: %d plugin(s) done", op, len(plugins))})
	}
	if failed > 0 {
		return ErrFailed
	}
	return nil
}

// terminalReporter sends program status reports to w when it is a terminal,
// and drops them when output goes to a pipe or a log.
func terminalReporter(w io.Writer) func(status.Report) {
	if f, ok := w.(*os.File); ok && term.IsTerminal(f.Fd()) {
		return func(r status.Report) { status.Write(w, r) }
	}
	return func(status.Report) {}
}

func selectPlugins(ctx context.Context, s *Session, op Op, target string, parallel int) ([]*amber.Plugin, error) {
	if target != "" {
		p, ok := s.Info.Find(target)
		if !ok {
			return nil, fmt.Errorf("unknown plugin: %s", target)
		}
		if !p.Managed() {
			return nil, fmt.Errorf("%s is %s; Amber does not manage it", target, unmanagedReason(p))
		}
		return []*amber.Plugin{p}, nil
	}
	states := States(ctx, s, s.Info.Plugins, parallel)
	var out []*amber.Plugin
	for i := range s.Info.Plugins {
		p := &s.Info.Plugins[i]
		if !p.Managed() {
			continue
		}
		r := &row{p: p, state: states[p.Name], hasState: true}
		if eligible(op, r) {
			out = append(out, p)
		}
	}
	return out, nil
}

func plainResult(op Op, res engine.Result, err error) string {
	if err != nil {
		return styleErr.Render(iconFailed + " " + string(op) + " failed: " + err.Error())
	}
	if !changedStatus(res.Status) {
		text := styleDim.Render("· " + string(res.Status))
		if res.Message != "" {
			text += styleDim.Render(" (" + res.Message + ")")
		}
		return text
	}
	return styleOK.Render(iconUpdated) + " " + resultDetail(&res)
}

func plainCheck(c engine.Check, err error) string {
	if err != nil {
		return styleErr.Render(iconFailed + " check failed: " + err.Error())
	}
	if !c.Outdated {
		return styleDim.Render("· up to date")
	}
	text := styleWarn.Render(iconOutdated) + " " + styleHash.Render(short(c.Current)) + styleDim.Render(" → ") + styleHash.Render(short(c.Target))
	if c.TargetRef != "" {
		text += " " + styleRef.Render(c.TargetRef)
	}
	if n := len(c.Commits); n > 0 {
		text += styleDim.Render(fmt.Sprintf("  %d new commit%s", n, plural(n)))
	}
	return text
}
