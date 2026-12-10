#!/usr/bin/env bash
# Checks that a pull request title is a conventional commit header.
# PRs are squash merged, so the title becomes the commit on main.
# Types and scopes come from docs/releasing.md.
#
# Usage: scripts/check-pr-title.sh "feat(scan): add the scanner"
#        PR_TITLE="..." scripts/check-pr-title.sh

set -euo pipefail

title="${1-${PR_TITLE-}}"

types="feat|fix|perf|docs|test|ci|chore|refactor|build"
scopes="scan|rules|clean|health|app|cli|release"

# type, optional (scope), optional !, colon, space, non-empty description.
pattern="^(${types})(\((${scopes})\))?!?: [^[:space:]].*$"

# The release PR opened by release-please: chore(main): release X.Y.Z
release_pattern='^chore\(main\): release [0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$'

fail() {
    echo "PR title check failed: $1" >&2
    echo "  title: ${title}" >&2
    echo "  expected: <type>[(<scope>)][!]: <description>" >&2
    echo "  types:  ${types//|/, }" >&2
    echo "  scopes: ${scopes//|/, }" >&2
    exit 1
}

[[ -n "${title}" ]] || fail "title is empty"
[[ "${title}" != *$'\n'* ]] || fail "title spans more than one line"
[[ "${title}" != *$'\xe2\x80\x94'* ]] || fail "title contains an em dash"

if [[ "${title}" =~ ${release_pattern} ]]; then
    echo "PR title ok (release PR): ${title}"
    exit 0
fi

[[ "${title}" =~ ${pattern} ]] || fail "not a conventional commit header with a known type and scope"

echo "PR title ok: ${title}"
