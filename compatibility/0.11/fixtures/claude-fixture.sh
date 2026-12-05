#!/bin/bash
set -euo pipefail
volume=$1
exec "$volume/bun" "$volume/claude-fixture-endpoint.js" "$volume/claude"
