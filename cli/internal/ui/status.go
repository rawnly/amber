package ui

import (
	"fmt"

	"github.com/rawnly/amber/cli/internal/status"
)

var opVerb = map[Op]string{
	OpInstall: "Installing",
	OpUpdate:  "Updating",
	OpRestore: "Restoring",
	OpBuild:   "Building",
	OpCheck:   "Checking",
}

// programStatus is what the window tells the terminal it is doing, so Rex can
// show it on the tab and in the session picker while the user is elsewhere.
func (m *model) programStatus() status.Report {
	switch {
	case m.connErr != nil:
		return status.Report{State: status.Error, Msg: "Cannot connect to Rex: " + m.connErr.Error()}
	case m.busy():
		total := m.batchDone + m.running + len(m.queue)
		return status.Report{
			State:    status.Working,
			Progress: m.batchDone * 100 / total,
			Msg:      fmt.Sprintf("%s plugins (%d/%d)", opVerb[m.batchOp], m.batchDone, total),
		}
	case m.reloading:
		return status.Report{State: status.Working, Progress: -1, Msg: "Reloading Rex config"}
	case m.cleaning:
		return status.Report{State: status.Working, Progress: -1, Msg: fmt.Sprintf("Removing %d item(s)", len(m.cleanItems))}
	case m.view == viewClean && !m.cleanLoading && len(m.cleanItems) > 0:
		return status.Report{
			State:    status.Blocked,
			Kind:     status.KindPermission,
			Progress: -1,
			Msg:      fmt.Sprintf("Remove %d item(s)?", len(m.cleanItems)),
		}
	case m.outcome != nil:
		return *m.outcome
	}
	return status.Report{State: status.Idle}
}

// setOutcome records how the last piece of work ended; the terminal keeps it
// until the user starts something else.
func (m *model) setOutcome(ok bool, msg string) {
	state := status.Done
	if !ok {
		state = status.Error
	}
	m.outcome = &status.Report{State: state, Msg: msg}
}

// interrupted reports whether the window was quit with work still running or
// waiting on the user.
func (m *model) interrupted() bool {
	st := m.programStatus().State
	return st == status.Working || st == status.Blocked
}
