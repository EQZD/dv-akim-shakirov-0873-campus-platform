#!/usr/bin/env bash
set -euo pipefail

usage() { echo "Usage: $0 --bucket BUCKET [--database DATABASE] [--prefix PREFIX]"; }
bucket=""; database="campus"; prefix="postgres"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --help) usage; exit 0 ;;
    --bucket) bucket="${2:?missing bucket}"; shift 2 ;;
    --database) database="${2:?missing database}"; shift 2 ;;
    --prefix) prefix="${2:?missing prefix}"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done
[[ -n "$bucket" ]] || { echo "--bucket is required" >&2; usage >&2; exit 2; }

client_major="$(pg_dump --version | awk '{print $3}' | cut -d. -f1)"
server_major="$(psql --dbname="${DB_URL:?DB_URL is required}" --no-password --tuples-only --no-align -c 'SHOW server_version' | cut -d. -f1)"
if [[ "$client_major" != "$server_major" ]]; then
  echo "pg_dump major version $client_major does not match PostgreSQL server major version $server_major" >&2
  exit 1
fi

timestamp="$(date -u +%Y%m%dT%H%M%SZ)"
file="/tmp/${database}-${timestamp}.sql.gz"
pg_dump --no-password --dbname="${DB_URL:?DB_URL is required}" --format=plain | gzip -c > "$file"
aws s3 cp "$file" "s3://${bucket}/${prefix}/${timestamp}.sql.gz"
rm -f "$file"
