#!/bin/sh
# Print each added line that may serve a page a person sees, as
# <path>:<line>: <kind>, or `none`. Patterns are in frameworks.txt; the rule of a
# page is in PAGE.md; the awk program is page-candidates.awk. A failure prints the
# failure line (not-run.sh), never `none`.
# Known limit: only the patterns in frameworks.txt find a page. A framework that is
# not listed is found only by the review question about pages: add its pattern.
# Usage: page-candidates.sh <owner/repo#N or pull request link>
#        page-candidates.sh --diff <file>   (a unified diff, for tests)
set -eu
here=$(dirname "$0")
name=page-candidates.sh
usage="usage: page-candidates.sh <owner/repo#N or pull request link> | --diff <file>"
. "$here/on-failure.sh"

[ $# -ge 1 ] || { echo "$usage" > "$err"; exit 2; }
fw="$here/../frameworks.txt"
if [ "$1" = --diff ]; then
  [ $# -ge 2 ] || { echo "$usage" > "$err"; exit 2; }
  step="read diff file $2"
  [ -r "$2" ] || { echo "the file does not exist or is not readable" > "$err"; exit 2; }
  body=$(cat "$2")
  what="diff file $2"
else
  pr=$1
  case $pr in
    https://github.com/*/pull/*)
      rest=${pr#https://github.com/}
      slug=${rest%%/pull/*}
      num=${rest#*/pull/}
      num=${num%%[/?#]*} ;;
    */*#*) slug=${pr%%#*}; num=${pr#*#} ;;
    *) echo "$usage" > "$err"; exit 2 ;;
  esac
  what="pull request $slug#$num"
  step="read the files of $what"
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
step="check the diff of $what"
[ -n "$body" ] || { echo "the diff is empty (no changed file)" > "$err"; exit 1; }

# The diff and the file names are data: awk reads them, nothing runs them.
step="find the candidate pages of $what"
out=$(printf '%s\n' "$body" | FW="$fw" awk -f "$here/page-candidates.awk" 2>"$err")
printed=1
if [ -z "$out" ]; then
  echo none
else
  printf '%s\n' "$out"
fi
