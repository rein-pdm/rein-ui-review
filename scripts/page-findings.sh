#!/bin/sh
# Turn the answers for the page candidates into finding lines, or `-`. The candidates
# file is the output of page-candidates.sh. The answers file has one tab-separated
# line for each candidate:
#   <path>:<line> TAB designed TAB <evidence path:line>
#   <path>:<line> TAB exempt:<reason> TAB <evidence path:line>
#   <path>:<line> TAB undesigned TAB <problem> TAB <the design to use>
# Known limit: the evidence is checked for its form (path:line), not for its truth.
# Usage: page-findings.sh <candidates file> <answers file>
set -eu
err=$(mktemp)
printed=
finish() {
  if [ -z "$printed" ]; then
    # The cause is the first line that the failed command wrote, for the run log.
    if [ -s "$err" ]; then head -n 1 "$err" >&2; fi
    sh "$(dirname "$0")/not-run.sh"
  fi
  rm -f "$err"
  exit 0
}
trap finish EXIT

cands=${1:?usage: page-findings.sh <candidates file> <answers file>}
answers=${2:?usage: page-findings.sh <candidates file> <answers file>}
# page-candidates.sh never prints nothing, so an empty candidates file is an error.
[ -s "$cands" ] && [ -r "$answers" ] || { echo "the candidates file is empty, or a file is not readable" >&2; exit 1; }

# The paths and the answers are data: awk reads them, nothing runs them.
# shellcheck disable=SC2016
prog='
BEGIN {
  OK["json-only"] = 1; OK["health-check"] = 1; OK["file-download"] = 1
  OK["test-fixture"] = 1; OK["text-email"] = 1; OK["not-a-page"] = 1
  EVID = "^.+:[0-9]+$"
  while ((getline line < ENVIRON["ANS"]) > 0) {
    split(line, f, "\t")
    if (!(f[1] in A)) A[f[1]] = line
  }
  close(ENVIRON["ANS"])
}
# A path with a space does not fit the schema: its place is `not checked`, and the
# path goes into the text.
function finding(sev, p, l, problem, fix,   where, lead) {
  if (p ~ /[[:space:]]/) { where = "not checked"; lead = p ":" l " " }
  else { where = p ":" l; lead = "" }
  out = out sev ": ui: " where ": designed: " lead problem ". Fix: " fix "\n"
}
$0 == "none" || $0 == "" { next }
/^(Critical|Major|Minor): / { out = out $0 "\n"; next }
/: not checked: no patch from GitHub$/ {
  p = $0; sub(/: not checked: no patch from GitHub$/, "", p)
  out = out "Major: ui: not checked: designed: " p " has no patch from GitHub, so its page is not read. Fix: split the change, then review again.\n"
  next
}
$0 !~ /^.+:[0-9]+: [^ ]+$/ {
  out = out "Major: ui: not checked: designed: candidate line is not readable: " $0 ". Fix: run page-candidates.sh by hand, then review again.\n"
  next
}
{
  key = $0; sub(/: [^ ]+$/, "", key)
  p = key; sub(/:[0-9]+$/, "", p)
  l = key; sub(/^.*:/, "", l)
  if (!(key in A)) {
    finding("Major", p, l, "no answer for this page", "answer it against PAGE.md and the design reference, then review again.")
    next
  }
  n = split(A[key], f, "\t")
  verdict = f[2]; ev = f[3]
  if (verdict == "designed") {
    if (ev !~ EVID) finding("Major", p, l, "the answer has no path:line evidence", "give the path:line that shows the design, then review again.")
  } else if (verdict ~ /^exempt:/) {
    reason = substr(verdict, 8)
    if (!(reason in OK)) finding("Major", p, l, "exempt reason \"" reason "\" is not in the list of PAGE.md", "answer designed or undesigned, or use a listed reason.")
    else if (ev !~ EVID) finding("Major", p, l, "the exemption has no path:line evidence", "give the path:line that shows the reason, then review again.")
    else if (reason == "text-email" || reason == "not-a-page") finding("Minor", p, l, "exempt as " reason ", evidence " ev, "confirm the exemption.")
  } else if (verdict == "undesigned") {
    if (f[3] == "" || f[4] == "") finding("Major", p, l, "the answer has no problem or no design", "answer it again with both, then review again.")
    else finding("Major", p, l, f[3], f[4])
  } else {
    finding("Major", p, l, "the answer has no usable verdict", "answer designed, exempt or undesigned, then review again.")
  }
}
END { if (out == "") print "-"; else printf "%s", out }
'

findings=$(ANS="$answers" awk "$prog" "$cands" 2>"$err")
printed=1
printf '%s\n' "$findings"
