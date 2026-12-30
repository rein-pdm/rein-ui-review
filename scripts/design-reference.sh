#!/bin/sh
# Print the design reference of a pull request: the link of DESIGN.md in the head
# repository at the head commit, else the link of the design-system repository of
# the base organization, else `none`. Output: one link or `none`. Only HTTP 404 means
# "not found". Another gh error, or a head repository that gh cannot read (a private
# repository without access also answers 404), prints the failure line (not-run.sh)
# and exits 1. Known limit: a private design-system repository without access reads
# as `none`, because its 404 looks the same as a missing repository.
# Usage: design-reference.sh <owner/repo#N or pull request link>
set -eu
here=$(dirname "$0")
err=$(mktemp)
printed=
finish() {
  status=$?
  if [ -z "$printed" ]; then
    # The cause is the first line that the failed command wrote.
    cause=$(head -n 1 "$err" 2>/dev/null || true)
    sh "$here/not-run.sh" design-reference.sh "${cause:-unknown error}"
    status=1
  fi
  rm -f "$err"
  exit "$status"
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
  *) echo "usage: design-reference.sh <owner/repo#N or pull request link>" > "$err"; exit 2 ;;
esac

info=$(gh api "repos/$slug/pulls/$num" --jq '.head.repo.full_name + " " + .head.sha' 2>"$err")
head_repo=${info%% *}
sha=${info#* }
# A 404 on DESIGN.md means "absent" only when the head repository itself is readable.
if ! gh api "repos/$head_repo" --jq .full_name >/dev/null 2>"$err"; then
  echo "cannot read head repository $head_repo (check that the token has access): $(head -n 1 "$err")" > "$err"
  exit 1
fi
link=$(lookup "repos/$head_repo/contents/DESIGN.md?ref=$sha" .html_url)
if [ -z "$link" ]; then
  link=$(lookup "repos/${slug%%/*}/design-system" .html_url)
fi
printed=1
printf '%s\n' "${link:-none}"
