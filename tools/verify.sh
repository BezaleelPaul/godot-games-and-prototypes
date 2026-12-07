#!/usr/bin/env bash
# Canonical headless verification for the Godot projects in this repo.
#
#   ./tools/verify.sh                 import + GameTests + FlowTest + MapTests + SysTests
#   ./tools/verify.sh --json          machine-readable summary
#   ./tools/verify.sh --no-import     skip the asset import step
#   ./tools/verify.sh --suite FlowTest --suite GameTests
#   GODOT_BIN=/usr/local/bin/godot ./tools/verify.sh
#
# Exit codes: 0 pass, 1 a suite failed, 2 bad usage, 127 Godot missing.
# CI and both AI agents call this, so there is one definition of "verified".
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="${GODOT_PROJECT:-abyssal_frontier}"
TIMEOUT="${GODOT_TIMEOUT:-300}"
JSON=0
DO_IMPORT=1
SUITES=()

while [ $# -gt 0 ]; do
  case "$1" in
    --project|-p) [ $# -ge 2 ] || { echo "verify: $1 requires an argument" >&2; exit 2; }; PROJECT="$2"; shift 2 ;;
    --timeout) [ $# -ge 2 ] || { echo "verify: $1 requires an argument" >&2; exit 2; }; TIMEOUT="$2"; shift 2 ;;
    --json) JSON=1; shift ;;
    --no-import) DO_IMPORT=0; shift ;;
    --suite) [ $# -ge 2 ] || { echo "verify: $1 requires an argument" >&2; exit 2; }; SUITES+=("$2"); shift 2 ;;
    -h|--help) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "verify: unknown argument '$1'" >&2; exit 2 ;;
  esac
done

[ ${#SUITES[@]} -eq 0 ] && SUITES=(GameTests FlowTest MapTests SysTests)

GODOT="${GODOT_BIN:-}"
if [ -z "$GODOT" ]; then
  if command -v godot >/dev/null 2>&1; then
    GODOT="$(command -v godot)"
  elif [ -x "$HOME/.local/bin/godot" ]; then
    GODOT="$HOME/.local/bin/godot"
  else
    echo "verify: godot not found. Install 4.7.2 or set GODOT_BIN." >&2
    exit 127
  fi
fi

cd "$ROOT" || exit 1
[ -d "$PROJECT" ] || { echo "verify: no project directory '$PROJECT' in $ROOT" >&2; exit 2; }

LOG_DIR="${TMPDIR:-/tmp}/godot-verify"
mkdir -p "$LOG_DIR"
VERSION="$("$GODOT" --version 2>/dev/null | head -1)"
[ -n "$VERSION" ] || VERSION="unknown"

import_ok=1
if [ "$DO_IMPORT" = 1 ]; then
  timeout "$TIMEOUT" "$GODOT" --headless --path "$PROJECT" --import >"$LOG_DIR/import.log" 2>&1 || import_ok=0
fi

names=()
codes=()
passes=()
fails=()
overall=1
[ "$import_ok" = 1 ] || overall=0

for suite in "${SUITES[@]}"; do
  scene="res://tests/${suite}.tscn"
  log="$LOG_DIR/${suite}.log"

  if [ ! -f "$PROJECT/tests/${suite}.tscn" ]; then
    names+=("$suite"); codes+=("127"); passes+=("?"); fails+=("?")
    overall=0
    echo "verify: missing suite $PROJECT/tests/${suite}.tscn" >&2
    continue
  fi

  timeout "$TIMEOUT" "$GODOT" --headless --path "$PROJECT" "$scene" >"$log" 2>&1
  code=$?

  summary="$(sed -nE 's/.*RESULT: ([0-9]+) PASSED, ([0-9]+) FAILED.*/\1 \2/p' "$log" | tail -1)"
  if [ -n "$summary" ]; then
    p="${summary% *}"
    f="${summary#* }"
  else
    # Suites without a summary line (e.g. FlowTest) report PASS/FAIL per line.
    p=$(grep -c '^PASS' "$log" || true)
    f=$(grep -c '^FAIL' "$log" || true)
    # No summary and no assertions means the suite died before running anything.
    if [ "$p" -eq 0 ] && [ "$f" -eq 0 ]; then
      p="?"
      f="?"
      overall=0
    fi
  fi

  names+=("$suite")
  codes+=("$code")
  passes+=("$p")
  fails+=("$f")

  [ "$code" -eq 0 ] || overall=0
  [ "$f" = "0" ] || overall=0
done

if [ "$JSON" = 1 ]; then
  : >"$LOG_DIR/suites.tsv"
  for i in "${!names[@]}"; do
    printf '%s\t%s\t%s\t%s\n' "${names[$i]}" "${codes[$i]}" "${passes[$i]}" "${fails[$i]}" >>"$LOG_DIR/suites.tsv"
  done
  python3 - "$PROJECT" "$overall" "$import_ok" "$VERSION" "$LOG_DIR/suites.tsv" <<'PY'
import json, sys

project, ok, imported, version, tsv = sys.argv[1:6]
suites = []
with open(tsv, encoding="utf-8") as fh:
    for line in fh:
        name, code, passed, failed = line.rstrip("\n").split("\t")
        suites.append({"name": name, "exit": int(code), "passed": passed, "failed": failed})
print(json.dumps({"project": project, "ok": ok == "1", "import_ok": imported == "1", "godot": version, "suites": suites}))
PY
  [ "$overall" = 1 ] && exit 0 || exit 1
fi

echo "Godot $VERSION  |  project: $PROJECT"
if [ "$DO_IMPORT" = 1 ]; then
  [ "$import_ok" = 1 ] && echo "  import      ok" || echo "  import      FAILED (see $LOG_DIR/import.log)"
fi
for i in "${!names[@]}"; do
  line="  ${names[$i]}"
  printf '%-14s exit=%s  passed=%s  failed=%s\n' "$line" "${codes[$i]}" "${passes[$i]}" "${fails[$i]}"
  if [ "${fails[$i]}" != "0" ] && [ "${fails[$i]}" != "?" ]; then
    grep -E '^FAIL' "$LOG_DIR/${names[$i]}.log" | sed 's/^/      /'
  fi
done

if [ "$overall" = 1 ]; then
  echo "VERIFY: PASS"
  exit 0
fi
echo "VERIFY: FAIL (logs in $LOG_DIR)"
exit 1
