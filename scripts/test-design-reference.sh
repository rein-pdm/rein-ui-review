#!/bin/sh
# Tests of scripts/design-reference.sh. No network: a stub gh on PATH.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
script="$here/design-reference.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
SCRIPT=design-reference.sh
OWN='https://github.com/acme/app/blob/abc123/DESIGN.md'
DS='https://github.com/acme/design-system'

mkdir "$tmp/bin"
cat > "$tmp/bin/gh" <<'EOF'
#!/bin/sh
echo "$*" >> "$GH_LOG"
reply() { # mode, link: yes prints the link, 404 is not found, other is an error
  case $1 in
    yes) echo "$2" ;;
    404) echo "gh: Not Found (HTTP 404)" >&2; exit 1 ;;
    *) echo "gh: Server Error (HTTP 500)" >&2; exit 1 ;;
  esac
}
case "$*" in
  *"/pulls/"*) echo "acme/app abc123" ;;
  *"repos/acme/app --jq"*) reply "${GH_REPO:-yes}" "acme/app" ;;
  *"/contents/DESIGN.md"*) reply "$GH_DESIGN" "https://github.com/acme/app/blob/abc123/DESIGN.md" ;;
  *"repos/acme/design-system"*) reply "$GH_DS" "https://github.com/acme/design-system" ;;
  *) echo "gh: unexpected call $*" >&2; exit 1 ;;
esac
EOF
chmod +x "$tmp/bin/gh"
PATH="$tmp/bin:$PATH"
GH_LOG="$tmp/gh.log"
export PATH GH_LOG

fail=0
check() { # name, want, got
  if [ "$2" = "$3" ]; then
    echo "ok - $1"
  else
    echo "not ok - $1"
    printf '  want: %s\n  got:  %s\n' "$2" "$3"
    fail=1
  fi
}
failcheck() { # name, got, cause: the whole cause that not-run.sh must print
  want=$(sh "$here/not-run.sh" "$SCRIPT" "$3" | sed 's/Run code: [^ ]*/Run code: X/')
  have=$(printf '%s\n' "$2" | sed 's/Run code: [^ ]*/Run code: X/')
  check "$1" "$want" "$have"
}

got=$(GH_DESIGN=yes GH_DS=404 sh "$script" acme/app#3)
check "own DESIGN.md wins" "$OWN" "$got"
got=$(GH_DESIGN=yes GH_DS=404 sh "$script" https://github.com/acme/app/pull/3)
check "a pull request link works too" "$OWN" "$got"
got=$(GH_DESIGN=404 GH_DS=yes sh "$script" acme/app#3)
check "no DESIGN.md: the organization design system" "$DS" "$got"
got=$(GH_DESIGN=404 GH_DS=404 sh "$script" acme/app#3)
check "neither: none" "none" "$got"
got=$(GH_DESIGN=500 GH_DS=yes sh "$script" acme/app#3 2>/dev/null) || true
failcheck "other error on DESIGN.md prints the failure line, not none" "$got" "look up DESIGN.md in acme/app: gh: Server Error (HTTP 500)"
got=$(GH_DESIGN=404 GH_DS=500 sh "$script" acme/app#3 2>/dev/null) || true
failcheck "other error on the design system prints the failure line" "$got" "look up the design-system repository of acme: gh: Server Error (HTTP 500)"
got=$(GH_REPO=404 GH_DESIGN=404 GH_DS=yes sh "$script" acme/app#3 2>/dev/null) || true
failcheck "an unreadable head repository is not none" "$got" "read head repository acme/app: cannot read it (check that the token has access): gh: Not Found (HTTP 404)"
got=$(sh "$script" 2>/dev/null) && st=0 || st=$?
failcheck "a missing argument prints the usage" "$got" "usage: design-reference.sh <owner/repo#N or pull request link>"
check "a usage error exits 2" 2 "$st"

echo
if [ "$fail" -eq 0 ]; then echo "design-reference: all passed"; else echo "design-reference: FAILED"; exit 1; fi
