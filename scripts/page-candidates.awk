# The awk program of page-candidates.sh. It reads a unified diff on stdin and the pattern
# file named by $FW, and prints one line per candidate page. A bad pattern file writes
# its message on stderr and exits 1: page-candidates.sh turns it into the failure line.
# The patterns are read here, from the file, so their backslashes survive.
BEGIN {
  while ((getline line < ENVIRON["FW"]) > 0) {
    row++
    if (line == "" || substr(line, 1, 1) == "#") continue
    m = split(line, f, "\t")
    if (m < 4) { printf "frameworks.txt row %d has fewer than 4 tab-separated fields\n", row > "/dev/stderr"; exit 1 }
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
/^diff --git / { flush(); path = headerPath($0); hunks = 0; pure = 0; inhunk = 0; start(); next }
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
# "diff --git a/P b/P": P may hold " b/", so take the second half when both halves are
# equal; a rename (different halves) falls back to the first " b/".
function headerPath(line,   rest, half) {
  rest = substr(line, 12)
  half = (length(rest) - 5) / 2
  if (half == int(half) && substr(rest, 1, 2) == "a/" && substr(rest, 3, half) == substr(rest, length(rest) - half + 1))
    return substr(rest, length(rest) - half + 1)
  return substr(line, index(line, " b/") + 3)
}
