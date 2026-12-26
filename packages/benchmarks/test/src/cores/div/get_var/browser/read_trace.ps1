#requires -Version 7.0
# 仅读取本地 Chrome JSON Trace 和 --dump-dom 输出。结果按进程、线程与标记区间对应。
param(
    [Parameter(Mandatory)][string]$TracePath,
    [Parameter(Mandatory)][string]$DomPath
)
$ErrorActionPreference = 'Stop'
$events = (Get-Content -LiteralPath $TracePath -Raw | ConvertFrom-Json -AsHashtable -Depth 100).traceEvents
$dom = Get-Content -LiteralPath $DomPath -Raw
$payload = [regex]::Match($dom, '(?s)<body>\s*(\[.+?\])\s*</body>')
if (!$payload.Success) { throw '未得到完整的 probe.html 结果，请检查页面断言。' }
$cases = $payload.Groups[1].Value | ConvertFrom-Json
if ($cases.Count -ne 12 -or ($cases.name | Sort-Object -Unique).Count -ne 12) { throw '场景缺失或重复。' }
if (!($events | Where-Object name -eq 'UpdateLayoutTree')) { throw '未采集 devtools.timeline。' }

foreach ($case in $cases) {
    $name = $case.name
    $starts = @($events | Where-Object name -eq "$($name):start")
    $ends = @($events | Where-Object name -eq "$($name):end")
    if ($starts.Count -ne 1 -or $ends.Count -ne 1) { throw "$name 标记缺失或重复。" }
    $a = $starts[0]
    $z = $ends[0]
    if ($a.pid -ne $z.pid -or $a.tid -ne $z.tid -or $a.ts -gt $z.ts) { throw "$name 事件边界错误。" }
    $window = @($events | Where-Object {
        $_.pid -eq $a.pid -and $_.tid -eq $a.tid -and $_.ts -ge $a.ts -and $_.ts -le $z.ts
    })
    $counts = @(foreach ($e in ($window | Where-Object name -eq 'UpdateLayoutTree' | Sort-Object ts)) {
        if ($e.ph -ne 'X' -or $null -eq $e.args.elementCount -or $e.ts + $e.dur -gt $z.ts) {
            throw "$name 遇到未支持的 trace 格式或不完整事件，不能按零次处理。"
        }
        $e.args.elementCount
    })
    [pscustomobject]@{
        name = $name
        changed = $case.changed
        observed = $case.observed
        value = $case.value
        resolve = $counts
        layoutOrPaint = @($window | Where-Object { $_.name -in 'Layout', 'Paint' }).Count
    }
}
