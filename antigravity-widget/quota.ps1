$quotaWindows = [ordered]@{
    'gemini-5h' = '5 小时'
    'gemini-weekly' = '1 周'
    '3p-5h' = '5 小时'
    '3p-weekly' = '1 周'
}

function Read-QuotaReport($json) {
    $report = ConvertFrom-Json -InputObject $json -ErrorAction Stop
    if ($report.status -ne 'SUCCESS' -or $report.command.name -ne 'usage' -or
        $report.command.data.groups -isnot [array]) { throw '额度报告格式异常' }
    $rows = @{}
    foreach ($group in $report.command.data.groups) {
        foreach ($bucket in $group.buckets) {
            if (!$bucket.id -or !$quotaWindows.Contains($bucket.id)) { continue }
            $fraction = $bucket.remaining_fraction
            if ($fraction -isnot [ValueType] -or $fraction -is [bool] -or
                $fraction -lt 0 -or $fraction -gt 1) { continue }
            $reset = [DateTimeOffset]::MinValue
            $hasReset = [DateTimeOffset]::TryParse([string]$bucket.reset_time, [ref]$reset)
            $rows[$bucket.id] = [pscustomobject]@{
                Percent = [Math]::Round(100 * [double]$fraction, 1)
                Reset = if ($hasReset) { $reset }
            }
        }
    }
    return $rows
}

function Get-QuotaRows($data, $prefix, $now) {
    foreach ($id in $quotaWindows.Keys) {
        if (!$id.StartsWith($prefix)) { continue }
        $item = $data[$id]
        $detail = '重置时间未知'
        if ($item.Reset) {
            $minutes = [Math]::Ceiling(($item.Reset - $now).TotalMinutes)
            $detail = if ($minutes -le 0) { '重置待确认' }
                elseif ($minutes -ge 1440) { '{0}天{1}小时后重置' -f [Math]::Floor($minutes / 1440), [Math]::Floor(($minutes % 1440) / 60) }
                else { '{0}小时{1}分后重置' -f [Math]::Floor($minutes / 60), ($minutes % 60) }
        }
        [pscustomobject]@{
            Window = $quotaWindows[$id]
            Amount = if ($null -ne $item) { '{0:0.#}%' -f $item.Percent } else { '—' }
            Percent = if ($item) { $item.Percent } else { 0 }
            Detail = if ($item) { $detail } else { '暂无数据' }
        }
    }
}
