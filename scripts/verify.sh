#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
swift run --build-system native KclipCoreTests
