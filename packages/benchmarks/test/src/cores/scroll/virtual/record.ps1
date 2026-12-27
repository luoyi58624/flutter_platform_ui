#requires -Version 7.2
# 在一次性 PowerShell 会话中运行。Runner 必须是离线构建、去掉 Show() 的 Windows Profile runner。
param(
    [Parameter(Mandatory)][string]$Runner,
    [Parameter(Mandatory)][string]$Output,
    [Parameter(Mandatory)][string]$Revision,
    [Parameter(Mandatory)][string]$Sdk,
    [ValidateSet('roundtrip','forward')][string]$Trace = 'roundtrip',
    [ValidateSet('1000','100000','1000000')][int[]]$Sizes = @(1000,100000,1000000),
    [int[]]$Rounds = (0..5),
    [string[]]$Scenes = @('flutterList','coreList','flutterGrid','coreGrid','flutterText','coreText',
                          'flutterFixed','coreFixed','flutterBox','coreBox',
                          'naturalGrid','masonry','recycler','typed')
)
$ErrorActionPreference = 'Stop'
$exe = (Resolve-Path -LiteralPath (Join-Path $Runner 'docs.exe')).ProviderPath
$Output = (Resolve-Path -LiteralPath $Output).ProviderPath
$env:VIRTUAL_TRACE = $Trace
if ($Trace -eq 'forward' -and !$PSBoundParameters.ContainsKey('Sizes')) { $Sizes = @(100000) }
$env:VIRTUAL_REV = $Revision
$env:VIRTUAL_SDK = $Sdk
$env:VIRTUAL_DEVICE = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name.Trim()

function Identity($number) {
    Get-CimInstance Win32_Process -Filter "ProcessId=$number" -Property ProcessId,CreationDate,ParentProcessId,CommandLine,ExecutablePath
}

# 只有预检通过的非输入桌面才能创建基准窗口；单场仍执行独立的 9.6 秒超时。
$helper = (Resolve-Path -LiteralPath "$PSScriptRoot/../../div/first_mount/desktop.ps1").ProviderPath
. $helper

function Invoke-Verified([string]$program, [string]$arguments, [string]$id, [string]$prefix) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $proc = $desktop.Start($program, $arguments)
    try {
        $start = $proc.StartTime
        $meta = Identity $proc.Id
        $meta | Select-Object ProcessId,CreationDate,ParentProcessId,CommandLine,ExecutablePath,@{n='Desktop';e={$desktop.Name}} |
            ConvertTo-Json | Set-Content -LiteralPath "$prefix.meta"
        if (!$proc.WaitForExit([math]::Max(1, 9600 - [int]$clock.ElapsedMilliseconds))) {
            $q = Identity $proc.Id
            if ($q -and $meta -and $q.CreationDate -eq $meta.CreationDate -and $q.CommandLine -ceq $meta.CommandLine -and
                $q.ParentProcessId -eq $PID -and $q.ExecutablePath -eq $program -and $q.CommandLine.Contains($id) -and
                $start -eq $proc.StartTime) {
                try { Stop-Process -InputObject $proc } catch { if (!$proc.HasExited) { throw } }
                $null = $proc.WaitForExit(1000)
            }
            throw "采样超时 $id，PID=$($proc.Id)，残留=$([bool](Identity $proc.Id))"
        }
        "$id pid=$($proc.Id) ms=$($clock.ElapsedMilliseconds) exit=$($proc.ExitCode)"
        if ($proc.ExitCode -ne 0) {
            if (Test-Path "$prefix.json.err") { Get-Content -LiteralPath "$prefix.json.err" -Tail 12 }
            throw "子进程运行失败 $id"
        }
    } finally { $proc.Dispose() }
}

$previous = $env:MOUNT_DESKTOP
$desktop = [MountDesktop]::new()
try {
    $probe = $desktop.Name
    $pwsh = (Resolve-Path "$PSHOME/pwsh.exe").ProviderPath
    Invoke-Verified $pwsh ('-NoLogo -NoProfile -NonInteractive -File "' + $helper + '" -Probe ' + $probe) $probe "$Output/$probe"
    $env:MOUNT_DESKTOP = $probe
    foreach ($round in $Rounds) {
        $env:VIRTUAL_ROUND = $round
        $order = $Scenes.Clone()
        if ($round % 2) { [array]::Reverse($order) }
        $counts = $Sizes.Clone()
        if ($round % 2) { [array]::Reverse($counts) }
        foreach ($n in $counts) {
            $env:VIRTUAL_N = $n
            foreach ($scene in $order) {
                if ($scene -cnotmatch '^[A-Za-z]+$') { throw '场景名无效' }
                $id = "v-$round-$n-$scene"
                $prefix = Join-Path $Output $id
                $env:VIRTUAL_SCENE = $scene
                $env:VIRTUAL_LOG = "$prefix.json"
                if ((Test-Path -LiteralPath $env:VIRTUAL_LOG) -or (Test-Path -LiteralPath "$prefix.meta")) {
                    throw "拒绝覆盖已有采样 $id"
                }
                Invoke-Verified $exe $id $id $prefix
                if (!(Test-Path -LiteralPath $env:VIRTUAL_LOG)) { throw "缺少采样 $id" }
            }
        }
    }
} finally {
    $env:MOUNT_DESKTOP = $previous
    $desktop.Dispose()
}
