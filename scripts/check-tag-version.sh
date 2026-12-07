#!/bin/sh
# Pre-push guard: refuse to push a vX.Y.Z tag whose commit has a different
# version in amber.lua. Reads git's pre-push lines from stdin.
set -eu

status=0
while read -r _ local_sha remote_ref _; do
  case "$remote_ref" in
  refs/tags/v*) ;;
  *) continue ;;
  esac
  tag=${remote_ref#refs/tags/}
  version=$(git show "$local_sha^{commit}:amber.lua" | sed -n 's/^local M = { version = "\(.*\)" }$/\1/p')
  if [ "v$version" != "$tag" ]; then
    echo "amber.lua says $version at $tag; refusing to push the tag" >&2
    status=1
  fi
done
exit "$status"
