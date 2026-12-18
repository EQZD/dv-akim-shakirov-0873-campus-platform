$ErrorActionPreference = 'Stop'
$remoteScript = @'
set -euo pipefail
NS=dv-akim-shakirov-0873
printf '%s\n' '=== Cluster workload and backup schedule ==='
kubectl -n "$NS" get cronjob,jobs,pods -o wide
printf '%s\n' '=== PostgreSQL roles ==='
POD="$(kubectl -n "$NS" get pod -l app=dv-akim-shakirov-0873-postgres -o jsonpath='{.items[0].metadata.name}')"
kubectl -n "$NS" exec "$POD" -- psql -X -U postgres -d campus -P pager=off -c "SELECT rolname, rolsuper, rolcreatedb, rolcreaterole, rolcanlogin FROM pg_roles WHERE rolname IN ('postgres','admin','app_rw','app_ro') ORDER BY rolname;"
printf '%s\n' '=== All objects currently owned by app_rw ==='
kubectl -n "$NS" exec "$POD" -- psql -X -U postgres -d campus -P pager=off -c "SELECT n.nspname AS schema, c.relkind, c.relname AS object, pg_get_userbyid(c.relowner) AS owner FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE pg_get_userbyid(c.relowner)='app_rw' ORDER BY n.nspname,c.relkind,c.relname;"
printf '%s\n' '=== Public table and sequence owners and runtime privileges ==='
kubectl -n "$NS" exec "$POD" -- psql -X -U postgres -d campus -P pager=off -c "SELECT c.relkind, c.relname, pg_get_userbyid(c.relowner) AS owner, has_table_privilege('app_rw', c.oid, 'SELECT') AS rw_select, has_table_privilege('app_rw', c.oid, 'INSERT') AS rw_insert, has_table_privilege('app_rw', c.oid, 'UPDATE') AS rw_update, has_table_privilege('app_rw', c.oid, 'DELETE') AS rw_delete, has_table_privilege('app_ro', c.oid, 'SELECT') AS ro_select, has_table_privilege('app_ro', c.oid, 'INSERT') AS ro_insert FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind IN ('r','p','S') ORDER BY c.relkind,c.relname;"
kubectl -n "$NS" exec "$POD" -- psql -X -U postgres -d campus -P pager=off -c "SELECT has_schema_privilege('app_rw','public','CREATE') AS rw_schema_create, has_schema_privilege('admin','public','CREATE') AS admin_schema_create;"
printf '%s\n' '=== DROP denied for app_rw (transaction rolls back on error) ==='
if drop_output="$(kubectl -n "$NS" exec "$POD" -- psql -X -v ON_ERROR_STOP=1 -U postgres -d campus -c 'BEGIN; SET LOCAL ROLE app_rw; DROP TABLE public.papers; ROLLBACK;' 2>&1)"; then
  printf '%s\n' 'FAIL: DROP succeeded; transaction was rolled back but owner policy is wrong.'
  exit 1
elif printf '%s' "$drop_output" | grep -q 'must be owner of table papers'; then
  printf '%s\n' 'PASS: PostgreSQL denied DROP TABLE papers to app_rw; the failed transaction was rolled back on disconnect.'
else
  printf '%s\n' "$drop_output"
  printf '%s\n' 'FAIL: DROP failed for an unexpected reason.'
  exit 1
fi
'@
$parameters = @{ commands = @($remoteScript) } | ConvertTo-Json -Compress
$paramsPath = Join-Path ([System.IO.Path]::GetTempPath()) ('ssm-readonly-' + [guid]::NewGuid().ToString('N') + '.json')
[System.IO.File]::WriteAllText($paramsPath, $parameters)
try {
    $commandId = aws ssm send-command --profile css4003 --region eu-central-1 --instance-ids i-02cc9dcc1112dfc74 --document-name AWS-RunShellScript --parameters ('file://' + $paramsPath) --query Command.CommandId --output text
} finally {
    Remove-Item -LiteralPath $paramsPath -Force
}
for ($attempt = 0; $attempt -lt 30; $attempt++) {
    Start-Sleep -Seconds 2
    $result = aws ssm get-command-invocation --profile css4003 --region eu-central-1 --command-id $commandId --instance-id i-02cc9dcc1112dfc74 --output json | ConvertFrom-Json
    if ($result.Status -in @('Success', 'Failed', 'Cancelled', 'TimedOut')) { break }
}
if ($result.Status -ne 'Success') {
    $result.StandardErrorContent
    throw "SSM command ended with status $($result.Status)"
}
$result.StandardOutputContent
