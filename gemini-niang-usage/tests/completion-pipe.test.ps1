$ErrorActionPreference='Stop'
$app=Split-Path $PSScriptRoot -Parent
. (Join-Path $app 'runtime\supervisor-task.ps1')
. (Join-Path $app 'runtime\hooks.ps1')
. (Join-Path $app 'runtime\install-preflight.ps1')
. (Join-Path $app 'runtime\completion-notifications.ps1')
$profileDir=Join-Path ([IO.Path]::GetTempPath()) ('gemini-hook-test-'+[Guid]::NewGuid())
$hooksFile=Join-Path $profileDir '.gemini\config\hooks.json'
$script:dataDir=$profileDir
$script:appDir=$app
$script:config=@{appDir=$app;dataDir=$profileDir;nodePath=(Resolve-WidgetNode)}
try {
  Write-WidgetSupervisorJson $hooksFile @{other=@{enabled=$false}}
  Set-WidgetCompletionHook -Config $script:config -Enabled $true -ProfileDir $profileDir
  Set-WidgetCompletionHook -Config $script:config -Enabled $true -ProfileDir $profileDir
  $hooks=Get-Content -LiteralPath $hooksFile -Raw | ConvertFrom-Json
  if(!$hooks.other -or @($hooks.'hajimi-niang-completion'.Stop).Count-ne 1){throw 'Hook install must preserve existing hooks and be idempotent.'}
  Initialize-CompletionNotificationState @{taskCompletionBubble=$true}
  Start-CompletionMonitor
  $payload='{"conversationId":"fixture","executionNum":1,"terminationReason":"model_stop","fullyIdle":true}'
  $hook=Join-Path $app 'runtime\completion-hook.mjs'
  $null=$payload | & $script:config.nodePath $hook $profileDir
  $deadline=[DateTime]::UtcNow.AddSeconds(6)
  do {Start-Sleep -Milliseconds 50;Read-CompletionMonitorOutput} until($script:completionPending -or [DateTime]::UtcNow-gt $deadline)
  if(!$script:completionPending){throw 'Stop event failed to reach the widget.'}
  Set-WidgetCompletionHook -Config $script:config -Enabled $false -ProfileDir $profileDir
  $hooks=Get-Content -LiteralPath $hooksFile -Raw | ConvertFrom-Json
  if(!$hooks.other -or $hooks.'hajimi-niang-completion'){throw 'Uninstall must remove only the managed hook.'}
  'PASS: Antigravity Stop hook install, live process delivery and uninstall.'
}finally{
  function Stop-TemporaryCompletion {}
  Stop-CompletionMonitor
  if(([IO.Path]::GetDirectoryName($profileDir) -eq [IO.Path]::GetTempPath().TrimEnd('\')) -and
     ([IO.Path]::GetFileName($profileDir) -like 'gemini-hook-test-*')){
    Remove-Item -LiteralPath $profileDir -Recurse -Force
  }
}
