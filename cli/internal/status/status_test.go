package status

import (
	"encoding/base64"
	"strings"
	"testing"
)

func TestSequence(t *testing.T) {
	for _, tc := range []struct {
		r    Report
		want string
	}{
		{Report{State: Working, Progress: 40, Msg: "Updating"},
			"\x1b]7501;state=working:progress=40:app=amber:msg=VXBkYXRpbmc=\x1b\\"},
		{Report{State: Working, Progress: -1}, "\x1b]7501;state=working:app=amber\x1b\\"},
		{Report{State: Blocked, Kind: KindPermission, Progress: -1, Msg: "Remove 2 item(s)?"},
			"\x1b]7501;state=blocked:kind=permission:app=amber:msg=UmVtb3ZlIDIgaXRlbShzKT8=\x1b\\"},
		// progress and kind only belong to the states that carry them
		{Report{State: Done, Kind: KindPermission, Progress: 100}, "\x1b]7501;state=done:app=amber\x1b\\"},
		{Report{State: Working, Progress: 250}, "\x1b]7501;state=working:progress=100:app=amber\x1b\\"},
	} {
		if got := tc.r.Sequence(); got != tc.want {
			t.Errorf("%+v:\n got %q\nwant %q", tc.r, got, tc.want)
		}
	}
}

func decodedMsg(t *testing.T, seq string) string {
	t.Helper()
	_, enc, ok := strings.Cut(strings.TrimSuffix(seq, "\x1b\\"), ":msg=")
	if !ok {
		t.Fatalf("no msg in %q", seq)
	}
	b, err := base64.StdEncoding.DecodeString(enc)
	if err != nil {
		t.Fatal(err)
	}
	return string(b)
}

// A control character makes the terminal discard the whole report.
func TestMsgHasNoControlCharacters(t *testing.T) {
	got := decodedMsg(t, Report{State: Error, Msg: "fatal:\nnot a\tgit repo\x1b[31m\u0085"}.Sequence())
	if got != "fatal: not a git repo [31m" {
		t.Fatalf("msg = %q", got)
	}
}

func TestMsgFitsTheLimit(t *testing.T) {
	got := decodedMsg(t, Report{State: Error, Msg: strings.Repeat("é", 2000)}.Sequence())
	if len(got) > maxMsg || !strings.HasPrefix(got, "éé") || strings.ContainsRune(got, '\uFFFD') {
		t.Fatalf("len %d, valid prefix %v", len(got), strings.HasPrefix(got, "éé"))
	}
	if seq := (Report{State: Error, Msg: strings.Repeat("x", 5000)}).Sequence(); len(seq) > 4096 {
		t.Fatalf("sequence is %d bytes, over the 4096 limit", len(seq))
	}
}
