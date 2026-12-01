#!/usr/bin/env bash
# Print the triggers of approved skill-incubator trials at session start.
command -v incubator >/dev/null 2>&1 || exit 0
incubator triggers || exit 0
