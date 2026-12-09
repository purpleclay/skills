#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "$(realpath "$0")")/../setup.sh"

# No front matter, so nothing records this spec's type, though it reads as a bug fix.
publishes specs/empty-file.md 'Stop `todo` crashing on an empty todo file' unrecorded_fix_body ''
