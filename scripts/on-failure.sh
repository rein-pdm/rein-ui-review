# Sourced by the page scripts, never run. Needs $here (the scripts folder) and $name
# (the script name). It makes $err, the file where a failing step writes its message,
# and prints the failure line (not-run.sh) when the script ends before it sets
# printed=1. Set $step to name the running step: it prefixes the cause.
err=$(mktemp)
printed=
step=
finish() {
  status=$?
  if [ -z "$printed" ]; then
    cause=$(head -n 1 "$err" 2>/dev/null || true)
    sh "$here/not-run.sh" "$name" "${step:+$step: }${cause:-the step wrote no message}"
    [ "$status" -ne 0 ] || status=1
  fi
  rm -f "$err"
  exit "$status"
}
trap finish EXIT
