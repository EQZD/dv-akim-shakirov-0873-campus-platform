#!/usr/bin/env bash
set -euo pipefail

usage() { echo "Usage: RESTORE_DB_URL=postgresql://... $0 --file S3_URI --target-name EMPTY_TEST_DATABASE"; }
file=""; target_name=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --help) usage; exit 0 ;;
    --file) file="${2:?missing file}"; shift 2 ;;
    --target-name) target_name="${2:?missing target database name}"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done
[[ -n "$file" ]] || { echo "--file is required" >&2; exit 2; }
[[ -n "$target_name" ]] || { echo "--target-name is required" >&2; usage >&2; exit 2; }
[[ "$target_name" != "campus" ]] || { echo "refusing to restore into the application database 'campus'" >&2; exit 1; }
target_url="${RESTORE_DB_URL:?RESTORE_DB_URL must connect to the separate restore-test database}"
actual_name="$(psql --no-password --tuples-only --no-align "$target_url" -c 'SELECT current_database()')"
[[ "$actual_name" == "$target_name" ]] || {
  echo "target name mismatch: URL connects to '$actual_name', expected '$target_name'" >&2
  exit 1
}
object_count="$(psql --no-password --tuples-only --no-align "$target_url" -c \
  "SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = 'public' AND c.relkind IN ('r','p','S','v','m','f')")"
[[ "$object_count" == "0" ]] || {
  echo "refusing to restore: public schema has $object_count existing objects" >&2
  exit 1
}
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
aws s3 cp "$file" "$tmp"
gunzip -c "$tmp" | psql --no-password --set ON_ERROR_STOP=1 "$target_url"
