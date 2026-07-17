#!/bin/bash
# Builds and launches BusyLight (menu bar app, no window to bring forward).
set -euo pipefail
cd "$(dirname "$0")/.."

./scripts/build.sh
open /Applications/BusyLight.app
