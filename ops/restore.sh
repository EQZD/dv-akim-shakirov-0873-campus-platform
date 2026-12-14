#!/usr/bin/env bash
set -euo pipefail

usage() { echo "Usage: $0 --file S3_URI"; }
file=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --help) usage; exit 0 ;;
    --file) file="${2:?missing file}"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done
[[ -n "$file" ]] || { echo "--file is required" >&2; exit 2; }
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
aws s3 cp "$file" "$tmp"
gunzip -c "$tmp" | psql --no-password --set ON_ERROR_STOP=1 "${DB_URL:?DB_URL is required}"
