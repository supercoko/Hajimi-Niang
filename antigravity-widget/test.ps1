$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\widget.ps1"

function Assert($ok, $message) {
    if (!$ok) { throw $message }
}
$sample = '{"status":"SUCCESS","command":{"name":"usage","data":{"groups":[{"name":"Claude and GPT models","buckets":[{"id":"3p-weekly","remaining_fraction":0.37},{"id":"3p-5h","remaining_fraction":0.83}]},{"name":"Gemini Models","buckets":[{"id":"gemini-weekly","remaining_fraction":0.5},{"id":"gemini-5h","remaining_fraction":0,"reset_time":"2026-11-30T00:00:00Z"}]}]}}}'
$snapshot = Read-QuotaReport $sample
Show-Rows
Assert ($Gemini.ItemsSource[0].Amount -eq '0%' -and $Gemini.ItemsSource[1].Amount -eq '50%') 'Gemini window mapping'
Assert ($ThirdParty.ItemsSource[0].Amount -eq '83%' -and $ThirdParty.ItemsSource[1].Amount -eq '37%') 'Third-party window mapping'
$rows = @(Get-QuotaRows $snapshot 'gemini-' ([DateTimeOffset]'2026-11-29T22:05:00Z'))
Assert ($rows[0].Detail -eq '1小时55分后重置') 'Reset countdown'
$snapshot = Read-QuotaReport ($sample.Replace('"remaining_fraction":0.5','"remaining_fraction":null').Replace('"3p-5h"','"gemini-argon-weekly"'))
Show-Rows
Assert ($Gemini.ItemsSource[1].Amount -eq '—' -and $ThirdParty.ItemsSource[0].Amount -eq '—') 'Absent or unrelated quota'
$rejected = $false
try { Read-QuotaReport '{"status":"ERROR"}' } catch { $rejected = $true }
Assert $rejected 'Error response'
$window.Content.Measure([Windows.Size]::new(1000,1000))
$window.Content.Arrange([Windows.Rect]::new($window.Content.DesiredSize))
$window.UpdateLayout()
Assert ($Pet.Source.PixelWidth -gt 0 -and $Card.ActualHeight -gt 0) 'WPF artwork and quota layout'
$previous = $Quote.Content
$Quote.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
Assert ($Quote.Content -ne $previous) 'Quote interaction'
# Exercise the same asynchronous process path as the refresh button, without a login.
$tempRoot = Join-Path ([IO.Path]::GetTempPath()) ('gemini-widget-' + [guid]::NewGuid())
$originalLocal = $env:LOCALAPPDATA
$originalPath = $env:PATH
try {
    $bin = [IO.Directory]::CreateDirectory((Join-Path $tempRoot 'agy\bin')).FullName
    $env:LOCALAPPDATA = $tempRoot
    $env:PATH = ''
    Start-Query
    Assert ($Status.Text -match '未找到' -and $Gemini.ItemsSource[0].Amount -eq '—') 'CLI unavailable'
    $exe = Join-Path $bin 'agy.exe'
    $fixture = Join-Path $bin 'sample.json'
    [IO.File]::WriteAllText($fixture, $sample)
    Add-Type -OutputAssembly $exe -OutputType ConsoleApplication -TypeDefinition @'
using System;
using System.IO;
public class QuotaFixture {
    public static int Main(string[] args) {
        if (string.Join(" ", args) != "-p /usage --output-format json") return 2;
        Console.Write(File.ReadAllText(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "sample.json")));
        return 0;
    }
}
'@
    foreach ($valid in $true, $false) {
        if (!$valid) { [IO.File]::WriteAllText($fixture, '{}') }
        Start-Query
        $limit = [DateTime]::UtcNow.AddSeconds(5)
        while ($query -and [DateTime]::UtcNow -lt $limit) {
            Start-Sleep -Milliseconds 20
            Update-Query
        }
        Assert (!$query -and $Refresh.IsEnabled) 'Process cleanup'
        if ($valid) { Assert ($ThirdParty.ItemsSource[0].Amount -eq '83%') 'Live subprocess output' }
        else { Assert ($Status.Text -match '失败' -and $ThirdParty.ItemsSource[0].Amount -eq '—') 'Failure clears previous quota' }
    }
} finally {
    Stop-Query
    $env:LOCALAPPDATA = $originalLocal
    $env:PATH = $originalPath
    foreach ($file in @($fixture,$exe)) {
        if ($file -and [IO.File]::Exists($file)) { [IO.File]::Delete($file) }
    }
    foreach ($dir in @($bin,(Join-Path $tempRoot 'agy'),$tempRoot)) {
        if ($dir -and [IO.Directory]::Exists($dir)) { [IO.Directory]::Delete($dir) }
    }
}
$window.Close()
'PASS: four quota windows, missing data, countdown, error report, WPF layout and character quote.'
