#requires -Version 7.2
# 用法、基线构建、采样顺序和归档：style_engin/README.md。请在独立 pwsh 会话中运行。
# 两份已构建的隐藏窗口 runner 目录各含 docs.exe 和 revision.txt。只在临时目录写测量文件。
param(
    [Parameter(Mandatory)][string]$Left,
    [Parameter(Mandatory)][string]$Right,
    [Parameter(Mandatory)][string]$Output,
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9-]+$')][string]$Series,
    [string[]]$Cases = @('size_shared','color_shared','text_shared','list_vary'),
    [ValidateSet('batch','cold','manual')][string]$Mode = 'batch',
    [ValidateRange(1,1000)][int]$Count = 10,
    [ValidateRange(0,1000)][int]$From = 0,
    [ValidateRange(1,1000)][int]$Rounds = 50,
    [switch]$Semantics, [switch]$FontWarm,
    [long]$Affinity = 0,
    [ValidateRange(0,100)][int]$IdleBelow = 0
)
$ErrorActionPreference = 'Stop'
$Output = (Resolve-Path -LiteralPath $Output).ProviderPath
$Left = (Resolve-Path -LiteralPath $Left).ProviderPath
$Right = (Resolve-Path -LiteralPath $Right).ProviderPath
$log = Join-Path $Output "$Series.log"
$preflight = Join-Path $Output "$Series.preflight"
$started = $false

# 只读全机忙闲比例，不改变系统电源、进程优先级或其他任务的亲和性。
if (!('MountLoad' -as [type])) {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public sealed class MountLoad {
    [DllImport("kernel32.dll")]
    static extern bool GetSystemTimes(out ulong idle, out ulong kernel, out ulong user);
    ulong idle, ticks;
    public MountLoad(){ Read(); }
    public double Read(){
        ulong i,k,u;
        if (!GetSystemTimes(out i,out k,out u)) throw new InvalidOperationException("CPU read");
        double used = (k+u>ticks) ? 100.0 - 100.0*(i-idle)/(k+u-ticks) : 100.0;
        idle=i; ticks=k+u;
        return Math.Round(used,2);
    }
}
"@
}

# 只在一组开始前等负载下降。计时期间发生抢占或 GC 不删样，耗时不参与筛选。
function Wait-BeforePair($id) {
    if (!$IdleBelow) { return }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $meter = [MountLoad]::new()
    $quiet = 0
    $target = if ($script:started) { 1 } else { 6 }
    do {
        Start-Sleep -Milliseconds 650
        $cpu = $meter.Read()
        $active = @(Get-Process -Name flutter_tester -ErrorAction SilentlyContinue | Where-Object {
            try { $_.StartTime -gt (Get-Date).AddMinutes(-5) } catch { $false }
        }).Count
        "$id $($timer.ElapsedMilliseconds) $cpu $active" | Add-Content -LiteralPath $preflight
        if ($timer.ElapsedMilliseconds -gt 1200000) { throw "持续忙碌，在 $id 之前暂停" }
        if ($cpu -gt $IdleBelow -or $active) { $quiet = 0; $target = 6 } else { $quiet++ }
    } while ($quiet -lt $target)
    $script:started = $true
}

function Invoke-Sample($id, $binary) {
    $path = Join-Path $Output $id
    $exe = (Resolve-Path -LiteralPath (Join-Path $binary 'docs.exe')).ProviderPath
    $env:MOUNT_REV = Get-Content -LiteralPath (Join-Path $binary 'revision.txt') -First 1
    $env:PROBE_LOG = "$path.jsonl"
    if (!$env:MOUNT_REV -or (Test-Path -LiteralPath "$path.jsonl") -or (Test-Path -LiteralPath "$path.meta")) {
        throw "缺版本或重复样本 $id"
    }
    function Identity($number) {
        Get-CimInstance Win32_Process -Filter "ProcessId=$number" -Property ProcessId,Name,ParentProcessId,CreationDate,CommandLine,ExecutablePath
    }
    $null = Identity $PID
    $meter = [MountLoad]::new()
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $p = Start-Process -FilePath $exe -WorkingDirectory $binary -WindowStyle Hidden -PassThru -ArgumentList $id -RedirectStandardOutput "$path.out" -RedirectStandardError "$path.err"
    $start = $p.StartTime
    if ($Affinity) { $p.ProcessorAffinity = $Affinity }
    $meta = Identity $p.Id
    $meta | Select-Object ProcessId,CreationDate,ParentProcessId,Name,CommandLine,ExecutablePath |
        ConvertTo-Json -AsArray | Set-Content -LiteralPath "$path.meta"
    if (!$p.WaitForExit([math]::Max(1, 9500 - [int]$timer.ElapsedMilliseconds))) {
        $q = Identity $p.Id
        if ($meta -and $q -and $q.CreationDate -eq $meta.CreationDate -and $q.ParentProcessId -eq $PID -and
            $q.CommandLine -eq $meta.CommandLine -and $q.ExecutablePath -eq $exe -and
            $q.CommandLine.Contains($id) -and $start -eq $p.StartTime) {
            Stop-Process -Id $p.Id -ErrorAction Stop
            $null = $p.WaitForExit(1200)
        }
        $still = Identity $p.Id
        throw "Timeout $id PID=$($p.Id) remaining=$([bool]$still)"
    }
    "$id pid=$($p.Id) code=$($p.ExitCode) ms=$($timer.ElapsedMilliseconds) cpu=$($meter.Read())" | Add-Content -LiteralPath $log
    if ($p.ExitCode -ne 0 -or !(Test-Path "$path.jsonl")) { throw "样本无效 $id" }
}

$cold = $Mode -eq 'cold'
$env:MOUNT_SEMANTICS = [int]$Semantics.IsPresent
$env:MOUNT_FONT = [int]$FontWarm.IsPresent
$env:MOUNT_N = if ($cold) { 1 } else { 100 }
$env:MOUNT_SETTLE = if ($cold) { 0 } else { 5 }
$env:MOUNT_ROUNDS = if ($cold) { 1 } else { $Rounds }
for ($i = $From; $i -lt ($From + $Count); $i++) {
    $env:MOUNT_PROCESS = $i
    $env:MOUNT_ORDER = if ($i % 2) { 'reverse' } else { 'normal' }
    $sides = if ($cold) { ('LRF','RFL','FLR','FRL','LFR','RLF')[$i % 6] } else { ('LR','RL','RL','LR')[$i % 4] }
    foreach ($case in $Cases) {
        if ($case -cnotmatch '^[a-zA-Z]+_(shared|equal|vary)$') { throw "场景名无效：$case" }
        $env:MOUNT_PAIR, $env:MOUNT_MODE = $case.Split('_')
        Wait-BeforePair "$case-$i"
        foreach ($side in $sides.ToCharArray()) {
            $env:MOUNT_BATCH = $Series + '_' + $side
            $env:MOUNT_ARMS = if ($cold) {
                if ($side -eq 'F') { 'flutter' } else { 'div' }
            } elseif ($Mode -eq 'manual') { 'div,resolved' } else { 'control,flutter,div' }
            $dir = if ($side -eq 'L') { $Left } else { $Right }
            Invoke-Sample ($env:MOUNT_BATCH + '_' + $case + '_' + $i) $dir
        }
    }
}
Write-Output "完成 $Series，场景 $($Cases.Count)，每场景 $Count 组"
