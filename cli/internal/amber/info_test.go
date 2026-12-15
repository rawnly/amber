package amber

import (
	"encoding/json"
	"testing"
)

func TestDecodeInfo(t *testing.T) {
	data := `{
		"version": "0.1.0", "dir": "/a", "root": "/r", "lockfile": "/l.json", "state_root": "/s",
		"plugins": [
			{"name": "a/b", "slug": "a/b", "dir": "/r/a/b", "main": "b", "enabled": true, "local_path": false,
			 "build": [{"type": "shell", "command": "make"}, {"type": "lua"}], "load_status": "loaded"},
			{"name": "a/c", "dir": "/c", "main": "c", "enabled": false, "local_path": true, "build": {}}
		],
		"actions": [
			{"name": "amber", "title": "Amber: Open", "args": "op?, plugin?", "kind": "amber", "source": "amber"},
			{"name": "focus", "title": "Focus Pane", "description": "Focus a pane.", "category": "Splits",
			 "keywords": "pane", "args": "direction, key?", "kind": "plugin", "source": "a/b"},
			{"name": "pick", "kind": "file", "source": "/cfg/actions/pick.lua"}
		]
	}`
	var info Info
	if err := json.Unmarshal([]byte(data), &info); err != nil {
		t.Fatal(err)
	}
	if len(info.Plugins) != 2 || info.Root != "/r" {
		t.Fatalf("%+v", info)
	}
	b, _ := info.Find("a/b")
	if !b.Managed() || !b.HasLuaBuild() || b.Build[0].Command != "make" {
		t.Fatalf("%+v", b)
	}
	c, _ := info.Find("a/c")
	if c.Managed() || len(c.Build) != 0 {
		t.Fatalf("%+v", c)
	}

	if len(info.Actions) != 3 {
		t.Fatalf("actions = %+v", info.Actions)
	}
	if own := info.Actions[0]; own.Kind != ActionFromAmber || own.Source != "amber" || own.Args != "op?, plugin?" {
		t.Fatalf("amber action = %+v", own)
	}
	focus := info.Actions[1]
	if focus.Kind != ActionFromPlugin || focus.Source != "a/b" || focus.Args != "direction, key?" || focus.Description != "Focus a pane." {
		t.Fatalf("plugin action = %+v", focus)
	}
	if pick := info.Actions[2]; pick.Kind != ActionFromFile || pick.Title != "" || pick.Description != "" {
		t.Fatalf("file action = %+v", pick)
	}

	var empty Info
	if err := json.Unmarshal([]byte(`{"root": "/r", "plugins": {}, "actions": {}}`), &empty); err != nil || len(empty.Plugins) != 0 || len(empty.Actions) != 0 {
		t.Fatalf("empty tables: %+v %v", empty, err)
	}
}
