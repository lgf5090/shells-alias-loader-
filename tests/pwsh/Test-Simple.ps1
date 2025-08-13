# PowerShell简化测试

$TestDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RootDir = Resolve-Path (Join-Path $TestDir '../..')
$SrcDir = Join-Path $RootDir 'src'
$TmpDir = Join-Path $RootDir 'tmp'

# 确保tmp目录存在
if (-not (Test-Path $TmpDir)) {
    New-Item -ItemType Directory -Path $TmpDir -Force | Out-Null
}

# 导入脚本
. (Join-Path $SrcDir 'LoadAlias.ps1')

Write-Host "=== PowerShell别名加载器测试 ==="
Write-Host

# 测试1: 基本功能
Write-Host "--- 测试1: 基本功能 ---"
Set-Content -Path (Join-Path $TmpDir 'test_basic.alias') -Value 'test_basic="echo basic works"'
Import-AliasFile -FilePath (Join-Path $TmpDir 'test_basic.alias') -Silent $true
$result = test_basic
if ($result -eq 'basic works') {
    Write-Host "✓ 基本别名功能正常"
} else {
    Write-Host "✗ 基本别名功能失败: 期望 'basic works', 实际 '$result'"
}
Write-Host

# 测试2: 优先级测试
Write-Host "--- 测试2: 优先级测试 ---"
$priorityContent = @'
test_priority="base command"
test_priority_UNIX="unix command"
test_priority_POWERSHELL="powershell command"
'@
Set-Content -Path (Join-Path $TmpDir 'test_priority.alias') -Value $priorityContent

Import-AliasFile -FilePath (Join-Path $TmpDir 'test_priority.alias') -Silent $true
$result = test_priority
if ($result -eq 'powershell command') {
    Write-Host "✓ PowerShell优先级正确 (POWERSHELL > UNIX > base)"
} else {
    Write-Host "✗ 优先级错误: 期望 'powershell command', 实际 '$result'"
}
Write-Host

# 测试3: 平台检测
Write-Host "--- 测试3: 平台检测 ---"
$platform = Detect-Platform
Write-Host "检测到平台: $platform"
if (-not [string]::IsNullOrEmpty($platform)) {
    Write-Host "✓ 平台检测正常"
} else {
    Write-Host "✗ 平台检测失败"
}
Write-Host

# 测试4: 变量展开
Write-Host "--- 测试4: 变量展开 ---"
Set-Content -Path (Join-Path $TmpDir 'test_var.alias') -Value 'test_var="echo $HOME"'
Import-AliasFile -FilePath (Join-Path $TmpDir 'test_var.alias') -Silent $true
$result = test_var
if ($result -like "*$HOME*") {
    Write-Host "✓ 变量展开正常"
} else {
    Write-Host "✗ 变量展开失败: $result"
}
Write-Host

# 测试5: 函数参数支持
Write-Host "--- 测试5: 函数参数支持 ---"
Set-Content -Path (Join-Path $TmpDir 'test_args.alias') -Value 'test_args="echo"'
Import-AliasFile -FilePath (Join-Path $TmpDir 'test_args.alias') -Silent $true
$result1 = test_args
$result2 = test_args "hello world"
if ($result1 -eq '' -and $result2 -eq 'hello world') {
    Write-Host "✓ 函数参数支持正常"
} else {
    Write-Host "✗ 函数参数支持失败: 无参数='$result1', 有参数='$result2'"
}
Write-Host

# 清理
Remove-Item -Path (Join-Path $TmpDir 'test_*.alias') -Force -ErrorAction SilentlyContinue

Write-Host "=== 测试完成 ==="