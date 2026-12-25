#!/bin/bash
# builds bin/mac and restarts the arrow so it runs the new code
set -eo pipefail
cd "$(dirname "$0")"
swift build -c release 2>&1 | grep -E 'error:|warning:|Build|Compiling' | sort -u | tail -20
mkdir -p bin
bin/mac arrow off 2>/dev/null || true
cp .build/release/mac bin/mac
ln -sf mac bin/logic
bin/mac say || true
