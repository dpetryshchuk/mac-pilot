#!/bin/bash
# builds bin/logic and restarts the arrow so it runs the new code
set -eo pipefail
cd "$(dirname "$0")"
swift build -c release 2>&1 | grep -E 'error:|warning:|Build|Compiling' | sort -u | tail -20
mkdir -p bin
bin/logic arrow off 2>/dev/null || true
cp .build/release/logic bin/logic
bin/logic say || true
