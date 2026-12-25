#!/bin/bash
#
# test_apfs.sh - collect from one APFS disk to another (macOS only)
#
#   ./test_apfs.sh          disk images, both normal and case-sensitive
#   ./test_apfs.sh 100000   and then the speed with that many files
#
# Uses disk images in a throwaway folder. Never touches a real disk.
#
set -u
LC_ALL=C
export LC_ALL
if [ "$(uname)" != "Darwin" ]; then echo "macOS only"; exit 0; fi
HERE="$(cd "$(dirname "$0")" && pwd)"
BOX="$(mktemp -d "${TMPDIR:-/tmp}/bdos_apfs.XXXXXX")"
case "$BOX" in */bdos_apfs.*) ;; *) exit 1 ;; esac
export HOME="$BOX"
S="$BOX/old disk"; T="$BOX/new disk"; FAIL=0
# If a disk image cannot be ejected, nothing is deleted.
trap 'off "$S"; off "$T"; if ! mount | grep -qF "$BOX"; then rm -rf "$BOX"; fi' EXIT
check() { local d="$1"; shift; if "$@" > /dev/null 2>&1; then echo "  ok    $d"; else echo "  FAIL  $d"; FAIL=1; tail -n 6 "$BOX/out" 2>/dev/null; fi; }
on() { mkdir -p "$1"; hdiutil attach -quiet -nobrowse -owners on -mountpoint "$1" "$2"; }
off() { hdiutil detach -quiet -force "$1" > /dev/null 2>&1 || true; }
make_disk() { rm -f "$2"; hdiutil create -quiet -size "$3" -type SPARSE -fs "$1" -volname BDOSTEST "$2"; }
collect() { "$HERE/bdos.sh" collect "$S" --target "$T" --plain "$@" > "$BOX/out" 2>&1; }
sums() { (cd "$1" && find . -type f ! -path './000_SYSTEM/*' ! -path './.*' -exec shasum -a 256 {} +) | cut -d' ' -f1 | sort -u; }
listing() { find "$S" ! -path '*/.fseventsd*' ! -path '*/.Spotlight*' ! -path '*/.Trashes*' ! -path "$S" -exec stat -f '%z %m %c %N' {} + | sort; }
TAG=com.apple.metadata:_kMDItemUserTags

one_pair() { # one_pair <format of the old disk> <format of the new disk>
  local F pid i
  echo "From $1 to $2"
  make_disk "$1" "$BOX/s.sparseimage" 1g; make_disk "$2" "$BOX/t.sparseimage" 1g
  on "$S" "$BOX/s.sparseimage"; on "$T" "$BOX/t.sparseimage"
  diskutil info "$T" | grep -i 'personality'
  "$HERE/bdos.sh" --target "$T" --no-projects > "$BOX/out" 2>&1; check "install" test "$?" -eq 0
  sums "$T" > "$BOX/own"
  mkdir -p "$S/Papers" "$S/Backup" "$S/A" "$S/B" "$S/Many"
  echo inv > "$S/Papers/Rechnung Müller 01.03.2025.pdf"
  xattr -wx "$TAG" 62706C697374 "$S/Papers/Rechnung Müller 01.03.2025.pdf"
  xattr -w com.example.note hello "$S/Papers/Rechnung Müller 01.03.2025.pdf"
  xattr -wx com.apple.ResourceFork 00010203 "$S/Papers/Rechnung Müller 01.03.2025.pdf"
  chmod 640 "$S/Papers/Rechnung Müller 01.03.2025.pdf"; chmod +a "everyone deny delete" "$S/Papers/Rechnung Müller 01.03.2025.pdf"
  touch -t 201905060708.09 "$S/Papers/Rechnung Müller 01.03.2025.pdf"
  for i in 1 2 3; do cat "$S/Papers/Rechnung Müller 01.03.2025.pdf" > "$S/Backup/Rechnung Müller copy $i.pdf"; done
  echo upper > "$S/A/Notiz.pdf"; echo lower > "$S/B/notiz.pdf"
  echo c1 > "$S/A/Liste.pdf"; echo c2 > "$S/A/liste.pdf"   # one file where case does not count
  echo n1 > "$S/A/$(printf 'Gr\303\266\303\237e.pdf')"; echo n2 > "$S/B/$(printf 'Gro\314\210\303\237e.pdf')"
  perl -e 'for (1..4000) { open F, ">", "$ARGV[0]/f$_.txt"; print F "number $_\n" }' "$S/Many"
  echo locked > "$S/B/locked.pdf"; chmod +a "everyone deny delete" "$S/B/locked.pdf"; chflags uchg "$S/B/locked.pdf"
  listing > "$BOX/before"

  # The new disk is pulled out in the middle.
  collect --apply & pid=$!
  i=0; while [ "$(find "$T/800_INBOX/SORT" -type f 2>/dev/null | wc -l)" -lt 300 ] && [ "$i" -lt 600 ]; do sleep 0.1; i=$((i + 1)); done
  hdiutil detach -quiet -force "$T"; wait "$pid"; check "new disk pulled out: it stops with an error" test "$?" -ne 0
  on "$T" "$BOX/t.sparseimage"
  # Then the old disk.
  "$HERE/bdos.sh" collect "$S" --target "$T" --plain --apply > "$BOX/out" 2>&1 & pid=$!
  F="$(find "$T/800_INBOX/SORT" -type f | wc -l)"
  i=0; while [ "$(find "$T/800_INBOX/SORT" -type f | wc -l)" -lt $((F + 200)) ] && [ "$i" -lt 600 ]; do sleep 0.1; i=$((i + 1)); done
  hdiutil detach -quiet -force "$S"; wait "$pid"; check "old disk pulled out: it stops with an error" test "$?" -ne 0
  check "and does not call it complete" test -z "$(grep "Every copy matches" "$BOX/out")"
  on "$S" "$BOX/s.sparseimage"
  # The program is killed in the middle.
  F="$(find "$T/800_INBOX/SORT" -type f | wc -l)"; echo "  $((F)) files were there after reconnecting"
  sums "$T" > "$BOX/half"; sums "$S" > "$BOX/there"
  check "none of them damaged" test -z "$(comm -23 "$BOX/half" <(sort -u "$BOX/own" "$BOX/there"))"
  "$HERE/bdos.sh" collect "$S" --target "$T" --plain --apply > "$BOX/out" 2>&1 & pid=$!
  i=0; while [ "$(find "$T/800_INBOX/SORT" -type f | wc -l)" -lt $((F + 300)) ] && [ "$i" -lt 600 ]; do sleep 0.1; i=$((i + 1)); done
  kill -9 "$pid"; wait "$pid" 2>/dev/null
  collect --apply; check "again: finishes" test "$?" -eq 0
  check "no failures, no mismatches" grep -q " 0 failed, 0 checksum" "$BOX/out"
  sums "$T" > "$BOX/arrived"
  check "every different content arrived, and nothing else" cmp "$BOX/arrived" <(sort -u "$BOX/own" "$BOX/there")
  check "each only once" test "$(find "$T" -name '*M*ller*' -type f | wc -l)" -eq 1
  check "no staging folder left" test -z "$(find "$T" -maxdepth 1 -name '.bdos-staging*')"
  F="$T/600_FINANCE/620_INVOICES/2025/2025-03-01_Rechnung-Müller.pdf"
  check "sorted and renamed" test -f "$F"
  check "Finder tag" test "$(xattr -px "$TAG" "$F" | tr -d ' \n')" = 62706C697374
  check "extended attribute" test "$(xattr -p com.example.note "$F")" = hello
  check "resource fork" test "$(xattr -px com.apple.ResourceFork "$F" | tr -d ' \n')" = 00010203
  check "date, creation date and permissions" test "$(stat -f '%m %B %Lp' "$F")" = "$(stat -f '%m %B %Lp' "$S/Papers/Rechnung Müller 01.03.2025.pdf")"
  # shellcheck disable=SC2010
  check "no access list of the old Mac" test -z "$(ls -le "$F" | grep 'deny delete')"
  F="$T/800_INBOX/SORT/DOCUMENTS/locked.pdf"
  check "a locked file is still locked" test "$(stat -f %Sf "$F")" = uchg
  collect --apply; check "a third time: nothing to copy" grep -q " 0 to copy" "$BOX/out"
  listing > "$BOX/after"; check "the old disk is unchanged" cmp "$BOX/before" "$BOX/after"
  "$HERE/bdos.sh" verify --target "$T" > "$BOX/out" 2>&1; check "verify" test "$?" -eq 0
  off "$S"; off "$T"; rm -rf "$BOX/Library"
}

speed() { # speed <files> : a quarter of them different, four copies each
  local step start
  echo "Speed: $1 files, four copies of each"
  make_disk APFS "$BOX/s.sparseimage" 4g; make_disk APFS "$BOX/t.sparseimage" 4g
  on "$S" "$BOX/s.sparseimage"; on "$T" "$BOX/t.sparseimage"
  "$HERE/bdos.sh" --target "$T" --no-projects > /dev/null 2>&1
  perl -e 'my ($r, $n) = @ARGV; for my $c (0..3) { for my $i (0..$n/4-1) { my $d = "$r/copy$c/" . int($i / 100);
    if ($i % 100 == 0) { mkdir "$r/copy$c"; mkdir $d } open F, ">", "$d/Rechnung $i.pdf"; print F "text $i\n"; close F } }' "$S" "$1"
  for step in "plan" "plan, again" "copy --apply" "copy, again --apply"; do
    start=$SECONDS
    (set -m; case "$step" in *--apply) collect --apply ;; *) collect ;; esac; echo $? > "$BOX/code") &
    PEAK=0
    while kill -0 $! 2>/dev/null; do
      # shellcheck disable=SC2009
      i="$(ps -axo rss=,command= | grep -F -e bdos.sh -e awk -e "sort" -e shasum | awk '{ s += $1 } END { print int(s / 1024) }')"
      if [ "$i" -gt "$PEAK" ]; then PEAK="$i"; fi; sleep 1
    done
    echo "  $step: $((SECONDS - start)) seconds, at most about $PEAK MB of memory, exit $(cat "$BOX/code")"
    check "exit code 0" test "$(cat "$BOX/code")" -eq 0
  done
  check "a quarter of them copied" test "$(find "$T/600_FINANCE" -type f -name 'Rechnung*' | wc -l)" -eq $(($1 / 4))
  echo "  checksum memory: $(du -h "$BOX/Library/Caches/BDOS/checksums.tsv" | cut -f1)"
}

one_pair "APFS" "APFS"
one_pair "Case-sensitive APFS" "APFS"
one_pair "APFS" "Case-sensitive APFS"
if [ -n "${1:-}" ]; then speed "$1"; fi
if [ "$FAIL" -eq 0 ]; then echo "APFS disks: passed"; fi
exit "$FAIL"
