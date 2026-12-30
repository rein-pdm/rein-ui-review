#!/bin/sh
# Print the one failure line of the page check, so a failed check never reads as a
# pass or as `none`. Each page script prints it when it fails, with its cause. The
# run code names the run in the logs: the session id, else UTC time and process id.
# Usage: not-run.sh <script name> <cause>
code=${CLAUDE_CODE_SESSION_ID:-$(date -u +%Y%m%dT%H%M%SZ)-$$}
printf '%s did not run, so the page check is not a pass. Cause: %s. Run code: %s. Fix: run the script by hand, fix the cause, then review again.\n' \
  "${1:-unknown script}" "${2:-unknown cause}" "$code"
