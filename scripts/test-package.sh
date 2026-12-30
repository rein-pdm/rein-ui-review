#!/bin/sh
# Test that npm pack ships every check script, PAGE.md and frameworks.txt. No network.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
out=$(cd "$root" && npm pack --dry-run 2>&1) || { sh "$root/scripts/not-run.sh" test-package.sh 'npm pack --dry-run failed'; exit 1; }
fail=0

ships() { # file path, relative to the package root
  if printf '%s\n' "$out" | awk -v f="$1" '$NF == f { found = 1 } END { exit !found }'; then
    echo "ok - npm pack ships $1"
  else
    echo "not ok - npm pack does not ship $1"
    fail=1
  fi
}

for path in "$root"/scripts/*.sh; do
  case $(basename "$path") in test-*) continue ;; esac
  ships "scripts/$(basename "$path")"
done
ships PAGE.md
ships frameworks.txt
ships scripts/page-candidates.awk

echo
if [ "$fail" -eq 0 ]; then echo "package: all passed"; else echo "package: FAILED"; exit 1; fi
