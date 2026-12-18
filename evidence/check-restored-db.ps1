$ErrorActionPreference = 'Stop'
$remoteScript = @'
set -euo pipefail
NS=dv-akim-shakirov-0873
POD="$(kubectl -n "$NS" get pod -l app=dv-akim-shakirov-0873-postgres -o jsonpath='{.items[0].metadata.name}')"
TARGET=restore_role_validation_20261218_0035z
printf '%s\n' '=== Isolated restore verification ==='
kubectl -n "$NS" exec "$POD" -- psql -X -U postgres -d "$TARGET" -P pager=off -c "SELECT (SELECT count(*) FROM public.papers) AS papers, (SELECT count(*) FROM public.restore_probe) AS restore_probe;"
kubectl -n "$NS" exec "$POD" -- psql -X -U postgres -d "$TARGET" -P pager=off -c "SELECT c.relkind, c.relname, pg_get_userbyid(c.relowner) AS owner FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind IN ('r','p','S') ORDER BY c.relkind,c.relname;"
APP="$(kubectl -n "$NS" get pod -l app=dv-akim-shakirov-0873-app -o jsonpath='{.items[0].metadata.name}')"
kubectl -n "$NS" exec "$APP" -- python -c 'import json,urllib.request; d=json.load(urllib.request.urlopen("http://127.0.0.1:8000/readyz",timeout=10)); print(json.dumps(d,sort_keys=True)); assert d["ready"] and d["checks"]["db"] and d["checks"]["storage"]'
printf '%s\n' 'PASS: isolated restore row checks and live application readiness are healthy.'
'@
$parameters = @{ commands = @($remoteScript) } | ConvertTo-Json -Compress
$paramsPath = Join-Path ([System.IO.Path]::GetTempPath()) ('ssm-restore-check-' + [guid]::NewGuid().ToString('N') + '.json')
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
    $result.StandardOutputContent
    $result.StandardErrorContent
    throw "SSM restore verification ended with status $($result.Status)"
}
$result.StandardOutputContent
