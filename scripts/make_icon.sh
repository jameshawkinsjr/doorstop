#!/bin/bash
# Regenerates Resources/AppIcon.icns from the door drawn in scripts/make_icon.swift.
set -euo pipefail
cd "$(dirname "$0")/.."

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
swiftc -parse-as-library -o "$TMP/make_icon" scripts/make_icon.swift
"$TMP/make_icon" Resources/AppIcon.icns
echo "Wrote Resources/AppIcon.icns"
