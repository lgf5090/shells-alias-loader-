# 测试别名优先级规则的正确性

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

Write-Host "=== 测试别名优先级规则 ==="
Write-Host

# 根据文档要求的优先级规则：
# 特定SHELL(_POWERSHELL) > 特定平台(_WSL) > 
# 平台(_LINUX,_MACOS,_WINDOWS) > 通用平台(_UNIX) > 无后缀

Write-Host "--- 当前环境信息 ---"
$currentPlatform = Detect-Platform
Write-Host "Platform: $currentPlatform"
Write-Host

Write-Host "--- 测试优先级规则 ---"

# 创建测试别名文件，包含所有优先级的别名
$priorityContent = @'
# 优先级测试文件
test_cmd="base command"
test_cmd_UNIX="unix command"
test_cmd_LINUX="linux command"
test_cmd_MACOS="macos command"
test_cmd_WINDOWS="windows command"
test_cmd_WSL="wsl command"
test_cmd_POWERSHELL="powershell command"
'@

Set-Content -Path (Join-Path $TmpDir 'test_priority_complete.alias') -Value $priorityContent

# 清理之前的函数
if (Get-Command test_cmd -ErrorAction SilentlyContinue) {
    Remove-Item Function:\test_cmd -ErrorAction SilentlyContinue
}

# 加载测试文件
Import-AliasFile -FilePath (Join-Path $TmpDir 'test_priority_complete.alias') -Silent $true

# 检查当前环境下的优先级是否正确
if (Get-Command test_cmd -ErrorAction SilentlyContinue) {
    try {
        $actualResult = test_cmd
        
        # 根据当前环境确定期望结果
        $expectedResult = ""
        
        # 优先级顺序检查 - PowerShell总是最高优先级
        $expectedResult = "powershell command"
        
        Test-Result "优先级规则 (PowerShell on $currentPlatform)" $expectedResult $actualResult
    } catch {
        Write-Host "✗ FAIL: test_cmd execution failed: $($_.Exception.Message)"
        $Global:TESTS_RUN++
        $Global:TESTS_FAILED++
    }
} else {
    Write-Host "✗ FAIL: test_cmd function not created"
    $Global:TESTS_RUN++
    $Global:TESTS_FAILED++
}

Write-Host

# 测试特定场景
Write-Host "--- 测试特定优先级场景 ---"

# 场景1: 只有UNIX和base
$scenario1Content = @'
# 场景1: UNIX vs base
scenario1="base"
scenario1_UNIX="unix"
'@

Set-Content -Path (Join-Path $TmpDir 'test_scenario1.alias') -Value $scenario1Content

if (Get-Command scenario1 -ErrorAction SilentlyContinue) {
    Remove-Item Function:\scenario1 -ErrorAction SilentlyContinue
}
Import-AliasFile -FilePath (Join-Path $TmpDir 'test_scenario1.alias') -Silent $true

if (Get-Command scenario1 -ErrorAction SilentlyContinue) {
    $result = scenario1
    switch ($currentPlatform) {
        { $_ -in @('linux', 'macos', 'wsl', 'unix') } {
            Test-Result "场景1: UNIX vs base" "unix" $result
        }
        default {
            Test-Result "场景1: UNIX vs base" "base" $result
        }
    }
}

# 场景2: PowerShell特定 vs 平台特定
$scenario2Content = @'
# 场景2: PowerShell vs Platform
scenario2="base"
scenario2_LINUX="linux"
scenario2_POWERSHELL="powershell"
'@

Set-Content -Path (Join-Path $TmpDir 'test_scenario2.alias') -Value $scenario2Content

if (Get-Command scenario2 -ErrorAction SilentlyContinue) {
    Remove-Item Function:\scenario2 -ErrorAction SilentlyContinue
}
Import-AliasFile -FilePath (Join-Path $TmpDir 'test_scenario2.alias') -Silent $true

if (Get-Command scenario2 -ErrorAction SilentlyContinue) {
    $result = scenario2
    # PowerShell特定总是优先
    Test-Result "场景2: POWERSHELL vs LINUX" "powershell" $result
}

# 场景3: 特定平台 vs 通用平台
$scenario3Content = @'
# 场景3: Specific vs Generic Platform
scenario3="base"
scenario3_UNIX="unix"
scenario3_WSL="wsl"
'@

Set-Content -Path (Join-Path $TmpDir 'test_scenario3.alias') -Value $scenario3Content

if (Get-Command scenario3 -ErrorAction SilentlyContinue) {
    Remove-Item Function:\scenario3 -ErrorAction SilentlyContinue
}
Import-AliasFile -FilePath (Join-Path $TmpDir 'test_scenario3.alias') -Silent $true

if (Get-Command scenario3 -ErrorAction SilentlyContinue) {
    $result = scenario3
    if ($currentPlatform -eq 'wsl') {
        Test-Result "场景3: WSL vs UNIX" "wsl" $result
    } else {
        switch ($currentPlatform) {
            { $_ -in @('linux', 'macos', 'wsl', 'unix') } {
                Test-Result "场景3: WSL vs UNIX" "unix" $result
            }
            default {
                Test-Result "场景3: WSL vs UNIX" "base" $result
            }
        }
    }
}

# 场景4: Windows平台特定测试
$scenario4Content = @'
# 场景4: Windows Platform Specific
scenario4="base"
scenario4_UNIX="unix"
scenario4_WINDOWS="windows"
'@

Set-Content -Path (Join-Path $TmpDir 'test_scenario4.alias') -Value $scenario4Content

if (Get-Command scenario4 -ErrorAction SilentlyContinue) {
    Remove-Item Function:\scenario4 -ErrorAction SilentlyContinue
}
Import-AliasFile -FilePath (Join-Path $TmpDir 'test_scenario4.alias') -Silent $true

if (Get-Command scenario4 -ErrorAction SilentlyContinue) {
    $result = scenario4
    if ($currentPlatform -eq 'windows') {
        Test-Result "场景4: WINDOWS vs UNIX" "windows" $result
    } else {
        switch ($currentPlatform) {
            { $_ -in @('linux', 'macos', 'wsl', 'unix') } {
                Test-Result "场景4: WINDOWS vs UNIX" "unix" $result
            }
            default {
                Test-Result "场景4: WINDOWS vs UNIX" "base" $result
            }
        }
    }
}

Write-Host

# 清理测试文件
Remove-Item -Path (Join-Path $TmpDir 'test_priority_complete.alias') -Force -ErrorAction SilentlyContinue
Remove-Item -Path (Join-Path $TmpDir 'test_scenario*.alias') -Force -ErrorAction SilentlyContinue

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