#!/usr/bin/env bash
# Runs the tests of the Dart package in the current directory with coverage.
# Needs hottest 0.4.0 or newer.
set -uo pipefail

report=build/hottest/report.json
hottest --coverage --file-reporter="json:$report" || exit

# hottest runs a failed first test of a file again and passes when that one does.
# Only a test it stopped for taking too long may pass that way.
if grep '"message":"flaky: ' "$report" | grep -v 'hung: still running'; then
  echo 'A test failed and only passed when it ran again.'
  exit 1
fi
