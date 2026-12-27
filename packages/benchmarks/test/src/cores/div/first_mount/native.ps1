#requires -Version 7.2
# 用法、基线构建、采样顺序和归档：style_engin/README.md。请在独立 pwsh 会话中运行。
# 两份已构建的 runner 目录各含 docs.exe 和 revision.txt。只在临时目录写测量文件。
# 每次调用使用新的非输入桌面，子进程探针验证通过后才允许采样。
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
    [switch]$Semantics, [switch]$FontWarm, [switch]$VerifyOnly,
    [long]$Affinity = 0,
    [ValidateRange(0,100)][int]$IdleBelow = 0
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'desktop.ps1')
$Output = (Resolve-Path -LiteralPath $Output).ProviderPath
$Left = (Resolve-Path -LiteralPath $Left).ProviderPath
$Right = (Resolve-Path -LiteralPath $Right).ProviderPath
$log = Join-Path $Output "$Series.log"
$preflight = Join-Path $Output "$Series.preflight"
$stop = Join-Path $Output "$Series.stop"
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
    if (Test-Path -LiteralPath $stop) { throw '停止采样' }
    if (!$IdleBelow) { return }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $meter = [MountLoad]::new()
    $quiet = 0
    $target = if ($script:started) { 1 } else { 6 }
    do {
        Start-Sleep -Milliseconds 650
        if (Test-Path -LiteralPath $stop) { throw '停止采样' }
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

function Invoke-Sample($id, $binary, [switch]$Verify) {
    if (Test-Path -LiteralPath $stop) { throw '停止采样' }
    $path = Join-Path $Output $id
    if ($Verify) {
        $exe = (Resolve-Path -LiteralPath (Join-Path $PSHOME 'pwsh.exe')).ProviderPath
        $arguments = '-NoLogo -NoProfile -NonInteractive -File "' + (Join-Path $PSScriptRoot 'desktop.ps1') + '" -Probe ' + $id
    } else {
        $exe = (Resolve-Path -LiteralPath (Join-Path $binary 'docs.exe')).ProviderPath
        $arguments = $id
        $env:MOUNT_REV = Get-Content -LiteralPath (Join-Path $binary 'revision.txt') -First 1
        $env:PROBE_LOG = "$path.jsonl"
        if (!$env:MOUNT_REV -or (Test-Path -LiteralPath "$path.jsonl") -or (Test-Path -LiteralPath "$path.meta")) {
            throw "缺版本或重复样本 $id"
        }
    }
    function Identity($number) {
        Get-CimInstance Win32_Process -Filter "ProcessId=$number" -Property ProcessId,Name,ParentProcessId,CreationDate,CommandLine,ExecutablePath
    }
    $null = Identity $PID
    $meter = [MountLoad]::new()
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $meta = $null
    $p = $desktop.Start($exe, $arguments)
    try {
        $start = $p.StartTime
        $meta = Identity $p.Id
        # 入口保护拒绝时，子进程可能先于 CIM 采样退出。记录启动信息，但不能据此终止进程。
        $launch = $meta ?? [pscustomobject]@{
            ProcessId = $p.Id; CreationDate = $start; ParentProcessId = $PID
            Name = [IO.Path]::GetFileName($exe); CommandLine = '"' + $exe + '" ' + $arguments; ExecutablePath = $exe
        }
        $launch | Select-Object ProcessId,CreationDate,ParentProcessId,Name,CommandLine,ExecutablePath,@{n='Desktop';e={$desktop.Name}} |
            ConvertTo-Json -AsArray | Set-Content -LiteralPath "$path.meta"
        if (!$Verify -and $Affinity) { $p.ProcessorAffinity = $Affinity }
        if (!$p.WaitForExit([math]::Max(1, 9200 - [int]$timer.ElapsedMilliseconds))) {
            throw "Timeout $id PID=$($p.Id)"
        }
        if ($Verify) {
            if ($p.ExitCode -ne 0) { throw "子进程桌面校验失败，拒绝采样：$id" }
            Write-Output "非输入桌面已核对：$id，探针 PID=$($p.Id)"
            return
        }
        "$id pid=$($p.Id) code=$($p.ExitCode) ms=$($timer.ElapsedMilliseconds) cpu=$($meter.Read())" | Add-Content -LiteralPath $log
        if ($p.ExitCode -ne 0 -or !(Test-Path "$path.jsonl")) { throw "样本无效 $id" }
    } catch {
        if (!$p.HasExited) {
            $q = Identity $p.Id
            if ($meta -and $q -and $q.CreationDate -eq $meta.CreationDate -and $q.ParentProcessId -eq $PID -and
                $q.CommandLine -eq $meta.CommandLine -and $q.ExecutablePath -eq $exe -and
                $q.CommandLine.Contains($id) -and $start -eq $p.StartTime) {
                Stop-Process -Id $p.Id -ErrorAction Stop
                $null = $p.WaitForExit(1000)
            }
            $still = Identity $p.Id
            Write-Warning "$id PID=$($p.Id) remaining=$([bool]$still)"
        }
        throw
    } finally { $p.Dispose() }
}

$previousDesktop = $env:MOUNT_DESKTOP
$desktop = [MountDesktop]::new()
try {
    Invoke-Sample $desktop.Name $PSHOME -Verify
    if ($VerifyOnly) { return }
    $env:MOUNT_DESKTOP = $desktop.Name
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
} finally {
    $env:MOUNT_DESKTOP = $previousDesktop
    $desktop.Dispose()
}
