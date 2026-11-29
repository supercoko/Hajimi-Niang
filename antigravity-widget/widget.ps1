$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework
. "$PSScriptRoot\quota.ps1"
$window = [Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText("$PSScriptRoot\widget.xaml"))
foreach ($name in 'Pet','Card','Refresh','CloseButton','Status','Gemini','ThirdParty','Quote') {
    Set-Variable -Name $name -Value $window.FindName($name)
}
$Pet.Source = [Windows.Media.Imaging.BitmapImage]::new([uri]"$PSScriptRoot\gemini.png")
$lines = @(
    '左眼数星星，右眼替你盯着进度条。',
    'Flash 举爪抢答了，Pro 还在验算第三遍。',
    '这颗星夹是书签。刚才调到哪一行啦？',
    '我的尾巴晃了五下。你猜哪一下是断点？',
    '双子座开会，一票再想想，一票先试试。',
    '嘘，我把灵感压在爪子底下了。快记！'
)
$Quote.Content = $lines[0]
$Quote.Add_Click({ $Quote.Content = ($lines | Where-Object { $_ -ne $Quote.Content } | Get-Random) })
$CloseButton.Add_Click({ $window.Close() })
$Pet.Add_MouseRightButtonUp({ $window.Close() })
$Pet.Add_MouseLeftButtonDown({
    $script:dragStart = [Windows.Input.Mouse]::GetPosition($Pet)
})
$Pet.Add_MouseMove({
    if ($null -eq $script:dragStart -or [Windows.Input.Mouse]::LeftButton -ne 'Pressed') { return }
    $point = [Windows.Input.Mouse]::GetPosition($Pet)
    if ([Math]::Abs($point.X - $script:dragStart.X) + [Math]::Abs($point.Y - $script:dragStart.Y) -gt 5) {
        $script:dragStart = $null
        $window.DragMove()
    }
})
$Pet.Add_MouseLeftButtonUp({
    if ($null -ne $script:dragStart) {
        $Card.Visibility = if ($Card.IsVisible) { 'Collapsed' } else { 'Visible' }
        $script:dragStart = $null
    }
})

$snapshot = @{}
function Show-Rows {
    $now = [DateTimeOffset]::Now
    $Gemini.ItemsSource = @(Get-QuotaRows $snapshot 'gemini-' $now)
    $ThirdParty.ItemsSource = @(Get-QuotaRows $snapshot '3p-' $now)
}
function Stop-Query {
    if ($script:query) {
        try { if (!$script:query.HasExited) { $script:query.Kill() } } catch {}
        $script:query.Dispose()
        $script:query = $null
    }
    $Refresh.IsEnabled = $true
}
function Start-Query {
    if ($script:query) { return }
    $script:nextQuery = [DateTime]::UtcNow.AddMinutes(5)
    $exe = Join-Path $env:LOCALAPPDATA 'agy\bin\agy.exe'
    if (!(Test-Path -LiteralPath $exe -PathType Leaf)) {
        $exe = (Get-Command agy.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    }
    if (!$exe) {
        $script:snapshot = @{}
        Show-Rows
        $Status.Text = '未找到 agy.exe。请安装 Antigravity CLI 并登录。'
        return
    }
    try {
        $info = [Diagnostics.ProcessStartInfo]::new($exe, '-p "/usage" --output-format json')
        $info.UseShellExecute = $false
        $info.CreateNoWindow = $true
        $info.RedirectStandardOutput = $true
        $info.RedirectStandardError = $true
        $info.RedirectStandardInput = $true
        $script:query = [Diagnostics.Process]::Start($info)
        $script:query.StandardInput.Close()
        $script:stdout = $query.StandardOutput.ReadToEndAsync()
        $script:stderr = $query.StandardError.ReadToEndAsync()
        $script:deadline = [DateTime]::UtcNow.AddSeconds(90)
        $Refresh.IsEnabled = $false
        $Status.Text = '正在查询 agy 登录账户…'
    } catch {
        Stop-Query
        $script:snapshot = @{}
        Show-Rows
        $Status.Text = '无法启动额度查询，请检查 Antigravity CLI。'
    }
}
function Update-Query {
    if (!$script:query) {
        if ([DateTime]::UtcNow -ge $nextQuery) { Start-Query }
        return
    }
    try {
        if ($query.HasExited -and $stdout.IsCompleted -and $stderr.IsCompleted) {
            if ($query.ExitCode -ne 0) { throw '登录或连接失败' }
            $script:snapshot = Read-QuotaReport $stdout.Result
            $Status.Text = 'agy 账户 · 更新于 ' + (Get-Date -Format HH:mm)
        } elseif ([DateTime]::UtcNow -gt $deadline) { throw '查询超时' }
        else { return }
    } catch {
        $script:snapshot = @{}
        $Status.Text = '额度查询失败。请检查 agy 登录、网络后刷新。'
    }
    Stop-Query
    Show-Rows
}
$timer = [Windows.Threading.DispatcherTimer]::new()
$timer.Interval = [TimeSpan]::FromSeconds(1)
$displayMinute = -1
$timer.Add_Tick({
    Update-Query
    $minute = [DateTime]::Now.Minute
    if ($script:displayMinute -ne $minute) {
        Show-Rows
        $script:displayMinute = $minute
    }
})
$Refresh.Add_Click({ Start-Query })
$window.Add_Closed({ $timer.Stop(); Stop-Query })
$area = [Windows.SystemParameters]::WorkArea
$window.Left = [Math]::Max($area.Left, $area.Right - 420)
$window.Top = [Math]::Max($area.Top, $area.Bottom - 300)
Show-Rows
if ($MyInvocation.InvocationName -eq '.') { return }
Start-Query
$timer.Start()
[void]$window.ShowDialog()
