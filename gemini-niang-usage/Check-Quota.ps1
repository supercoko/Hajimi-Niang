param([switch]$Json)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'runtime\install-preflight.ps1')
$nodePath=$null
$configFile=Join-Path $PSScriptRoot 'installation.json'
if(Test-Path -LiteralPath $configFile){
  $config=Get-Content -LiteralPath $configFile -Raw -Encoding UTF8|ConvertFrom-Json
  if(Test-Path -LiteralPath $config.nodePath){$nodePath=$config.nodePath}
}
if(!$nodePath){$nodePath=Resolve-WidgetNode}
$arguments=@((Join-Path $PSScriptRoot 'runtime\check-quota.mjs'))
if($Json){$arguments+='--json'}
& $nodePath @arguments
exit $LASTEXITCODE
