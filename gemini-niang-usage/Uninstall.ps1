$ErrorActionPreference='Stop'
$config=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'installation.json') -Raw -Encoding UTF8|ConvertFrom-Json
. (Join-Path $PSScriptRoot 'runtime\supervisor-task.ps1')
. (Join-Path $PSScriptRoot 'runtime\update-common.ps1')
$lock=Enter-WidgetUpdateLock
try {
  $journal=Read-WidgetUpdateJson (Join-Path (Get-WidgetUpdateAgentDir) 'update-transaction.json')
  if($journal -and $journal.phase-notin @('committed','rolled-back')){throw 'Recover the unfinished update before disabling the widget.'}
$null=Get-WidgetSupervisorInfo -AppDir $PSScriptRoot -Configuration $config
# Refuse a foreign startup registration before stopping this installation.
if(Test-Path -LiteralPath $config.startupShortcut){
  $link=(New-Object -ComObject WScript.Shell).CreateShortcut($config.startupShortcut)
  if(!(Test-WidgetStartupShortcutIdentity -Shortcut $link -AppDir $PSScriptRoot)){throw 'Startup shortcut identity mismatch.'}
}
$null=Unregister-WidgetSupervisorTask -AppDir $PSScriptRoot
Stop-WidgetGui -AppDir $PSScriptRoot -DataDir $config.dataDir
if(Test-Path -LiteralPath $config.startupShortcut){
  Remove-Item -LiteralPath $config.startupShortcut
}
. (Join-Path $PSScriptRoot 'runtime\hooks.ps1')
Set-WidgetCompletionHook -Config $config -Enabled $false
. (Join-Path $PSScriptRoot 'runtime\tokens.ps1')
try{Set-WidgetTokenCapture -Config $config -Enabled $false}catch{Write-Warning $_.Exception.Message}
$config|Add-Member -NotePropertyName disabledAt -NotePropertyValue ([DateTime]::UtcNow.ToString('o')) -Force
Write-WidgetSupervisorJson (Join-Path $PSScriptRoot 'installation.json') $config
Write-Output 'Gemini Niang disabled. Source files and preferences were preserved.'
} finally {Exit-WidgetUpdateLock $lock}
