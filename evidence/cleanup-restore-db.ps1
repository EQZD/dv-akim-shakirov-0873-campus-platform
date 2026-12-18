$ErrorActionPreference = 'Stop'
$remoteScript = @'
set -euo pipefail
NS=dv-akim-shakirov-0873
POD="$(kubectl -n "$NS" get pod -l app=dv-akim-shakirov-0873-postgres -o jsonpath='{.items[0].metadata.name}')"
TARGET=restore_role_validation_20261218_0035z
kubectl -n "$NS" exec "$POD" -- dropdb -U postgres --if-exists "$TARGET"
REMAINS="$(kubectl -n "$NS" exec "$POD" -- psql -X -U postgres -d postgres -Atc "SELECT count(*) FROM pg_database WHERE datname='$TARGET'")"
test "$REMAINS" = 0
printf 'PASS: isolated validation database %s was removed; live campus database was not touched.\n' "$TARGET"
'@
$parameters = @{ commands = @($remoteScript) } | ConvertTo-Json -Compress
$paramsPath = Join-Path ([System.IO.Path]::GetTempPath()) ('ssm-restore-cleanup-' + [guid]::NewGuid().ToString('N') + '.json')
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
    throw "SSM test database cleanup ended with status $($result.Status)"
}
$result.StandardOutputContent
