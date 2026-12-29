#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p work
cat Sources/KclipApp/Brand.swift scripts/render-icons.swift > work/render-icons.swift
swift work/render-icons.swift
iconutil -c icns Resources/AppIcon.iconset -o Resources/AppIcon.icns
