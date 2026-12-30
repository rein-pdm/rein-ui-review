#!/bin/sh
# Print the one failure line of the page check. Each page script prints it when it
# fails, so a failed check never reads as a pass or as `none`.
echo 'Major: ui: not checked: designed: page check did not run. This is not a pass. Fix: run the script by hand, fix the error, then review again.'
