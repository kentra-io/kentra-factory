#!/bin/sh
# Usage: check-conformance.sh <spec.md> <conformance.md>
set -u

if [ $# -ne 2 ] || [ ! -r "$1" ] || [ ! -r "$2" ]; then
  echo "usage: check-conformance.sh <spec.md> <conformance.md>" >&2
  exit 2
fi

tmp=$(mktemp -d) || exit 2
trap 'rm -rf "$tmp"' EXIT

awk '
  function flush() { if (id != "") print id, state }
  /^### H[0-9]+\./ { flush(); id = $2; sub(/\.$/, "", id); state = "active"; next }
  /^#/ { flush(); id = ""; next }
  id != "" && /^Status: retired/ { state = "retired" }
  END { flush() }
' "$1" > "$tmp/spec"

awk -F'|' '
  /^\|[ \t]*H[0-9]+[ \t]*\|/ {
    id = $2; st = $3
    gsub(/^[ \t]+|[ \t]+$/, "", id); gsub(/^[ \t]+|[ \t]+$/, "", st)
    print id "|" st
  }
' "$2" > "$tmp/conf"

cut -d' ' -f1 "$tmp/spec" | LC_ALL=C sort -u > "$tmp/defined"
awk '$2 == "active" { print $1 }' "$tmp/spec" | LC_ALL=C sort -u > "$tmp/required"
cut -d'|' -f1 "$tmp/conf" | LC_ALL=C sort -u > "$tmp/listed"

LC_ALL=C comm -23 "$tmp/required" "$tmp/listed" | sed 's/^/missing from conformance: /' > "$tmp/errors"
LC_ALL=C comm -13 "$tmp/defined" "$tmp/listed" | sed 's/^/not defined in spec: /' >> "$tmp/errors"
awk -F'|' '$2 == "" { print "empty status: " $1 }' "$tmp/conf" >> "$tmp/errors"

if [ -s "$tmp/errors" ]; then
  cat "$tmp/errors"
  exit 1
fi
echo "conformance OK: $(wc -l < "$tmp/required" | tr -d ' ') requirements"
