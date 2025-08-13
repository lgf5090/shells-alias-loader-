# 平台检测测试

$TestDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RootDir = Resolve-Path (Join-Path $TestDir '../..')
$SrcDir = Join-Path $RootDir 'src'

# 导入被测试的脚本
. (Join-Path $SrcDir 'LoadAlias.ps1')

Write-Host "=== 平台检测测试 ==="
Write-Host

# 显示当前环境信息
Write-Host "--- 当前环境信息 ---"
Write-Host "OSTYPE: $($env:OSTYPE)"
Write-Host "OS: $($env:OS)"
Write-Host "WSL_DISTRO_NAME: $($env:WSL_DISTRO_NAME)"
Write-Host "WSLENV: $($env:WSLENV)"
Write-Host "MSYSTEM: $($env:MSYSTEM)"
Write-Host "PSVersionTable.Platform: $($PSVersionTable.Platform)"
if (Get-Variable IsWindows -ErrorAction SilentlyContinue) {
    Write-Host "IsWindows: $IsWindows"
}
if (Get-Variable IsLinux -ErrorAction SilentlyContinue) {
    Write-Host "IsLinux: $IsLinux"
}
if (Get-Variable IsMacOS -ErrorAction SilentlyContinue) {
    Write-Host "IsMacOS: $IsMacOS"
}
Write-Host

# 测试平台检测
Write-Host "--- 平台检测结果 ---"
$detectedPlatform = Detect-Platform
Write-Host "检测到的平台: $detectedPlatform"
Write-Host

# 验证平台检测的有效性
$validPlatforms = @('linux', 'macos', 'windows', 'wsl', 'cygwin', 'msys', 'gitbash', 'bsd', 'unix', 'win')
if ($detectedPlatform -in $validPlatforms) {
    Write-Host "✓ 平台检测结果有效"
} else {
    Write-Host "✗ 平台检测结果无效: $detectedPlatform"
}

# 测试缓存机制
Write-Host
Write-Host "--- 测试平台检测缓存 ---"
$platform1 = Detect-Platform
$platform2 = Detect-Platform
if ($platform1 -eq $platform2) {
    Write-Host "✓ 平台检测缓存工作正常"
} else {
    Write-Host "✗ 平台检测缓存失败: $platform1 vs $platform2"
}

Write-Host
Write-Host "=== 平台检测测试完成 ==="