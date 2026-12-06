#!/usr/bin/env bash
# Point Git at the versioned hooks in tools/hooks. Run once per clone.
set -euo pipefail
root="$(git rev-parse --show-toplevel)"
cd "$root"
chmod +x tools/hooks/pre-commit
git config core.hooksPath tools/hooks
echo "hooks installed: core.hooksPath=$(git config core.hooksPath)"
echo "pre-commit runs: tools/verify.sh --no-import"
