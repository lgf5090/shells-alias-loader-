# 完整的优先级测试用例

$TestDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RootDir = Resolve-Path (Join-Path $TestDir '../..')
$SrcDir = Join-Path $RootDir 'src'
$TmpDir = Join-Path $RootDir 'tmp'

# 确保tmp目录存在
if (-not (Test-Path $TmpDir)) {
    New-Item -ItemType Directory -Path $TmpDir -Force | Out-Null
}

# 导入被测试的脚本
. (Join-Path $SrcDir 'LoadAlias.ps1')

# 测试计数器
$Global:TESTS_RUN = 0
$Global:TESTS_PASSED = 0
$Global:TESTS_FAILED = 0

# 测试结果输出函数
function Test-Result {
    param(
        [string]$TestName,
        [string]$Expected,
        [string]$Actual
    )
    
    $Global:TESTS_RUN++
    
    if ($Expected -eq $Actual) {
        Write-Host "✓ PASS: $TestName"
        $Global:TESTS_PASSED++
    } else {
        Write-Host "✗ FAIL: $TestName"
        Write-Host "  Expected: '$Expected'"
        Write-Host "  Actual:   '$Actual'"
        $Global:TESTS_FAILED++
    }
}

Write-Host "=== 完整优先级测试 ==="
Write-Host

# 当前平台信息
$currentPlatform = Detect-Platform
Write-Host "当前平台: $currentPlatform"
Write-Host

# 创建完整的优先级测试文件，复刻.alias文件中的tst系列
$priorityTestContent = @'
# 完整优先级测试文件 - 复刻.alias中的tst系列
tst="echo no suffix alias"
tst_UNIX="echo UNIX suffix alias"
tst_WIN="echo Windows suffix alias"
tst_MAC="echo Mac suffix alias"
tst_LINUX="echo Linux suffix alias"
tst_WSL="echo Darwin suffix alias"
tst_CYGWIN="echo Cygwin suffix alias"
tst_MSYS="echo MSYS suffix alias"
tst_GITBASH="echo GITBASH suffix alias"
tst_BSD="echo BSD suffix alias"
tst_BASH="echo BASH suffix alias"
tst_ZSH="echo ZSH suffix alias"
tst_FISH="echo FISH suffix alias"
tst_SH="echo SH suffix alias"
tst_TCSH="echo TCSH suffix alias"
tst_CSH="echo CSH suffix alias"
tst_KSH="echo KSH suffix alias"
tst_PWSH="echo PowerShell suffix alias"
tst_NUX="echo NuShell suffix alias"
'@

$testFile = Join-Path $TmpDir 'test_complete_priority.alias'
Set-Content -Path $testFile -Value $priorityTestContent

# 清理可能存在的函数
if (Get-Command tst -ErrorAction SilentlyContinue) {
    Remove-Item Function:\tst -ErrorAction SilentlyContinue
}

Write-Host "--- 测试1: PowerShell应优先选择_PWSH后缀 ---"
Import-AliasFile -FilePath $testFile -Silent $true

if (Get-Command tst -ErrorAction SilentlyContinue) {
    $result = tst
    Test-Result "PowerShell优先级 (_PWSH应优先)" "echo PowerShell suffix alias" $result
} else {
    Write-Host "✗ FAIL: tst函数未创建"
    $Global:TESTS_RUN++
    $Global:TESTS_FAILED++
}

Write-Host

# 测试2: 没有_PWSH时的平台特定优先级
Write-Host "--- 测试2: 没有_PWSH时的平台优先级 ---"

$noPwshContent = @'
# 没有_PWSH的测试
test_platform="base command"
test_platform_UNIX="unix command"
test_platform_LINUX="linux command"
test_platform_MACOS="macos command"
test_platform_WINDOWS="windows command"
test_platform_WSL="wsl command"
'@

$noPwshFile = Join-Path $TmpDir 'test_no_pwsh.alias'
Set-Content -Path $noPwshFile -Value $noPwshContent

# 清理可能存在的函数
if (Get-Command test_platform -ErrorAction SilentlyContinue) {
    Remove-Item Function:\test_platform -ErrorAction SilentlyContinue
}

Import-AliasFile -FilePath $noPwshFile -Silent $true

if (Get-Command test_platform -ErrorAction SilentlyContinue) {
    $result = test_platform
    
    # 根据当前平台确定期望结果
    $expected = switch ($currentPlatform) {
        'wsl' { "wsl command" }
        'linux' { "linux command" }
        'macos' { "macos command" }
        'windows' { "windows command" }
        default {
            # 如果是UNIX兼容平台，选择UNIX
            if ($currentPlatform -in @('unix', 'bsd')) {
                "unix command"
            } else {
                "base command"
            }
        }
    }
    
    Test-Result "平台特定优先级 ($currentPlatform)" $expected $result
} else {
    Write-Host "✗ FAIL: test_platform函数未创建"
    $Global:TESTS_RUN++
    $Global:TESTS_FAILED++
}

Write-Host

# 测试3: 只有基础别名时
Write-Host "--- 测试3: 只有基础别名 ---"

$baseOnlyContent = @'
# 只有基础别名
test_base="base only command"
'@

$baseOnlyFile = Join-Path $TmpDir 'test_base_only.alias'
Set-Content -Path $baseOnlyFile -Value $baseOnlyContent

# 清理可能存在的函数
if (Get-Command test_base -ErrorAction SilentlyContinue) {
    Remove-Item Function:\test_base -ErrorAction SilentlyContinue
}

Import-AliasFile -FilePath $baseOnlyFile -Silent $true

if (Get-Command test_base -ErrorAction SilentlyContinue) {
    $result = test_base
    Test-Result "基础别名" "base only command" $result
} else {
    Write-Host "✗ FAIL: test_base函数未创建"
    $Global:TESTS_RUN++
    $Global:TESTS_FAILED++
}

Write-Host

# 测试4: 其他Shell后缀应被忽略
Write-Host "--- 测试4: 其他Shell后缀应被忽略 ---"

$otherShellContent = @'
# 其他Shell特定别名测试
test_other_shell="base command"
test_other_shell_BASH="bash command"
test_other_shell_ZSH="zsh command"
test_other_shell_FISH="fish command"
test_other_shell_UNIX="unix command"
'@

$otherShellFile = Join-Path $TmpDir 'test_other_shell.alias'
Set-Content -Path $otherShellFile -Value $otherShellContent

# 清理可能存在的函数
if (Get-Command test_other_shell -ErrorAction SilentlyContinue) {
    Remove-Item Function:\test_other_shell -ErrorAction SilentlyContinue
}

Import-AliasFile -FilePath $otherShellFile -Silent $true

if (Get-Command test_other_shell -ErrorAction SilentlyContinue) {
    $result = test_other_shell
    
    # 在PowerShell中，应该跳过BASH/ZSH/FISH，根据平台选择UNIX或base
    $expected = if ($currentPlatform -in @('linux', 'macos', 'wsl', 'unix', 'bsd')) {
        "unix command"
    } else {
        "base command"
    }
    
    Test-Result "其他Shell后缀被忽略" $expected $result
} else {
    Write-Host "✗ FAIL: test_other_shell函数未创建"
    $Global:TESTS_RUN++
    $Global:TESTS_FAILED++
}

Write-Host

# 测试5: 混合优先级场景
Write-Host "--- 测试5: 混合优先级场景 ---"

$mixedContent = @'
# 混合优先级测试
scenario1="base"
scenario1_UNIX="unix"
scenario1_PWSH="powershell"

scenario2="base"
scenario2_LINUX="linux"
scenario2_WSL="wsl"
scenario2_PWSH="powershell"

scenario3="base"
scenario3_BASH="bash"
scenario3_UNIX="unix"
'@

$mixedFile = Join-Path $TmpDir 'test_mixed.alias'
Set-Content -Path $mixedFile -Value $mixedContent

# 清理可能存在的函数
$functionsToClean = @('scenario1', 'scenario2', 'scenario3')
foreach ($func in $functionsToClean) {
    if (Get-Command $func -ErrorAction SilentlyContinue) {
        Remove-Item "Function:\$func" -ErrorAction SilentlyContinue
    }
}

Import-AliasFile -FilePath $mixedFile -Silent $true

# Scenario 1: PWSH应该总是最优先
if (Get-Command scenario1 -ErrorAction SilentlyContinue) {
    $result = scenario1
    Test-Result "场景1: PWSH > UNIX > base" "powershell" $result
}

# Scenario 2: PWSH应该优先于所有平台特定
if (Get-Command scenario2 -ErrorAction SilentlyContinue) {
    $result = scenario2
    Test-Result "场景2: PWSH > WSL/LINUX > base" "powershell" $result
}

# Scenario 3: 跳过BASH，根据平台选择UNIX或base
if (Get-Command scenario3 -ErrorAction SilentlyContinue) {
    $result = scenario3
    $expected = if ($currentPlatform -in @('linux', 'macos', 'wsl', 'unix', 'bsd')) {
        "unix"
    } else {
        "base"
    }
    Test-Result "场景3: 跳过BASH选择UNIX或base" $expected $result
}

Write-Host

# 清理测试文件
Remove-Item -Path (Join-Path $TmpDir 'test_*.alias') -Force -ErrorAction SilentlyContinue

# 输出测试结果
Write-Host "=== 测试结果汇总 ==="
Write-Host "总测试数: $Global:TESTS_RUN"
Write-Host "通过: $Global:TESTS_PASSED"
Write-Host "失败: $Global:TESTS_FAILED"

if ($Global:TESTS_FAILED -eq 0) {
    Write-Host "✓ 所有优先级测试通过"
    exit 0
} else {
    Write-Host "✗ 有 $Global:TESTS_FAILED 个测试失败"
    exit 1
}