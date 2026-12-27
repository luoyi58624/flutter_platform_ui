#requires -Version 7.2
# 在一次性 PowerShell 会话中运行。Runner 必须是离线构建、去掉 Show() 的 Windows Profile runner。
param(
    [Parameter(Mandatory)][string]$Runner,
    [Parameter(Mandatory)][string]$Output,
    [Parameter(Mandatory)][string]$Revision,
    [Parameter(Mandatory)][string]$Sdk,
    [ValidateSet('1000','100000','1000000')][int[]]$Sizes = @(1000,100000,1000000),
    [int[]]$Rounds = (0..5),
    [string[]]$Scenes = @('flutterList','coreList','flutterGrid','coreGrid','flutterText','coreText',
                          'naturalGrid','masonry','recycler','typed')
)
$ErrorActionPreference = 'Stop'
$exe = (Resolve-Path -LiteralPath (Join-Path $Runner 'docs.exe')).ProviderPath
$Output = (Resolve-Path -LiteralPath $Output).ProviderPath
$env:VIRTUAL_REV = $Revision
$env:VIRTUAL_SDK = $Sdk
$env:VIRTUAL_DEVICE = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name.Trim()

function Identity($number) {
    Get-CimInstance Win32_Process -Filter "ProcessId=$number" -Property ProcessId,CreationDate,ParentProcessId,CommandLine,ExecutablePath
}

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
            $clock = [Diagnostics.Stopwatch]::StartNew()
            $proc = Start-Process -FilePath $exe -WorkingDirectory $Runner -ArgumentList $id -PassThru -WindowStyle Hidden -RedirectStandardError "$prefix.err" -RedirectStandardOutput "$prefix.out"
            $start = $proc.StartTime
            $meta = Identity $proc.Id
            $meta | Select-Object ProcessId,CreationDate,ParentProcessId,CommandLine,ExecutablePath |
                ConvertTo-Json | Set-Content -LiteralPath "$prefix.meta"
            if (!$proc.WaitForExit([math]::Max(1, 9600 - [int]$clock.ElapsedMilliseconds))) {
                $q = Identity $proc.Id
                if ($q -and $meta -and $q.CreationDate -eq $meta.CreationDate -and $q.CommandLine -ceq $meta.CommandLine -and
                    $q.ParentProcessId -eq $PID -and $q.ExecutablePath -eq $exe -and $q.CommandLine.Contains($id) -and
                    $start -eq $proc.StartTime) {
                    try { Stop-Process -InputObject $proc } catch { if (!$proc.HasExited) { throw } }
                    $null = $proc.WaitForExit(1000)
                }
                throw "采样超时 $id，PID=$($proc.Id)，残留=$([bool](Identity $proc.Id))"
            }
            "$id pid=$($proc.Id) ms=$($clock.ElapsedMilliseconds) exit=$($proc.ExitCode)"
            if ($proc.ExitCode -ne 0 -or !(Test-Path -LiteralPath $env:VIRTUAL_LOG)) {
                Get-Content -LiteralPath "$prefix.err" -Tail 12
                throw "采样失败 $id"
            }
        }
    }
}
