function Set-WidgetTokenCapture {
  param($Config,[bool]$Enabled,[string]$ProfileDir=[Environment]::GetFolderPath('UserProfile'))
  $file=Join-Path $ProfileDir '.gemini\antigravity-cli\settings.json'
  $exists=Test-Path -LiteralPath $file
  if(!$exists -and !$Enabled){return}
  $settings=[ordered]@{}
  if($exists){
    $previous=Get-Content -LiteralPath $file -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
    if($previous -isnot [pscustomobject]){throw 'CLI 设置文件需要是 JSON 对象。'}
    foreach($prop in $previous.PSObject.Properties){$settings[$prop.Name]=$prop.Value}
  }

  if(!$Config.nodePath -or !$Config.appDir -or !$Config.dataDir){throw '请先安装 Gemini 娘。'}
  $scriptFile=Join-Path $Config.appDir 'runtime\token-statusline.mjs'
  $paths=@($Config.nodePath,$scriptFile,$Config.dataDir)
  if($paths -match '[%!"\r\n]'){throw '程序或数据目录含有 CLI 状态栏无法安全引用的字符。'}
  # cmd /c removes the outer quote pair before parsing the quoted paths.
  $command='""'+($paths -join '" "')+'""'
  $configured=$settings.Contains('statusLine')
  $suffix='" "'+$scriptFile+'" "'+$Config.dataDir+'""'
  $owned=$configured -and [string]$settings.statusLine.command -cmatch ('^""[^"]+'+[regex]::Escape($suffix)+'$')
  if($Enabled){
    if($configured -and !$owned){throw '检测到已有自定义 CLI 状态栏，当前配置已保留。'}
    if($owned -and $settings.statusLine.command -ceq $command -and ($settings.statusLine.enabled -ne $false)){return}
    $settings.statusLine=@{type='command';command=$command;enabled=$true;stack_with_default=$true}
  }elseif($owned){$settings.Remove('statusLine')}
  else{return}

  Write-WidgetSupervisorJson $file $settings -Depth 100
}
function Invoke-WidgetTokenCaptureAction([bool]$Enabled) {
  $script:context.IsOpen=$false
  try {
    Set-WidgetTokenCapture -Config $script:config -Enabled $Enabled
    $message=if($Enabled){'CLI Token 采集已配置。重新打开 agy 并开始或继续一次对话后，即可查询用量。'}
      else{'本挂件的 CLI Token 采集已停用。重新打开 agy 后生效。'}
  } catch {$message=$_.Exception.Message}
  [Windows.MessageBox]::Show($script:window,$message,'CLI Token 采集')|Out-Null
}
function Format-WidgetTokenCount($Value) {
  if($null-eq $Value){return '—'}
  return ([long]$Value).ToString('N0')
}
function Get-WidgetTokenSummary([string]$DataDir) {
  try{
    $snapshot=Read-WidgetUpdateJson (Join-Path $DataDir 'token-usage.json')
    if(!$snapshot.at -or ($null-eq $snapshot.input -and $null-eq $snapshot.output)){throw 'Missing token snapshot'}
    $at=[DateTimeOffset]::FromUnixTimeMilliseconds([long]$snapshot.at).ToLocalTime().ToString('yyyy-MM-dd HH:mm:ss')
    $lines=@("最近一次 Antigravity CLI 上报  $at")
    if($snapshot.model){$lines+=([string]$snapshot.model)}
    $lines+=@(
      '',
      ('上下文输入  '+(Format-WidgetTokenCount $snapshot.input)),
      ('上下文输出  '+(Format-WidgetTokenCount $snapshot.output))
    )
    if($snapshot.contextSize-gt 0){$lines+=('上下文窗口  '+(Format-WidgetTokenCount $snapshot.contextSize))}
    if($null-ne $snapshot.lastInput -or $null-ne $snapshot.lastOutput){
      $lines+=@('',('最近一次调用  输入 '+(Format-WidgetTokenCount $snapshot.lastInput)+' / 输出 '+(Format-WidgetTokenCount $snapshot.lastOutput)))
      if($null-ne $snapshot.lastCacheRead -or $null-ne $snapshot.lastCacheCreation){
        $lines+=('缓存读取  '+(Format-WidgetTokenCount $snapshot.lastCacheRead)+' / 写入 '+(Format-WidgetTokenCount $snapshot.lastCacheCreation))
      }
    }
    return $lines -join ([Environment]::NewLine)
  }catch{
    return '尚无 Token 数据。请在「额度与 Token」中启用 CLI Token 采集，重新打开 agy 并开始或继续一次对话。'
  }
}
function Show-WidgetTokenUsage {
  $script:context.IsOpen=$false
  [Windows.MessageBox]::Show($script:window,(Get-WidgetTokenSummary $script:dataDir),'Antigravity CLI · Token 用量')|Out-Null
}
