$ErrorActionPreference = 'Stop'
$remoteScript = @'
set -euo pipefail
NS=dv-akim-shakirov-0873
POD="$(kubectl -n "$NS" get pod -l app=dv-akim-shakirov-0873-postgres -o jsonpath='{.items[0].metadata.name}')"
TARGET=restore_role_validation_20261218_0035z
DUMP=s3://dv-akim-shakirov-0873-backups/postgres/pre-role-migration-20261218T234000Z.sql.gz
printf 'Target database: %s\nBackup object: %s\n' "$TARGET" "$DUMP"
EXISTS="$(kubectl -n "$NS" exec "$POD" -- psql -X -U postgres -d postgres -Atc "SELECT count(*) FROM pg_database WHERE datname='$TARGET'")"
test "$EXISTS" = 0
kubectl -n "$NS" exec "$POD" -- createdb -U postgres "$TARGET"
OBJECTS="$(kubectl -n "$NS" exec "$POD" -- psql -X -U postgres -d "$TARGET" -Atc "SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind IN ('r','p','S','v','m','f')")"
test "$OBJECTS" = 0
aws s3 cp "$DUMP" - 2>/dev/null | gzip -dc | kubectl -n "$NS" exec -i "$POD" -- sh -c 'PGPASSWORD="$POSTGRES_PASSWORD" psql -X -h 127.0.0.1 -U postgres -d "$1" --set ON_ERROR_STOP=1' _ "$TARGET"
printf '%s\n' '=== Restored row counts ==='
kubectl -n "$NS" exec "$POD" -- psql -X -U postgres -d "$TARGET" -P pager=off -c "SELECT (SELECT count(*) FROM public.papers) AS papers, (SELECT count(*) FROM public.restore_probe) AS restore_probe;"
printf '%s\n' '=== Restored public object owners ==='
kubectl -n "$NS" exec "$POD" -- psql -X -U postgres -d "$TARGET" -P pager=off -c "SELECT c.relkind, c.relname, pg_get_userbyid(c.relowner) AS owner FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind IN ('r','p','S') ORDER BY c.relkind,c.relname;"
printf '%s\n' '=== Application readiness after isolated restore ==='
APP="$(kubectl -n "$NS" get pod -l app=dv-akim-shakirov-0873-app -o jsonpath='{.items[0].metadata.name}')"
kubectl -n "$NS" exec "$APP" -- python -c 'import json,urllib.request; r=urllib.request.urlopen("http://127.0.0.1:8000/readyz",timeout=10); d=json.load(r); print(json.dumps(d,sort_keys=True)); assert d["ready"] and d["db"] and d["storage"]'
'@
$parameters = @{ commands = @($remoteScript) } | ConvertTo-Json -Compress
$paramsPath = Join-Path ([System.IO.Path]::GetTempPath()) ('ssm-restore-' + [guid]::NewGuid().ToString('N') + '.json')
[System.IO.File]::WriteAllText($paramsPath, $parameters)
try {
    $commandId = aws ssm send-command --profile css4003 --region eu-central-1 --instance-ids i-02cc9dcc1112dfc74 --document-name AWS-RunShellScript --parameters ('file://' + $paramsPath) --query Command.CommandId --output text
} finally {
    Remove-Item -LiteralPath $paramsPath -Force
}
for ($attempt = 0; $attempt -lt 90; $attempt++) {
    Start-Sleep -Seconds 2
    $result = aws ssm get-command-invocation --profile css4003 --region eu-central-1 --command-id $commandId --instance-id i-02cc9dcc1112dfc74 --output json | ConvertFrom-Json
    if ($result.Status -in @('Success', 'Failed', 'Cancelled', 'TimedOut')) { break }
}
if ($result.Status -ne 'Success') {
    $result.StandardOutputContent
    $result.StandardErrorContent
    throw "SSM restore validation ended with status $($result.Status)"
}
$result.StandardOutputContent
