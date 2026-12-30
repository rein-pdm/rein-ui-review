#!/bin/sh
# Tests of scripts/page-candidates.sh. No network: a stub gh on PATH.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
script="$here/page-candidates.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
SCRIPT=page-candidates.sh

mkdir "$tmp/bin"
cat > "$tmp/bin/gh" <<'EOF'
#!/bin/sh
echo "call $(echo "$*" | tr '\n' ' ')" >> "$GH_LOG"
if [ -n "${GH_FAIL:-}" ]; then echo "$GH_FAIL" >&2; exit 1; fi
if [ -n "${GH_JSON:-}" ]; then
  for filter; do :; done # the last argument is the --jq filter
  jq -r "$filter" "$GH_JSON"
  exit
fi
cat "$GH_DIFF"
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
scan() { # diff text on stdin -> candidate output
  cat > "$tmp/in.diff"
  sh "$script" --diff "$tmp/in.diff"
}

# 1. The login page: a listener, a browser open and a text/plain page. One candidate.
got=$(scan <<'EOF'
diff --git a/src/account/login.rs b/src/account/login.rs
index 1111111..2222222 100644
--- a/src/account/login.rs
+++ b/src/account/login.rs
@@ -10,3 +10,8 @@ fn run() {
 context
+let listener = TcpListener::bind("127.0.0.1:0")?;
+open::that(&url)?;
+fn respond(stream: &mut TcpStream) {
+    let head = "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\n\r\n";
 more
EOF
)
check "login page gives one candidate on the content type line" \
  "src/account/login.rs:14: content-type" "$got"

# 2. A JSON API and terminal-only output give none.
got=$(scan <<'EOF'
diff --git a/src/http.rs b/src/http.rs
@@ -1,0 +1,4 @@
+fn post_json(url: &str, body: &str) -> Result<Value> {
+    let req = http::post(url).header("Content-Type", "application/json").body(body);
+    println!("{}", res.text());
+}
EOF
)
check "JSON API and terminal output give none" "none" "$got"

# 3. A removed line and an unchanged line give no candidate.
got=$(scan <<'EOF'
diff --git a/src/out.rs b/src/out.rs
@@ -1,2 +1,2 @@
-    write!(out, "text/plain")
+    write!(out, "plain")
 Content-Type: text/html
EOF
)
check "removed and unchanged lines give none" "none" "$got"

# 4. A long email template gives one candidate; a mail-send call gives one.
got=$(scan <<'EOF'
diff --git a/emails/welcome.mjml b/emails/welcome.mjml
new file mode 100644
@@ -0,0 +1,40 @@
+<mjml>
+  <mj-body>
EOF
)
check "email template gives one candidate on its first added line" \
  "emails/welcome.mjml:1: email-template" "$got"
got=$(scan <<'EOF'
diff --git a/src/mail.ts b/src/mail.ts
@@ -1,0 +1,2 @@
+  await sendMail({ to, subject, html });
+  log(done);
EOF
)
check "mail-send call gives one candidate" "src/mail.ts:1: mail-send" "$got"

# 5. A listener with no page match in its file gives one hint, on its first match.
got=$(scan <<'EOF'
diff --git a/src/cli/serve.rs b/src/cli/serve.rs
@@ -1,0 +1,3 @@
+let l = TcpListener::bind("127.0.0.1:8080")?;
+webbrowser::open(&url)?;
+webbrowser::open(&other)?;
EOF
)
check "listener with no page match gives one hint" \
  "src/cli/serve.rs:1: listener" "$got"

# 6. A gh error, an empty diff and a missing frameworks.txt print the failure line.
got=$(GH_FAIL="gh: Not Found (HTTP 404)" sh "$script" owner/repo#1 2>/dev/null) && st=0 || st=$?
failcheck "gh error prints the failure line with its cause" "$got" "read the files of pull request owner/repo#1: gh: Not Found (HTTP 404)"
check "a failure exits 1" 1 "$st"
: > "$tmp/empty.diff"
got=$(sh "$script" --diff "$tmp/empty.diff" 2>/dev/null) || true
failcheck "empty diff prints the failure line" "$got" "check the diff of diff file $tmp/empty.diff: the diff is empty (no changed file)"
mkdir "$tmp/pkg" "$tmp/pkg/scripts"
cp "$script" "$here/not-run.sh" "$here/on-failure.sh" "$here/page-candidates.awk" "$tmp/pkg/scripts/"
printf 'diff --git a/a.rs b/a.rs\n@@ -0,0 +1 @@\n+text/html\n' > "$tmp/one.diff"
got=$(sh "$tmp/pkg/scripts/page-candidates.sh" --diff "$tmp/one.diff" 2>/dev/null) || true
failcheck "missing frameworks.txt prints the failure line" "$got" "find the candidate pages of diff file $tmp/one.diff: frameworks.txt is missing or empty"
: > "$tmp/pkg/frameworks.txt"
got=$(sh "$tmp/pkg/scripts/page-candidates.sh" --diff "$tmp/one.diff" 2>/dev/null) || true
failcheck "empty frameworks.txt prints the failure line" "$got" "find the candidate pages of diff file $tmp/one.diff: frameworks.txt is missing or empty"
printf 'page\tline\n' > "$tmp/pkg/frameworks.txt"
got=$(sh "$tmp/pkg/scripts/page-candidates.sh" --diff "$tmp/one.diff" 2>/dev/null) || true
failcheck "a malformed frameworks.txt row names the row" "$got" "find the candidate pages of diff file $tmp/one.diff: frameworks.txt row 1 has fewer than 4 tab-separated fields"
got=$(sh "$script" --diff "$tmp/none.diff" 2>/dev/null) && st=0 || st=$?
failcheck "a missing diff file prints the failure line" "$got" "read diff file $tmp/none.diff: the file does not exist or is not readable"
check "a missing diff file exits 2" 2 "$st"
got=$(sh "$script" 2>/dev/null) || true
failcheck "no argument prints the usage" "$got" "usage: page-candidates.sh <owner/repo#N or pull request link> | --diff <file>"

# 7. A PR of 120 files makes a fixed number of gh calls, and finds the page in the last.
: > "$tmp/big.diff"
i=1
while [ "$i" -le 120 ]; do
  {
    printf 'diff --git a/src/f%s.rs b/src/f%s.rs\n' "$i" "$i"
    printf '@@ -0,0 +1 @@\n+let x = %s;\n' "$i"
  } >> "$tmp/big.diff"
  i=$((i + 1))
done
printf 'diff --git a/src/last.rs b/src/last.rs\n@@ -0,0 +1 @@\n+Content-Type: text/plain\n' >> "$tmp/big.diff"
: > "$GH_LOG"
GH_DIFF="$tmp/big.diff" sh "$script" owner/repo#7 > "$tmp/big.out"
check "120 files: exactly one gh call" "1" "$(grep -c '^call ' "$GH_LOG")"
check "120 files: the call pages the file list" "1" \
  "$(grep -c -- '^call api --paginate repos/owner/repo/pulls/7/files ' "$GH_LOG")"
check "120 files: the page in the last file is found" \
  "src/last.rs:1: content-type" "$(cat "$tmp/big.out")"

# 8. Deleted, renamed and no-patch files. Lock files and pictures give no line.
got=$(scan <<'EOF'
diff --git a/src/gone.rs b/src/gone.rs
deleted file mode 100644
--- a/src/gone.rs
+++ /dev/null
@@ -1,2 +0,0 @@
-Content-Type: text/plain
-x
EOF
)
check "deleted file gives none" "none" "$got"
got=$(scan <<'EOF'
diff --git a/old.rs b/new.rs
similarity index 100%
rename from old.rs
rename to new.rs
EOF
)
check "pure rename gives none" "none" "$got"
got=$(scan <<'EOF'
diff --git a/a.rs b/b.rs
similarity index 80%
rename from a.rs
rename to b.rs
@@ -1 +1 @@
-x
+Content-Type: text/plain
EOF
)
check "renamed file with a change gives its new path" "b.rs:1: content-type" "$got"
got=$(scan <<'EOF'
diff --git a/src/page.rs b/src/page.rs
EOF
)
check "source file with no patch is not checked" \
  "src/page.rs: not checked: no patch from GitHub" "$got"
got=$(scan <<'EOF'
diff --git a/package-lock.json b/package-lock.json
diff --git a/logo.png b/logo.png
diff --git a/font.woff2 b/font.woff2
EOF
)
check "lock file, picture and font with no patch give none" "none" "$got"

# The real --jq filter, on the JSON of the GitHub files API.
api() { # JSON -> candidate output
  printf '%s\n' "$1" > "$tmp/files.json"
  GH_JSON="$tmp/files.json" sh "$script" owner/repo#8 2>/dev/null
}
check "a PR that only deletes files gives none" "none" \
  "$(api '[{"filename":"a.rs","status":"removed","sha":"1","patch":"@@ -1 +0,0 @@\n-text/html"}]')"
check "an empty new file gives none" "none" \
  "$(api '[{"filename":"a/__init__.py","status":"added","sha":"e69de29bb2d1d6434b8b29ae775ad8c2e48c5391"}]')"
check "a pure rename from the API gives none" "none" \
  "$(api '[{"filename":"b.rs","status":"renamed","sha":"1"}]')"
check "a patch and a large file from the API" "a.rs:3: content-type
big.rs: not checked: no patch from GitHub" \
  "$(api '[{"filename":"a.rs","status":"modified","sha":"1","patch":"@@ -2 +2,2 @@\n x\n+text/html"},{"filename":"big.rs","status":"modified","sha":"2"}]')"
failcheck "an empty file list prints the failure line" "$(api "[]" || true)" "check the diff of pull request owner/repo#8: the diff is empty (no changed file)"

# A path that contains " b/" is read whole from the header.
got=$(scan <<'EOF'
diff --git a/x b/y b/z.rs b/x b/y b/z.rs
@@ -0,0 +1 @@
+Content-Type: text/plain
EOF
)
check "a path with b/ inside is read whole" "x b/y b/z.rs:1: content-type" "$got"

# 9. A document is excluded, and a line that starts with ++ or -- is a diff line.
got=$(scan <<'EOF'
diff --git a/docs/page.md b/docs/page.md
@@ -0,0 +1 @@
+Content-Type: text/plain
EOF
)
check "a document gives none" "none" "$got"
got=$(scan <<'EOF'
diff --git a/src/x.rs b/src/x.rs
@@ -1 +1,2 @@
--- Content-Type: text/plain
+++ Content-Type: text/html
EOF
)
check "an added line that starts with ++ is a candidate" "src/x.rs:1: content-type" "$got"

echo
if [ "$fail" -eq 0 ]; then echo "page-candidates: all passed"; else echo "page-candidates: FAILED"; exit 1; fi
