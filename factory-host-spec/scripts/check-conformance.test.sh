#!/bin/sh
# Self-test for check-conformance.sh. Usage: check-conformance.test.sh
set -u
here=$(cd "$(dirname "$0")" && pwd)
check="$here/check-conformance.sh"
tmp=$(mktemp -d) || exit 2
trap 'rm -rf "$tmp"' EXIT
failures=0

fail() { echo "FAIL: $1"; failures=$((failures + 1)); }

# expect <name> <exit code> <spec> <conformance> [<line the output must contain>...]
expect() {
  name=$1 code=$2 spec=$3 conf=$4; shift 4
  out=$(${SH:-sh} "$check" "$spec" "$conf" 2>&1); got=$?
  [ "$got" -eq "$code" ] || fail "$name: exit $got, want $code; output: $out"
  for line in "$@"; do
    printf '%s\n' "$out" | grep -qxF "$line" || fail "$name: no line '$line'; output: $out"
  done
}

cat > "$tmp/spec.md" <<'S'
# Spec
## Group
### H1. One
- a
### H2. Two
Status: planned
### H3. Three
Status: retired
## Other
### H10. Ten
S

row() { printf '| %s | %s | how | values |\n' "$1" "$2"; }
header='| ID | Status | How | Values |
|---|---|---|---|'

{ echo "$header"; row H1 met; row H2 pending; row H10 'not applicable'; } > "$tmp/ok.md"
expect "complete" 0 "$tmp/spec.md" "$tmp/ok.md" "conformance OK: 3 requirements"

{ echo "$header"; row H1 met; row H2 pending; row H3 met; row H10 met; } > "$tmp/retired-listed.md"
expect "retired row allowed" 0 "$tmp/spec.md" "$tmp/retired-listed.md"

{ echo "$header"; row H1 met; } > "$tmp/missing.md"
expect "missing" 1 "$tmp/spec.md" "$tmp/missing.md" \
  "missing from conformance: H10" "missing from conformance: H2"

{ echo "$header"; row H1 met; row H2 met; row H10 met; row H99 met; } > "$tmp/unknown.md"
expect "unknown" 1 "$tmp/spec.md" "$tmp/unknown.md" "not defined in spec: H99"

{ echo "$header"; row H1 ''; row H2 met; row H10 '  '; } > "$tmp/empty.md"
expect "empty status" 1 "$tmp/spec.md" "$tmp/empty.md" "empty status: H1" "empty status: H10"

out=$(${SH:-sh} "$check" "$tmp/spec.md" "$tmp/missing.md" 2>&1)
printf '%s\n' "$out" | grep -q 'H3' && fail "retired H3 reported as missing: $out"

expect "usage" 2 "$tmp/spec.md" "$tmp/nope.md" "usage: check-conformance.sh <spec.md> <conformance.md>"

# The shipped template must list exactly the spec's IDs; only its empty statuses fail.
out=$(${SH:-sh} "$check" "$here/../spec.md" "$here/../conformance.template.md" 2>&1); got=$?
[ "$got" -eq 1 ] || fail "template: exit $got, want 1"
printf '%s\n' "$out" | grep -v '^empty status: ' | grep . && fail "template out of sync with spec"

if [ "$failures" -eq 0 ]; then echo "all tests passed"; else echo "$failures failed"; exit 1; fi
