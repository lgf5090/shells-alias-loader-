# PowerShell别名加载器完整测试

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

function Test-BoolResult {
    param(
        [string]$TestName,
        [bool]$Expected,
        [bool]$Actual
    )
    
    $Global:TESTS_RUN++
    
    if ($Expected -eq $Actual) {
        Write-Host "✓ PASS: $TestName"
        $Global:TESTS_PASSED++
    } else {
        Write-Host "✗ FAIL: $TestName"
        Write-Host "  Expected: $Expected"
        Write-Host "  Actual:   $Actual"
        $Global:TESTS_FAILED++
    }
}

Write-Host "=== PowerShell别名加载器完整测试 ==="
Write-Host

# 测试1: 平台检测功能
Write-Host "--- 测试1: 平台检测功能 ---"
$platform = Detect-Platform
$validPlatforms = @('windows', 'linux', 'macos', 'wsl', 'unix')
Test-BoolResult "平台检测返回有效值" $true ($platform -in $validPlatforms)
Write-Host "检测到的平台: $platform"
Write-Host

# 测试2: 名称验证功能
Write-Host "--- 测试2: 名称验证功能 ---"
Test-BoolResult "有效名称" $true (Test-ValidName "valid_name")
Test-BoolResult "空字符串" $false (Test-ValidName "")
Test-BoolResult "包含空格" $false (Test-ValidName "invalid name")
Test-BoolResult "只有空格" $false (Test-ValidName "   ")
Write-Host

# 测试3: 变量展开功能
Write-Host "--- 测试3: 变量展开功能 ---"
$testPath = "`$HOME/test/path"
$expanded = Expand-Variables $testPath
$expected = "$HOME/test/path"
Test-Result "HOME变量展开" $expected $expanded

$noVarPath = "/absolute/path"
$noExpansion = Expand-Variables $noVarPath
Test-Result "无变量路径保持不变" $noVarPath $noExpansion
Write-Host

# 测试4: 基本别名创建和使用
Write-Host "--- 测试4: 基本别名创建和使用 ---"
New-PowerShellFunction -Name "test_basic" -Command "echo"
$result1 = test_basic
$result2 = test_basic "hello"
Test-Result "无参数调用" "" $result1
Test-Result "有参数调用" "hello" $result2
Write-Host

# 测试5: 文件解析和加载
Write-Host "--- 测试5: 文件解析和加载 ---"

# 创建测试别名文件
$testAliasContent = @'
# 测试别名文件
ll="ls -la"
grep_color="grep --color=always"
test_var="echo $HOME"

# 平台特定别名
ls_WINDOWS="dir"
ls_LINUX="ls --color=auto"
ls_POWERSHELL="Get-ChildItem"

# 带引号的别名
quoted_single='echo "single quotes"'
quoted_double="echo 'double quotes'"

# 空行和注释应该被忽略

empty_command=""
'@

$testAliasFile = Join-Path $TmpDir 'test_complete.alias'
Set-Content -Path $testAliasFile -Value $testAliasContent

# 清理可能存在的函数
$functionsToClean = @('ll', 'grep_color', 'test_var', 'ls', 'quoted_single', 'quoted_double', 'empty_command')
foreach ($func in $functionsToClean) {
    if (Get-Command $func -ErrorAction SilentlyContinue) {
        Remove-Item "Function:\$func" -ErrorAction SilentlyContinue
    }
}

# 加载别名文件
Import-AliasFile -FilePath $testAliasFile -Silent $true

# 测试加载的别名
if (Get-Command ll -ErrorAction SilentlyContinue) {
    $llResult = ll
    Test-BoolResult "ll别名创建成功" $true $true
} else {
    Test-BoolResult "ll别名创建成功" $true $false
}

if (Get-Command test_var -ErrorAction SilentlyContinue) {
    $varResult = test_var
    Test-BoolResult "变量展开在文件加载中工作" $true ($varResult -like "*$HOME*")
} else {
    Test-BoolResult "test_var别名创建成功" $true $false
}

# 测试平台特定优先级
if (Get-Command ls -ErrorAction SilentlyContinue) {
    $lsResult = ls
    # PowerShell特定应该优先
    Test-BoolResult "PowerShell特定别名优先级" $true ($lsResult -eq "Get-ChildItem")
} else {
    Test-BoolResult "ls别名创建成功" $true $false
}

Write-Host

# 测试6: 引号处理
Write-Host "--- 测试6: 引号处理 ---"
if (Get-Command quoted_single -ErrorAction SilentlyContinue) {
    $singleResult = quoted_single
    Test-Result "单引号处理" 'echo "single quotes"' $singleResult
} else {
    Test-BoolResult "quoted_single别名创建成功" $true $false
}

if (Get-Command quoted_double -ErrorAction SilentlyContinue) {
    $doubleResult = quoted_double
    Test-Result "双引号处理" "echo 'double quotes'" $doubleResult
} else {
    Test-BoolResult "quoted_double别名创建成功" $true $false
}

Write-Host

# 测试7: 主加载函数
Write-Host "--- 测试7: 主加载函数 ---"

# 创建测试配置目录和文件
$testConfigDir = Join-Path $TmpDir 'test_config'
if (-not (Test-Path $testConfigDir)) {
    New-Item -ItemType Directory -Path $testConfigDir -Force | Out-Null
}

$homeAliasFile = Join-Path $HOME '.alias'
$configAliasFile = Join-Path $testConfigDir '.alias'

# 备份现有文件（如果存在）
$homeBackup = $null
$configBackup = $null
if (Test-Path $homeAliasFile) {
    $homeBackup = Get-Content $homeAliasFile
}
if (Test-Path $configAliasFile) {
    $configBackup = Get-Content $configAliasFile
}

try {
    # 创建测试文件
    Set-Content -Path $homeAliasFile -Value 'home_alias="from home"'
    Set-Content -Path $configAliasFile -Value 'config_alias="from config"'
    
    # 设置CONFIG_DIR环境变量
    $oldConfigDir = $env:CONFIG_DIR
    $env:CONFIG_DIR = $testConfigDir
    
    # 清理可能存在的函数
    if (Get-Command home_alias -ErrorAction SilentlyContinue) {
        Remove-Item Function:\home_alias -ErrorAction SilentlyContinue
    }
    if (Get-Command config_alias -ErrorAction SilentlyContinue) {
        Remove-Item Function:\config_alias -ErrorAction SilentlyContinue
    }
    
    # 测试主加载函数
    Import-PowerShellAliases -Silent $true
    
    # 验证加载结果
    if (Get-Command home_alias -ErrorAction SilentlyContinue) {
        $homeResult = home_alias
        Test-Result "主函数加载HOME别名" "from home" $homeResult
    } else {
        Test-BoolResult "home_alias加载成功" $true $false
    }
    
    if (Get-Command config_alias -ErrorAction SilentlyContinue) {
        $configResult = config_alias
        Test-Result "主函数加载CONFIG别名" "from config" $configResult
    } else {
        Test-BoolResult "config_alias加载成功" $true $false
    }
    
} finally {
    # 恢复环境
    $env:CONFIG_DIR = $oldConfigDir
    
    # 恢复备份文件或删除测试文件
    if ($homeBackup) {
        Set-Content -Path $homeAliasFile -Value $homeBackup
    } else {
        Remove-Item $homeAliasFile -Force -ErrorAction SilentlyContinue
    }
    
    if ($configBackup) {
        Set-Content -Path $configAliasFile -Value $configBackup
    } else {
        Remove-Item $configAliasFile -Force -ErrorAction SilentlyContinue
    }
    
    # 清理测试配置目录
    Remove-Item $testConfigDir -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host

# 测试8: 环境变量控制
Write-Host "--- 测试8: 环境变量控制 ---"

# 测试VERBOSE模式
$oldVerbose = $env:LOAD_ALIAS_VERBOSE
$oldDebug = $env:LOAD_ALIAS_DEBUG

try {
    $env:LOAD_ALIAS_VERBOSE = 'true'
    $env:LOAD_ALIAS_DEBUG = 'false'
    
    # 捕获输出来验证verbose模式
    $testAliasFileVerbose = Join-Path $TmpDir 'test_verbose.alias'
    Set-Content -Path $testAliasFileVerbose -Value 'verbose_test="echo verbose"'
    
    # 这里简单检查函数是否工作（实际的verbose输出测试需要更复杂的捕获机制）
    Import-AliasFile -FilePath $testAliasFileVerbose -Silent $false
    
    if (Get-Command verbose_test -ErrorAction SilentlyContinue) {
        Test-BoolResult "Verbose模式别名加载" $true $true
    } else {
        Test-BoolResult "Verbose模式别名加载" $true $false
    }
    
} finally {
    $env:LOAD_ALIAS_VERBOSE = $oldVerbose
    $env:LOAD_ALIAS_DEBUG = $oldDebug
}

Write-Host

# 清理所有测试文件
Remove-Item -Path (Join-Path $TmpDir 'test_*.alias') -Force -ErrorAction SilentlyContinue

# 输出测试结果
Write-Host "=== 测试结果汇总 ==="
Write-Host "总测试数: $Global:TESTS_RUN"
Write-Host "通过: $Global:TESTS_PASSED"
Write-Host "失败: $Global:TESTS_FAILED"

if ($Global:TESTS_FAILED -eq 0) {
    Write-Host "✓ 所有测试通过"
    exit 0
} else {
    Write-Host "✗ 有 $Global:TESTS_FAILED 个测试失败"
    exit 1
}