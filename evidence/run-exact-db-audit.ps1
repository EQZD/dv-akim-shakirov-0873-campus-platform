$ErrorActionPreference = 'Stop'
$sql = [System.IO.File]::ReadAllText((Join-Path (Get-Location) 'ops/check-postgres-privileges.sql'))
$encodedSql = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($sql))
$remoteScript = @"
set -euo pipefail
NS=dv-akim-shakirov-0873
POD=`$(kubectl -n "`$NS" get pod -l app=dv-akim-shakirov-0873-postgres -o jsonpath='{.items[0].metadata.name}')
printf '%s' '$encodedSql' | base64 -d | kubectl -n "`$NS" exec -i "`$POD" -- psql -X -U postgres -d campus --set ON_ERROR_STOP=1 -P pager=off
"@
$parameters = @{ commands = @($remoteScript) } | ConvertTo-Json -Compress
$paramsPath = Join-Path ([System.IO.Path]::GetTempPath()) ('ssm-db-audit-' + [guid]::NewGuid().ToString('N') + '.json')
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
    throw "Exact PostgreSQL audit ended with status $($result.Status)"
}
$result.StandardOutputContent
