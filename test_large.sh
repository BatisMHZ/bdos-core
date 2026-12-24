#!/bin/bash
#
# test_large.sh - import a realistic amount of data in a throwaway folder
#
#   ./test_large.sh          10,000 files in 500 folders, 100 clashes, one 5 GB file
#   ./test_large.sh 200      the same with a 200 MB file (used on GitHub)
#
# Needs about three times the size of the large file as free space.
#
set -u
LC_ALL=C
export LC_ALL
MB="${1:-5120}"
HERE="$(cd "$(dirname "$0")" && pwd)"
BOX="$(mktemp -d "${TMPDIR:-/tmp}/bdos_large.XXXXXX")"
case "$BOX" in */bdos_large.*) ;; *) exit 1 ;; esac
trap 'rm -rf "$BOX"' EXIT
export HOME="$BOX"
S="$BOX/drive"; T="$BOX/mac"; FAIL=0
check() { local d="$1"; shift; if "$@" > /dev/null 2>&1; then echo "  ok    $d"; else echo "  FAIL  $d"; FAIL=1; fi; }
run() { # run <expected exit> <name>
  local start=$SECONDS got
  "$HERE/bdos.sh" import "$S" --target "$T" --apply > "$BOX/out" 2>&1; got=$?
  echo "$2: $((SECONDS - start)) seconds"
  grep -E '^  \.\.\.' "$BOX/out" | head -n 3
  check "exit code $1" test "$got" -eq "$1"
}

echo "Preparing 10,000 files, 100 clashes and a $MB MB file"
for d in $(seq 1 500); do
  p="$S/200_PROJECTS/210_BIG/$((d % 10))/$((d % 50))/$d"; mkdir -p "$p"
  for f in $(seq 1 20); do echo "file $d $f" > "$p/$f.txt"; done
done
mkdir -p "$S/750_VAULT/05_PLAYBOOKS" "$S/000_SYSTEM/04_SOPS" "$S/800_INBOX"
for f in $(seq 1 100); do echo "a $f" > "$S/000_SYSTEM/04_SOPS/$f.md"; echo "b $f" > "$S/750_VAULT/05_PLAYBOOKS/$f.md"; done
dd if=/dev/urandom of="$S/800_INBOX/film.mov" bs=1048576 count="$MB" 2>/dev/null
"$HERE/bdos.sh" --target "$T" --no-projects > /dev/null

"$HERE/bdos.sh" import "$S" --target "$T" --apply > /dev/null 2>&1 &
PID=$!
i=0
while [ "$(find "$T/200_PROJECTS" -type f | wc -l)" -lt 1000 ] && [ "$i" -lt 600 ]; do sleep 0.1; i=$((i + 1)); done
kill -9 "$PID"; wait "$PID" 2>/dev/null
echo "Stopped by force after $(find "$T/200_PROJECTS" -type f | wc -l | tr -d ' ') files"

run 5 "Import, continued"
check "nothing failed" grep -q "100 to review, 0 failed, 0 checksum" "$BOX/out"
check "all 10,000 files" test "$(find "$T/200_PROJECTS/210_BIG" -type f | wc -l)" -eq 10000
check "both sides of 100 clashes" test "$(cat "$T"/700_KNOWLEDGE/730_PLAYBOOKS/*.md "$T"/800_INBOX/IMPORT_REVIEW/750_VAULT/05_PLAYBOOKS/*.md | sort -u | wc -l)" -eq 200
check "the large file is identical" cmp "$S/800_INBOX/film.mov" "$T/800_INBOX/film.mov"
check "no staging folder left" test -z "$(find "$T" -maxdepth 1 -name '.bdos-staging*')"
find "$T" -type f ! -path '*/030_CHANGELOG/*' | sort > "$BOX/l1"
run 5 "Import, repeated"
check "copied nothing" grep -q "^0 copied" "$BOX/out"
find "$T" -type f ! -path '*/030_CHANGELOG/*' | sort > "$BOX/l2"
check "no extra files" cmp "$BOX/l1" "$BOX/l2"
if [ "$FAIL" -eq 0 ]; then echo "Large import: passed"; else tail -n 20 "$BOX/out"; fi
exit "$FAIL"
