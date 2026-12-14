#!/usr/bin/env bash
set -euo pipefail

usage() { echo "Usage: $0 [URL]"; }
if [[ "${1:-}" == "--help" ]]; then usage; exit 0; fi
url="${1:-http://127.0.0.1:8000/healthz}"
curl --fail --silent --show-error --max-time 5 "$url" >/dev/null
