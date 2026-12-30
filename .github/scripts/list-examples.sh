#!/usr/bin/env bash
# Prints the workspace packages with an app for the platform $1 (android or ios)
# as a JSON list, without the plugin itself. Needs neither Flutter nor melos.
set -euo pipefail

sed -n '/^workspace:/,/^[^ ]/s/^  - //p' pubspec.yaml |
  while read -r directory; do
    if [ -d "$directory/$1" ]; then
      sed -n 's/^name: *//p' "$directory/pubspec.yaml"
    fi
  done |
  jq -Rnce '[inputs | select(. != "home_widget")] | select(. != [])'
