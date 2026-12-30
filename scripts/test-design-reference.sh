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
failcheck() { # name, got, cause (a part of the cause line; may be empty)
  case $2 in
    "$SCRIPT did not run, so the page check is not a pass. Cause: "*"$3"*". Run code: "?*". Fix: "*) echo "ok - $1" ;;
    *) echo "not ok - $1"; printf '  got:  %s\n' "$2"; fail=1 ;;
  esac
}
check() { # name, want, got
  if [ "$2" = "$3" ]; then
    echo "ok - $1"
  else
    echo "not ok - $1"
    printf '  want: %s\n  got:  %s\n' "$2" "$3"
    fail=1
  fi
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
failcheck "other error on DESIGN.md prints the failure line, not none" "$got" "HTTP 500"
got=$(GH_DESIGN=404 GH_DS=500 sh "$script" acme/app#3 2>/dev/null) || true
failcheck "other error on the design system prints the failure line" "$got" "HTTP 500"
got=$(GH_REPO=404 GH_DESIGN=404 GH_DS=yes sh "$script" acme/app#3 2>/dev/null) || true
failcheck "an unreadable head repository is not none" "$got" "cannot read head repository acme/app (check that the token has access)"
got=$(sh "$script" 2>/dev/null) && st=0 || st=$?
failcheck "a missing argument prints the failure line" "$got" ""
check "a failure exits 1" 1 "$st"

echo
if [ "$fail" -eq 0 ]; then echo "design-reference: all passed"; else echo "design-reference: FAILED"; exit 1; fi
