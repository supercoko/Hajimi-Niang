param([string]$TestRoot=$PSScriptRoot,[string]$PreviewDirectory)
$ErrorActionPreference='Stop'
$app=Split-Path $TestRoot -Parent
$fixture=Join-Path ([IO.Path]::GetTempPath()) ('gemini-widget-test-'+[Guid]::NewGuid())
$fixtureApp=[IO.Directory]::CreateDirectory((Join-Path $fixture 'app')).FullName
$fixtureData=[IO.Directory]::CreateDirectory((Join-Path $fixture 'state')).FullName
function Assert($Condition,[string]$Message){if(!$Condition){throw $Message}}
try {
  $paths=@('widget.ps1','widget.xaml','runtime','assets')
  foreach($item in $paths){Copy-Item -LiteralPath (Join-Path $app $item) -Destination $fixtureApp -Recurse}
  $config=@{appDir=$fixtureApp;dataDir=$fixtureData;version='2.1.0';nodePath='C:\Program Files\Node JS\node.exe'}
  [IO.File]::WriteAllText((Join-Path $fixtureApp 'installation.json'),($config|ConvertTo-Json))
  [IO.File]::WriteAllText((Join-Path $fixtureData 'settings.json'),'{"bubbleTapAdvance":false}')
  . (Join-Path $fixtureApp 'widget.ps1') -CheckOnly
  Assert ($script:scale-eq 1.4 -and $script:bubbleScale-eq 1.4 -and !$script:followHost) 'Default display and size'
  $windows=@(
    @{id='3p-5h';used=13;remaining=87}
    @{id='gemini-weekly';used=60;remaining=40}
    @{id='gemini-5h';used=100;remaining=0}
  )
  Write-WidgetSupervisorJson (Join-Path $fixtureData 'status.json') @{ok=$true;queryOk=$true;windows=$windows;observedAt=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()}
  Update-Quota
  Assert ($script:ui.ShortLeft.Text-eq '0%' -and $script:ui.WeekLeft.Text-eq '40%') 'Gemini quota'
  Assert ($script:ui.ThirdPartyQuota.Visibility-eq 'Collapsed' -and $script:bubbleTooltipText.Text-notmatch 'Claude') 'Third-party quota is hidden by default'
  Assert ($script:ui.ThirdShortLeft.Text-eq '87%' -and $script:ui.ThirdWeekLeft.Text-eq '—') 'Third-party and missing weekly quota'
  Initialize-WidgetUpdater
  Initialize-WidgetSettingsMenu
  $toggle=$script:settingsMenuUi.ThirdPartyQuota
  $toggle.IsChecked=$true
  $toggle.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.MenuItem]::ClickEvent))
  Assert ($script:ui.ThirdPartyQuota.Visibility-eq 'Visible' -and $script:bubbleTooltipText.Text-match 'Claude') 'Menu shows both third-party windows'
  $prefs=Read-WidgetUpdateJson (Join-Path $fixtureData 'settings.json')
  Assert ($prefs.showThirdPartyQuota-eq $true) 'Third-party quota preference is persisted'
  $toggle.IsChecked=$false
  $toggle.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.MenuItem]::ClickEvent))
  Assert ($script:ui.ThirdPartyQuota.Visibility-eq 'Collapsed' -and $script:bubbleTooltipText.Text-notmatch 'Claude') 'Menu hides the full third-party group again'

  $root=$script:window.FindName('AnimationStage')
  $root.Measure([Windows.Size]::new(600,600));$root.Arrange([Windows.Rect]::new(0,0,600,600))
  $girl=$script:ui.Girl
  $before=$girl.TranslatePoint([Windows.Point]::new(0,0),$root)
  $initial=$root.DesiredSize
  Click-Character
  Assert (!$script:collapsed -and $script:bubbleMode-eq 'quota') 'First character click displays quota'
  $root.UpdateLayout()
  $after=$girl.TranslatePoint([Windows.Point]::new(0,0),$root)
  Assert ($before-eq $after -and $initial-eq $root.DesiredSize) 'Opening bubble must not move or resize the character'
  Click-Character
  Assert (!$script:collapsed -and $script:bubbleMode-eq 'quote' -and $script:ui.QuoteText.Tag) 'Second character click displays a quote'
  Click-Character
  Assert $script:collapsed 'Third character click closes the bubble'
  Assert ($before-eq $girl.TranslatePoint([Windows.Point]::new(0,0),$root)) 'Closing bubble must not move the character'
  Animate-Press $true
  Assert ($script:ui.PressScale.HasAnimatedProperties) 'Click uses the original WPF animation'
  Animate-Press $false

  $cliFile=Join-Path $fixture '.gemini\antigravity-cli\settings.json'
  $cliConfig=@{appDir='C:\Gemini Niang\app';dataDir='C:\Gemini Niang\state';nodePath=$config.nodePath}
  Write-WidgetSupervisorJson $cliFile @{theme='fixture-theme'}
  Set-WidgetTokenCapture -Config $cliConfig -Enabled $true -ProfileDir $fixture
  $cli=Read-WidgetUpdateJson $cliFile
  Assert ($cli.theme-eq 'fixture-theme' -and $cli.statusLine.stack_with_default -and $cli.statusLine.command-match 'token-statusline.mjs') 'CLI capture preserves settings and the built-in status line'
  Set-WidgetTokenCapture -Config $cliConfig -Enabled $false -ProfileDir $fixture
  $cli=Read-WidgetUpdateJson $cliFile
  Assert ($cli.theme-eq 'fixture-theme' -and !$cli.statusLine) 'Disable removes only Gemini capture'
  Write-WidgetSupervisorJson $cliFile @{statusLine=@{command='custom command'}}
  $rejected=$false
  try{Set-WidgetTokenCapture -Config $cliConfig -Enabled $true -ProfileDir $fixture}catch{$rejected=$true}
  Assert ($rejected -and (Read-WidgetUpdateJson $cliFile).statusLine.command-eq 'custom command') 'Custom status line is preserved'
  Assert ((Get-WidgetTokenSummary $fixtureData)-match '尚无 Token 数据') 'Empty Token state'
  Write-WidgetSupervisorJson (Join-Path $fixtureData 'token-usage.json') @{at=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds();model='Fixture model';input=1300;output=0;lastInput=7;lastOutput=0}
  Assert ((Get-WidgetTokenSummary $fixtureData)-match '上下文输出  0' -and (Get-WidgetTokenSummary $fixtureData)-match 'Fixture model') 'Token query shows session and zero counts'

  foreach($sound in 'press.wav','release.wav'){
    $bytes=[IO.File]::ReadAllBytes((Join-Path $fixtureApp "assets\$sound"))
    Assert ($bytes.Length-gt 44 -and [Text.Encoding]::ASCII.GetString($bytes,0,4)-eq 'RIFF') 'Click and release WAV assets'
  }
  if($PreviewDirectory){
    $null=[IO.Directory]::CreateDirectory($PreviewDirectory)
    & powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File (Join-Path $fixtureApp 'widget.ps1') -Preview
    if($LASTEXITCODE-ne 0){throw 'Preview generation failed.'}
    Copy-Item -LiteralPath (Join-Path $fixtureApp 'preview.png') -Destination (Join-Path $PreviewDirectory 'gemini-widget.png')
  }
  'PASS: quota switch, click cycle, token settings and summary, stable character anchor, press animation and WAV assets.'
} finally {
  foreach($timer in @($script:sceneTimer,$script:closeTimer,$script:resetPhaseTimer)){if($timer){$timer.Stop()}}
  if($script:window){$script:window.Close()}
  if(([IO.Path]::GetDirectoryName($fixture) -eq [IO.Path]::GetTempPath().TrimEnd('\')) -and
     ([IO.Path]::GetFileName($fixture) -like 'gemini-widget-test-*')){
    Remove-Item -LiteralPath $fixture -Recurse -Force
  }
}
