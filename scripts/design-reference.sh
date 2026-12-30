#!/bin/sh
# Print the design reference of a pull request: the link of DESIGN.md in the head
# repository at the head commit, else the link of the design-system repository of
# the base organization, else `none`. Only HTTP 404 means "not found". Another gh
# error prints the failure line (not-run.sh).
# Usage: design-reference.sh <owner/repo#N or pull request link>
set -eu
here=$(dirname "$0")
err=$(mktemp)
printed=
finish() {
  if [ -z "$printed" ]; then
    # The cause is the first line that the failed command wrote, for the run log.
    if [ -s "$err" ]; then head -n 1 "$err" >&2; fi
    sh "$here/not-run.sh"
  fi
  rm -f "$err"
  exit 0
}
trap finish EXIT

# Print the value of a gh api field. Print nothing on HTTP 404. Fail on other errors.
lookup() {
  if out=$(gh api "$1" --jq "$2" 2>"$err"); then
    printf '%s\n' "$out"
  elif grep -q 'HTTP 404' "$err"; then
    :
  else
    return 1
  fi
}

pr="${1:?usage: design-reference.sh <owner/repo#N or pull request link>}"
case $pr in
  https://github.com/*/pull/*)
    rest=${pr#https://github.com/}
    slug=${rest%%/pull/*}
    num=${rest#*/pull/}
    num=${num%%/*} ;;
  */*#*) slug=${pr%%#*}; num=${pr#*#} ;;
  *) echo "usage: design-reference.sh <owner/repo#N or pull request link>" >&2; exit 2 ;;
esac

info=$(gh api "repos/$slug/pulls/$num" --jq '.head.repo.full_name + " " + .head.sha' 2>"$err")
head_repo=${info%% *}
sha=${info#* }
link=$(lookup "repos/$head_repo/contents/DESIGN.md?ref=$sha" .html_url)
if [ -z "$link" ]; then
  link=$(lookup "repos/${slug%%/*}/design-system" .html_url)
fi
printed=1
printf '%s\n' "${link:-none}"
