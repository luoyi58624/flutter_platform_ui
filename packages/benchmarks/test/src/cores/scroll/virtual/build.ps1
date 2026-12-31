#requires -Version 7.2
# 从指定提交构建隔离的 Windows Profile 程序。只在全新目录里改窗口，当前工作区只读。
param(
    [Parameter(Mandatory)][string]$Work,
    [string]$Revision = 'HEAD',
    [switch]$Wheel
)
$ErrorActionPreference = 'Stop'
$repo = git -C $PSScriptRoot rev-parse --show-toplevel
$rev = git -C $repo rev-parse --verify --end-of-options "$Revision^{commit}"
if ($LASTEXITCODE) { throw '无法解析提交' }
$Work = (New-Item -ItemType Directory -Path $Work).FullName
$env:TEMP = $env:TMP = $Work
$base = Join-Path $Work 'base'
$target = 'packages/benchmarks/test/src/cores/scroll/virtual'
git -C $repo archive --format=zip --output="$Work/source.zip" $rev pubspec.lock docs/windows packages/core_widgets/lib packages/core_widgets/pubspec.yaml packages/benchmarks/pubspec.yaml "$target/profile.dart" "$target/fixture.dart" packages/benchmarks/test/src/cores/div/first_mount/mount_desktop.h
if ($LASTEXITCODE) { throw '导出失败' }
[IO.Compression.ZipFile]::ExtractToDirectory("$Work/source.zip", $base)
if ($Wheel) {
    # 对照旧内核时也使用同一份滚轮轨迹和计时入口，不要求历史提交包含新基准。
    $target = 'packages/benchmarks/test/src/cores/scroll/wheel'
    $null = New-Item -ItemType Directory -Path "$base/$target"
    Copy-Item -LiteralPath "$repo/$target/fixture.dart","$repo/$target/profile.dart" -Destination "$base/$target"
}
$null = New-Item -ItemType Directory -Path "$Work/raw","$base/docs/lib"
@'
name: scroll_baseline
publish_to: none
environment: {sdk: ^3.14.3}
workspace: [docs, packages/core_widgets, packages/benchmarks]
'@ | Set-Content -LiteralPath "$base/pubspec.yaml"
@'
name: docs
publish_to: none
resolution: workspace
environment: {sdk: ^3.14.3}
dependencies:
  flutter: {sdk: flutter}
  core_widgets: {path: ../packages/core_widgets}
'@ | Set-Content -LiteralPath "$base/docs/pubspec.yaml"
Copy-Item -LiteralPath "$base/packages/benchmarks/test/src/cores/div/first_mount/mount_desktop.h" -Destination "$base/docs/windows/runner"
foreach ($name in 'main.cpp','flutter_window.cpp') {
    $file = "$base/docs/windows/runner/$name"
    $src = [IO.File]::ReadAllText($file)
    $edit = $src.Replace('this->Show();','').Replace('1280, 720','800, 800')
    if ($src -eq $edit) { throw "请检查隔离副本的窗口设置：$file" }
    if ($name -eq 'main.cpp') {
        $marker = 'int show_command) {'
        if (!$edit.Contains($marker)) { throw '未找到 Windows 入口' }
        $edit = '#include "mount_desktop.h"' + [Environment]::NewLine + $edit.Replace($marker, $marker + ' if (!IsMountDesktop()) return 42;')
    }
    [IO.File]::WriteAllText($file, $edit)
}
Push-Location -LiteralPath "$base/docs"
try {
    $version = flutter --version --machine | ConvertFrom-Json
    flutter pub get --offline *> "$Work/pub.log"
    if ($LASTEXITCODE) { throw "依赖解析失败：$Work/pub.log" }
    flutter build windows --profile --no-pub --target "../$target/profile.dart" *> "$Work/build.log"
    if ($LASTEXITCODE) { throw "编译失败：$Work/build.log" }
} finally {
    Pop-Location
}
@{
    Runner = "$base/docs/build/windows/x64/runner/Profile"
    Output = "$Work/raw"
    Revision = $rev
    Sdk = "Flutter $($version.flutterVersion) $($version.frameworkRevision), Dart $($version.dartSdkVersion)"
}
