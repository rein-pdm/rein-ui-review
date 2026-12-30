#!/bin/sh
# Tests of scripts/page-findings.sh. No network. Each output is checked against the
# pattern in review-handler's findings.schema.json (copied below, same source).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
script="$here/page-findings.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
FAILURE='Major: ui: not checked: designed: page check did not run. This is not a pass. Fix: run the script by hand, fix the error, then review again.'
n=0
fail=0

run() { # candidates text, answers text: runs the script, prints the findings
  printf '%b' "$1" > "$tmp/cands"
  printf '%b' "$2" > "$tmp/answers"
  sh "$script" "$tmp/cands" "$tmp/answers"
}

check() { # name, want, got: saves the output for the schema check
  n=$((n + 1))
  printf '%s\n' "$3" > "$tmp/out.$n"
  if [ "$2" = "$3" ]; then
    echo "ok - $1"
  else
    echo "not ok - $1"
    printf '  want: %s\n  got:  %s\n' "$2" "$3"
    fail=1
  fi
}

check "a designed page with evidence is no finding" "-" \
  "$(run 'src/a.rs:1: content-type\n' 'src/a.rs:1\tdesigned\tsrc/a.rs:1\n')"
check "an exemption from the closed list with evidence is no finding" "-" \
  "$(run 'src/a.rs:1: content-type\n' 'src/a.rs:1\texempt:json-only\tsrc/a.rs:1\n')"
check "text-email gives a Minor line" \
  "Minor: ui: src/a.tsx:5: designed: exempt as text-email, evidence src/a.tsx:5. Fix: confirm the exemption." \
  "$(run 'src/a.tsx:5: email-template\n' 'src/a.tsx:5\texempt:text-email\tsrc/a.tsx:5\n')"
check "not-a-page gives a Minor line" \
  "Minor: ui: src/a.rs:5: designed: exempt as not-a-page, evidence src/a.rs:5. Fix: confirm the exemption." \
  "$(run 'src/a.rs:5: content-type\n' 'src/a.rs:5\texempt:not-a-page\tsrc/a.rs:5\n')"
check "an exemption reason off the list is a Major line" \
  'Major: ui: src/a.rs:1: designed: exempt reason "made-up" is not in the list of PAGE.md. Fix: answer designed or undesigned, or use a listed reason.' \
  "$(run 'src/a.rs:1: content-type\n' 'src/a.rs:1\texempt:made-up\tsrc/a.rs:1\n')"
check "an exemption without evidence is a Major line" \
  "Major: ui: src/a.rs:1: designed: the exemption has no path:line evidence. Fix: give the path:line that shows the reason, then review again." \
  "$(run 'src/a.rs:1: content-type\n' 'src/a.rs:1\texempt:json-only\t\n')"
check "a designed answer without evidence is a Major line" \
  "Major: ui: src/a.rs:1: designed: the answer has no path:line evidence. Fix: give the path:line that shows the design, then review again." \
  "$(run 'src/a.rs:1: content-type\n' 'src/a.rs:1\tdesigned\tno evidence\n')"
check "a candidate with no answer is a Major line" \
  "Major: ui: src/b.rs:2: designed: no answer for this page. Fix: answer it against PAGE.md and the design reference, then review again." \
  "$(run 'src/a.rs:1: content-type\nsrc/b.rs:2: content-type\n' 'src/a.rs:1\tdesigned\tsrc/a.rs:1\n')"
check "an undesigned page gives its problem and design" \
  "Major: ui: src/a.rs:1: designed: Button has no token. Fix: Use the token color." \
  "$(run 'src/a.rs:1: content-type\n' 'src/a.rs:1\tundesigned\tButton has no token\tUse the token color.\n')"
check "an undesigned answer without a design is a Major line" \
  "Major: ui: src/a.rs:1: designed: the answer has no problem or no design. Fix: answer it again with both, then review again." \
  "$(run 'src/a.rs:1: content-type\n' 'src/a.rs:1\tundesigned\tButton has no token\n')"
check "an unknown verdict is a Major line" \
  "Major: ui: src/a.rs:1: designed: the answer has no usable verdict. Fix: answer designed, exempt or undesigned, then review again." \
  "$(run 'src/a.rs:1: content-type\n' 'src/a.rs:1\tmaybe\tsrc/a.rs:1\n')"
check "a path with a space goes into the text, not the where field" \
  "Major: ui: not checked: designed: src/my page.tsx:3 Button has no token. Fix: Use the token color." \
  "$(run 'src/my page.tsx:3: content-type\n' 'src/my page.tsx:3\tundesigned\tButton has no token\tUse the token color.\n')"
check "a candidate with no patch is a Major line with its path" \
  "Major: ui: not checked: designed: src/page.rs has no patch from GitHub, so its page is not read. Fix: split the change, then review again." \
  "$(run 'src/page.rs: not checked: no patch from GitHub\n' '')"
check "no candidates gives -" "-" "$(run 'none\n' '')"
check "an empty candidates file prints the failure line" "$FAILURE" "$(run '' '' 2>/dev/null)"
check "a failed run prints the failure line" "$FAILURE" "$(sh "$script" 2>/dev/null || true)"

# The schema pattern, from review-handler's findings.schema.json (the "pattern" key).
cat > "$tmp/schema.js" <<'EOF'
const fs = require('fs');
const re = new RegExp(String.raw`^(-|((Critical|Major|Minor)( \([^)\n]+\))?: [a-z0-9-]+: (not checked|[^\s:]+(:[0-9]+)?): [^\n]+ Fix: [^\n]+(\n|$))+)$`);
let bad = 0;
for (const f of process.argv.slice(2)) {
  let s = fs.readFileSync(f, 'utf8');
  if (s.endsWith('\n')) s = s.slice(0, -1);
  if (!re.test(s)) { console.log('not ok - schema: ' + f + ': ' + s); bad = 1; }
}
if (!bad) console.log('ok - every finding line matches findings.schema.json');
process.exit(bad);
EOF
if node "$tmp/schema.js" "$tmp"/out.*; then :; else fail=1; fi

echo
if [ "$fail" -eq 0 ]; then echo "page-findings: all passed"; else echo "page-findings: FAILED"; exit 1; fi
