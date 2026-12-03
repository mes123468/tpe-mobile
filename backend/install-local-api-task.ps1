$ErrorActionPreference = 'Stop'

$taskName = 'WCU TPE Local API'
$scriptPath = Join-Path $PSScriptRoot 'start-local-api.ps1'
$powerShellPath = (Get-Process -Id $PID).Path
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()

$action = New-ScheduledTaskAction `
    -Execute $powerShellPath `
    -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$scriptPath`"" `
    -WorkingDirectory $PSScriptRoot
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $identity.Name
$principal = New-ScheduledTaskPrincipal `
    -UserId $identity.Name `
    -LogonType Interactive `
    -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet `
    -MultipleInstances IgnoreNew `
    -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -StartWhenAvailable `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -RestartCount 3 `
    -RestartInterval (New-TimeSpan -Minutes 1)

Register-ScheduledTask `
    -TaskName $taskName `
    -Action $action `
    -Trigger $trigger `
    -Principal $principal `
    -Settings $settings `
    -Description 'Keeps the local Wachemo TPE API and MySQL listener running for the signed-in user.' `
    -Force | Out-Null

Start-ScheduledTask -TaskName $taskName
Write-Output "Registered and started '$taskName' for $($identity.Name)."