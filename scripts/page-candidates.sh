#!/bin/sh
# Print each added line that may serve a page a person sees, as
# <path>:<line>: <kind>, or `none`. Patterns are in frameworks.txt; the rule of a
# page is in PAGE.md. A failure prints the failure line (not-run.sh), never `none`.
# Known limit: only the patterns in frameworks.txt find a page.
# Usage: page-candidates.sh <owner/repo#N or pull request link>
#        page-candidates.sh --diff <file>   (a unified diff, for tests)
set -eu
here=$(dirname "$0")
err=$(mktemp)
printed=
finish() {
  status=$?
  if [ -z "$printed" ]; then
    # The cause is the first line that the failed command wrote.
    cause=$(head -n 1 "$err" 2>/dev/null || true)
    sh "$here/not-run.sh" page-candidates.sh "${cause:-unknown error}"
    status=1
  fi
  rm -f "$err"
  exit "$status"
}
trap finish EXIT

# The diff and the file names are data: awk reads them, nothing runs them.
# The patterns are read inside awk from frameworks.txt, so their backslashes survive.
# shellcheck disable=SC2016
prog='
BEGIN {
  while ((getline line < ENVIRON["FW"]) > 0) {
    if (line == "" || substr(line, 1, 1) == "#") continue
    m = split(line, f, "\t")
    if (m < 4) continue
    n++; K[n] = f[1]; S[n] = f[2]; R[n] = f[3]; P[n] = f[4]
  }
  close(ENVIRON["FW"])
  if (n == 0) { printf "frameworks.txt is missing or empty\n" > "/dev/stderr"; exit 1 }
}
function start(   i) {
  excluded = 0; source = 0; pathKind = ""; pathDone = 0; pageHits = 0; hintLine = ""
  for (i = 1; i <= n; i++) {
    if (R[i] == "exclude" && path ~ P[i]) excluded = 1
    if (R[i] == "source" && path ~ P[i]) source = 1
    if (R[i] == "page" && S[i] == "path" && pathKind == "" && path ~ P[i]) pathKind = K[i]
  }
}
function flush() {
  if (path == "") return
  if (!excluded && (source || pathKind != "") && hunks == 0 && !pure) print path ": not checked: no patch from GitHub"
  if (!excluded && pathKind == "" && pageHits == 0 && hintLine != "") print hintLine
  path = ""
}
/^diff --git / { flush(); path = substr($0, index($0, " b/") + 3); hunks = 0; pure = 0; inhunk = 0; start(); next }
!inhunk && /^(similarity index 100%|deleted file mode|new empty file)/ { pure = 1; next }
/^@@ / { hunks++; inhunk = 1; s = $0; sub(/^@@ -[^ ]* \+/, "", s); newln = s + 0 - 1; next }
inhunk && /^\+/ {
  newln++
  if (excluded) next
  text = substr($0, 2)
  if (pathKind != "") { if (!pathDone) { print path ":" newln ": " pathKind; pathDone = 1 } next }
  for (i = 1; i <= n; i++) {
    if (S[i] != "line") continue
    if (R[i] == "page" && text ~ P[i]) { print path ":" newln ": " K[i]; pageHits++; next }
    if (R[i] == "hint" && hintLine == "" && text ~ P[i]) hintLine = path ":" newln ": " K[i]
  }
  next
}
inhunk && /^ / { newln++; next }
END { flush() }
'

fw="$here/../frameworks.txt"
if [ "${1:-}" = --diff ]; then
  body=$(cat "${2:?usage: page-candidates.sh --diff <file>}")
else
  pr="${1:?usage: page-candidates.sh <owner/repo#N or pull request link>}"
  case $pr in
    https://github.com/*/pull/*)
      rest=${pr#https://github.com/}
      slug=${rest%%/pull/*}
      num=${rest#*/pull/}
      num=${num%%/*} ;;
    */*#*) slug=${pr%%#*}; num=${pr#*#} ;;
    *) echo "usage: page-candidates.sh <owner/repo#N or pull request link>" > "$err"; exit 2 ;;
  esac
  # One unified diff per file, as git prints it. A deleted file, an empty file (the
  # sha of the empty blob) and a pure rename add no line. Another file with no patch
  # keeps only its header, so awk reports it as not checked.
  body=$(gh api --paginate "repos/$slug/pulls/$num/files" --jq '
    .[] |
    "diff --git a/\(.filename) b/\(.filename)\n" +
    (if .status == "removed" then "deleted file mode\n"
     elif .sha == "e69de29bb2d1d6434b8b29ae775ad8c2e48c5391" then "new empty file\n"
     elif .patch then .patch + "\n"
     elif .status == "renamed" then "similarity index 100%\n"
     else "" end)' 2>"$err")
fi
[ -n "$body" ] || { echo "empty diff" > "$err"; exit 1; }

out=$(printf '%s\n' "$body" | FW="$fw" awk "$prog" 2>"$err")
printed=1
if [ -z "$out" ]; then
  echo none
else
  printf '%s\n' "$out"
fi
