#!/usr/bin/env bash
# Dispatch a complexity-optimizer report run to Codex via codex-dispatch.
#
# Usage:
#   ./run_via_codex.sh <target_repo_path>
#   ./run_via_codex.sh <target_repo_path> --max-findings <N>
#
# Environment:
#   CODEX_DISPATCH_SCRIPT   Full path to codex_dispatch_role.py
#                           Default: ${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}/codex-dispatch/scripts/codex_dispatch_role.py
#   CLAUDE_SKILLS_DIR       Directory containing the codex-dispatch skill.
#                           Default: $HOME/.claude/skills
#
# Notes:
# - Mode is `reviewer`: report-only, lives in <target>/.codex-dispatch/runs/<id>/result.md
# - WORKDIR is the git toplevel of the target — required absolute by codex-dispatch contract.
# - When to use this wrapper vs running the scanner directly: see SKILL.md "Codex dispatch (large codebases)".

set -euo pipefail

usage() {
  cat >&2 <<'USAGE'
Usage:
  run_via_codex.sh <target_repo_path>
  run_via_codex.sh <target_repo_path> --max-findings <N>   # N in 1..80, default 30
USAGE
  exit 64
}

# --- Arg parsing -------------------------------------------------------------
if [[ $# -eq 1 ]]; then
  RAW_TARGET="$1"
  MAX_FINDINGS=30
elif [[ $# -eq 3 && "$2" == "--max-findings" ]]; then
  RAW_TARGET="$1"
  MAX_FINDINGS="$3"
else
  usage
fi

if ! [[ "$MAX_FINDINGS" =~ ^[1-9][0-9]*$ ]] || (( MAX_FINDINGS > 80 )); then
  echo "ERROR: --max-findings must be an integer in 1..80 (got: $MAX_FINDINGS)" >&2
  exit 64
fi

# --- Resolve absolute git toplevel ------------------------------------------
if [[ ! -d "$RAW_TARGET" ]]; then
  echo "ERROR: target does not exist: $RAW_TARGET" >&2
  exit 66
fi

TARGET="$(git -C "$RAW_TARGET" rev-parse --show-toplevel 2>/dev/null)" || {
  echo "ERROR: $RAW_TARGET is not inside a git repo (codex-dispatch WORKDIR must be a git toplevel)" >&2
  exit 65
}
TARGET="$(cd "$TARGET" && pwd)"

# --- Locate dispatch script (parameterised for portability) -----------------
DISPATCH_SCRIPT="${CODEX_DISPATCH_SCRIPT:-${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}/codex-dispatch/scripts/codex_dispatch_role.py}"
if [[ ! -x "$DISPATCH_SCRIPT" ]]; then
  echo "ERROR: codex-dispatch script not found or not executable: $DISPATCH_SCRIPT" >&2
  echo "Set CODEX_DISPATCH_SCRIPT or CLAUDE_SKILLS_DIR to override." >&2
  exit 69
fi

# --- Resolve skill paths -----------------------------------------------------
SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCANNER="$SKILL_DIR/scripts/analyze_complexity.py"

# Shell-quoted values for the VERIFICATION command (handles paths with spaces).
SCANNER_Q="$(printf '%q' "$SCANNER")"
TARGET_Q="$(printf '%q' "$TARGET")"

# --- Build task packet -------------------------------------------------------
PACKET="$(mktemp -t complexity-XXXXXX.md)"
trap 'rm -f "$PACKET"' EXIT

cat >"$PACKET" <<PACKET_EOF
MODE: reviewer
WORKDIR: $TARGET
OBJECTIVE: Produce a complexity-hotspot review of the codebase at $TARGET using the bundled scanner and the report-template format.

WRITE SCOPE:
- none

NON-GOALS:
- Do not modify any source files.
- Do not run tests or install dependencies.
- Do not propose fixes that change observable behavior without listing the behavioral assumptions.

CONTEXT:
- Scanner: $SCANNER (Python stdlib, scans 12 languages)
- Report template: $SKILL_DIR/references/report-template.md
- Optimization playbook: $SKILL_DIR/references/optimization-playbook.md

VERIFICATION:
- Run: python3 $SCANNER_Q $TARGET_Q --format json --max-findings $MAX_FINDINGS
- For the top 5 to 10 high-severity findings, read the flagged file around the reported line (plus or minus 20 lines) to confirm the pattern.
- Inspect with: nl -ba <file> | sed -n '<start>,<end>p'
- Discard findings the source context disproves; mark them as "scanner false positive" with one-line evidence.

DELIVERABLE:
- A markdown report following the structure in references/report-template.md, with Summary, Findings, and Verification sections populated.
- Each kept finding includes: location (file:line), current pattern, estimated current complexity, recommended change, estimated complexity after, risk level, tests/measurements needed.
- Mark Changes Made as "none (report-only)".
- Findings sorted by severity then estimated impact.
PACKET_EOF

# --- Dispatch ----------------------------------------------------------------
exec python3 "$DISPATCH_SCRIPT" --task "$PACKET"
