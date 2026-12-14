param(
  [Parameter(Mandatory)]
  [ValidateSet("apply", "destroy")]
  [string]$Action,

  [Parameter(Mandatory)] [string]$Region,
  [Parameter(Mandatory)] [string]$Profile,
  [Parameter(Mandatory)] [string]$InstanceId,
  [Parameter(Mandatory)] [string]$Bucket,
  [Parameter(Mandatory)] [string]$ManifestPath,
  [Parameter(Mandatory)] [string]$ManifestHash
)

$ErrorActionPreference = "Stop"

function Invoke-Aws {
  param([string[]]$Arguments)
  $result = & aws @Arguments
  if ($LASTEXITCODE -ne 0) {
    throw "AWS CLI command failed (exit $LASTEXITCODE): aws $($Arguments -join ' ')"
  }
  return $result
}

$awsBase = @("--region", $Region)
if (-not [string]::IsNullOrWhiteSpace($Profile)) {
  $awsBase += @("--profile", $Profile)
}

$objectKey = "terraform-managed/monitoring-$ManifestHash.yaml"
$s3Uri = "s3://$Bucket/$objectKey"
$tempManifest = "/tmp/dv-akim-shakirov-0873-monitoring.yaml"
$s3Version = $null
$parametersFile = Join-Path ([IO.Path]::GetTempPath()) ("ssm-monitoring-" + [guid]::NewGuid().ToString("N") + ".json")

try {
  if (-not (Test-Path -LiteralPath $ManifestPath)) {
    throw "Monitoring manifest not found: $ManifestPath"
  }

  $putJson = Invoke-Aws ($awsBase + @(
    "s3api", "put-object", "--bucket", $Bucket, "--key", $objectKey,
    "--body", $ManifestPath, "--server-side-encryption", "AES256", "--output", "json"
  )) | Out-String
  $put = $putJson | ConvertFrom-Json
  $s3Version = $put.VersionId

  $online = $false
  for ($attempt = 0; $attempt -lt 120; $attempt++) {
    $ping = Invoke-Aws ($awsBase + @(
      "ssm", "describe-instance-information", "--filters", "Key=InstanceIds,Values=$InstanceId",
      "--query", "InstanceInformationList[0].PingStatus", "--output", "text"
    )) | Out-String
    if ($ping.Trim() -eq "Online") {
      $online = $true
      break
    }
    Start-Sleep -Seconds 5
  }

  if (-not $online) {
    if ($Action -eq "destroy") {
      Write-Warning "SSM is offline; monitoring resources will disappear with the k3s EC2 instances."
      return
    }
    throw "The k3s server did not become available in SSM."
  }

  if ($Action -eq "apply") {
    $kubectlAction = "apply"
    $kubectlOptions = ""
  } else {
    $kubectlAction = "delete"
    $kubectlOptions = "--ignore-not-found=true"
  }

  $remoteScript = @'
set -euo pipefail
for attempt in $(seq 1 120); do
  if sudo k3s kubectl get nodes >/dev/null 2>&1; then break; fi
  sleep 5
done
sudo k3s kubectl get nodes >/dev/null
aws s3 cp "__S3_URI__" "__MANIFEST_PATH__" --region "__REGION__"
if [ "__ACTION__" = "apply" ]; then
  sudo k3s kubectl create namespace dv-akim-shakirov-0873 --dry-run=client -o yaml | sudo k3s kubectl apply -f -
  sudo k3s kubectl apply -f "__MANIFEST_PATH__"
  sudo k3s kubectl rollout restart deployment/dv-akim-shakirov-0873-grafana -n dv-akim-shakirov-0873
  sudo k3s kubectl rollout status deployment/dv-akim-shakirov-0873-grafana -n dv-akim-shakirov-0873 --timeout=180s
else
  sudo k3s kubectl delete -f "__MANIFEST_PATH__" --ignore-not-found=true
fi
rm -f "__MANIFEST_PATH__"
'@
  $remoteScript = $remoteScript.Replace("__S3_URI__", $s3Uri).
    Replace("__MANIFEST_PATH__", $tempManifest).
    Replace("__REGION__", $Region).
    Replace("__KUBECTL_ACTION__", $kubectlAction).
    Replace("__KUBECTL_OPTIONS__", $kubectlOptions).
    Replace("__ACTION__", $Action)
  $encodedScript = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($remoteScript))
  $remoteCommand = "echo $encodedScript | base64 -d | sudo bash"

  $parameterJson = @{ commands = @($remoteCommand) } | ConvertTo-Json -Compress
  [IO.File]::WriteAllText($parametersFile, $parameterJson, [Text.UTF8Encoding]::new($false))
  $parametersUri = "file://" + ($parametersFile -replace "\\", "/")
  $commandId = Invoke-Aws ($awsBase + @(
    "ssm", "send-command", "--instance-ids", $InstanceId,
    "--document-name", "AWS-RunShellScript", "--parameters", $parametersUri,
    "--query", "Command.CommandId", "--output", "text"
  )) | Out-String
  $commandId = $commandId.Trim()

  $deadline = [DateTime]::UtcNow.AddMinutes(15)
  do {
    Start-Sleep -Seconds 5
    try {
      $status = Invoke-Aws ($awsBase + @(
        "ssm", "get-command-invocation", "--command-id", $commandId,
        "--instance-id", $InstanceId, "--query", "Status", "--output", "text"
      )) | Out-String
      $status = $status.Trim()
    } catch {
      $status = "Pending"
    }
    if ($status -in @("Success", "Failed", "Cancelled", "TimedOut", "Undeliverable", "Terminated")) {
      break
    }
  } while ([DateTime]::UtcNow -lt $deadline)

  if ($status -ne "Success") {
    $details = Invoke-Aws ($awsBase + @(
      "ssm", "get-command-invocation", "--command-id", $commandId,
      "--instance-id", $InstanceId, "--output", "json"
    )) | Out-String | ConvertFrom-Json
    $message = "SSM $Action failed with status $status."
    if ($details.StandardOutputContent) { $message += "`n" + $details.StandardOutputContent }
    if ($details.StandardErrorContent) { $message += "`n" + $details.StandardErrorContent }
    if ($Action -eq "destroy") {
      Write-Warning "$message`nEC2 teardown will remove any remaining cluster resources."
    } else {
      throw $message
    }
  } else {
    Write-Host "Monitoring $Action completed successfully."
  }
}
finally {
  Remove-Item -LiteralPath $parametersFile -Force -ErrorAction SilentlyContinue
  if ($s3Version -and $s3Version -ne "null") {
    try {
      Invoke-Aws ($awsBase + @(
        "s3api", "delete-object", "--bucket", $Bucket, "--key", $objectKey,
        "--version-id", $s3Version, "--output", "json"
      )) | Out-Null
    } catch {
      Write-Warning "Could not remove temporary S3 manifest version $s3Version."
    }
  }
}
