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
  $config=@{appDir=$fixtureApp;dataDir=$fixtureData;version='2.0.0'}
  [IO.File]::WriteAllText((Join-Path $fixtureApp 'installation.json'),($config|ConvertTo-Json))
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
  Assert ($script:ui.ThirdShortLeft.Text-eq '87%' -and $script:ui.ThirdWeekLeft.Text-eq '—') 'Third-party and missing weekly quota'

  $root=$script:window.FindName('AnimationStage')
  $root.Measure([Windows.Size]::new(600,600));$root.Arrange([Windows.Rect]::new(0,0,600,600))
  $girl=$script:ui.Girl
  $before=$girl.TranslatePoint([Windows.Point]::new(0,0),$root)
  $initial=$root.DesiredSize
  Open-WidgetBubble 'quota'
  $root.UpdateLayout()
  $after=$girl.TranslatePoint([Windows.Point]::new(0,0),$root)
  Assert ($before-eq $after -and $initial-eq $root.DesiredSize) 'Opening bubble must not move or resize the character'
  Hide-Quota
  Assert ($before-eq $girl.TranslatePoint([Windows.Point]::new(0,0),$root)) 'Closing bubble must not move the character'
  Animate-Press $true
  Assert ($script:ui.PressScale.HasAnimatedProperties) 'Click uses the original WPF animation'
  Animate-Press $false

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
  'PASS: quota rows, missing and zero values, 140% defaults, stable character anchor, press animation and WAV assets.'
} finally {
  foreach($timer in @($script:sceneTimer,$script:closeTimer,$script:resetPhaseTimer)){if($timer){$timer.Stop()}}
  if($script:window){$script:window.Close()}
  if(([IO.Path]::GetDirectoryName($fixture) -eq [IO.Path]::GetTempPath().TrimEnd('\')) -and
     ([IO.Path]::GetFileName($fixture) -like 'gemini-widget-test-*')){
    Remove-Item -LiteralPath $fixture -Recurse -Force
  }
}
