#!/bin/bash
# Keep the original build command working from any directory.
set -eu
exec "$(dirname "$0")/scripts/build.sh" "$@"
