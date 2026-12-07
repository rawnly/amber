package engine

import (
	"context"
	"fmt"
	"regexp"
	"strconv"
	"strings"
)

var (
	rangePattern = regexp.MustCompile(`^([\^~])(\d+)\.(\d+)\.(\d+)$`)
	tagPattern   = regexp.MustCompile(`^v?(\d+)\.(\d+)\.(\d+)$`)
)

type semver [3]int

func (a semver) less(b semver) bool {
	for i := range a {
		if a[i] != b[i] {
			return a[i] < b[i]
		}
	}
	return false
}

func parseInts(m []string) semver {
	var v semver
	for i := range v {
		v[i], _ = strconv.Atoi(m[i])
	}
	return v
}

// bestTag picks the highest stable tag that satisfies a ^x.y.z or ~x.y.z
// range, with npm's caret rules for major version zero. ok is false when the
// version is not a range.
func bestTag(version string, tags []string) (tag string, ok bool, err error) {
	m := rangePattern.FindStringSubmatch(version)
	if m == nil {
		return "", false, nil
	}
	op, base := m[1], parseInts(m[2:])
	var best semver
	for _, t := range tags {
		tm := tagPattern.FindStringSubmatch(strings.TrimSpace(t))
		if tm == nil {
			continue
		}
		v := parseInts(tm[1:])
		if v.less(base) {
			continue
		}
		var within bool
		if op == "~" {
			within = v[0] == base[0] && v[1] == base[1]
		} else {
			within = v[0] == base[0] && (base[0] > 0 || (v[1] == base[1] && (base[1] > 0 || v[2] == base[2])))
		}
		if within && (tag == "" || best.less(v)) {
			tag, best = strings.TrimSpace(t), v
		}
	}
	if tag == "" {
		return "", true, fmt.Errorf("no stable tag matches %s", version)
	}
	return tag, true, nil
}

// refIndex is one listing of the refs version resolution looks at: tags and
// remote branches, with the commit each one points at. Reading it once turns
// several Git calls per plugin into one.
type refIndex struct {
	tags     map[string]string // tag name -> commit
	branches map[string]string // origin branch name -> commit
}

// readRefs lists refs/tags and refs/remotes/origin in one Git call. Annotated
// tags report the commit they point at, not the tag object.
func readRefs(ctx context.Context, dir string) (*refIndex, error) {
	out, err := git(ctx, gitCall{dir: dir}, "for-each-ref",
		"--format=%(refname)%09%(objectname)%09%(*objectname)", "refs/tags", "refs/remotes/origin")
	if err != nil {
		return nil, err
	}
	refs := &refIndex{tags: map[string]string{}, branches: map[string]string{}}
	for _, line := range strings.Split(out, "\n") {
		fields := strings.Split(line, "\t")
		if len(fields) < 2 {
			continue
		}
		ref, oid := fields[0], fields[1]
		// The trailing separator is trimmed from the last line, so the
		// peeled commit is only there when the tag is annotated.
		if len(fields) > 2 && fields[2] != "" {
			oid = fields[2]
		}
		switch {
		case strings.HasPrefix(ref, "refs/tags/"):
			refs.tags[strings.TrimPrefix(ref, "refs/tags/")] = oid
		case strings.HasPrefix(ref, "refs/remotes/origin/"):
			name := strings.TrimPrefix(ref, "refs/remotes/origin/")
			if name != "HEAD" {
				refs.branches[name] = oid
			}
		}
	}
	return refs, nil
}

// tagNames is every tag, for range matching.
func (r *refIndex) tagNames() []string {
	names := make([]string, 0, len(r.tags))
	for name := range r.tags {
		names = append(names, name)
	}
	return names
}

// resolve turns a version into the ref Git would check out: an exact tag wins
// over a remote branch of the same name, and anything else (a commit) is used
// as is. The commit is empty when the ref is not one of the listed ones.
func (r *refIndex) resolve(version string) (ref, commit string) {
	if commit, ok := r.tags[version]; ok {
		return version, commit
	}
	if commit, ok := r.branches[version]; ok {
		return "origin/" + version, commit
	}
	return version, ""
}

// resolveVersion picks the ref for a version: a range matches the highest
// stable local tag, and anything else resolves like resolve.
func (r *refIndex) resolveVersion(version string) (string, error) {
	if rangePattern.MatchString(version) {
		tag, _, err := bestTag(version, r.tagNames())
		return tag, err
	}
	ref, _ := r.resolve(version)
	return ref, nil
}

// versionCommit resolves a version to its ref and commit, when the commit is
// known from the listing.
func (r *refIndex) versionCommit(version string) (ref, commit string, err error) {
	ref, err = r.resolveVersion(version)
	if err != nil {
		return "", "", err
	}
	if c, ok := r.tags[ref]; ok {
		return ref, c, nil
	}
	if strings.HasPrefix(ref, "origin/") {
		return ref, r.branches[strings.TrimPrefix(ref, "origin/")], nil
	}
	return ref, "", nil
}

// resolveVersion turns a plugin's version into a ref Git can check out,
// using only what the checkout already has: ranges pick a local tag, a tag
// wins over a remote branch of the same name, and anything else (a commit)
// is used as is.
func resolveVersion(ctx context.Context, dir, version string) (string, error) {
	refs, err := readRefs(ctx, dir)
	if err != nil {
		return "", err
	}
	return refs.resolveVersion(version)
}
