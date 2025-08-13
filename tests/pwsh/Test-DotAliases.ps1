# 测试.alias文件的加载和处理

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

Write-Host "=== 测试.alias文件加载和处理 ==="
Write-Host

# 测试1: 各种格式的.alias文件
Write-Host "--- 测试1: 各种格式的.alias文件 ---"

$complexAliasContent = @'
# 这是一个复杂的.alias文件测试
# 包含各种边界情况和格式

# 基本别名
ll="ls -la"
la="ls -A"
l="ls -CF"

# 带空格的命令
git_log="git log --oneline --graph"
git_status="git status -s"

# 变量展开
home_ls="ls $HOME"
config_path="echo $HOME/.config"

# 平台特定别名
grep_LINUX="grep --color=auto"
grep_WINDOWS="findstr"
grep_POWERSHELL="Select-String"

# shell特定别名
ps_POWERSHELL="Get-Process"
ps_LINUX="ps aux"

# 复杂优先级测试
editor="nano"
editor_UNIX="vim"
editor_LINUX="nano"
editor_POWERSHELL="notepad"

# 引号测试
single_quote='echo "Hello World"'
double_quote="echo 'Hello World'"
mixed_quote="echo \"Hello 'mixed' quotes\""

# 空别名（应该被忽略）
empty_alias=""

# 特殊字符测试
special_chars="echo !@#$%^&*()"

# 长命令测试
long_command="echo this is a very long command that spans multiple words and should be handled correctly"

   # 带前导空格的注释
spaced_alias="echo with spaces"

# 无效格式（应该被忽略）
invalid_no_equals
invalid_multiple===equals
=invalid_start_equals

# 最后一行别名
last_alias="echo last"
'@

$testAliasFile = Join-Path $TmpDir 'test_complex.alias'
Set-Content -Path $testAliasFile -Value $complexAliasContent

# 清理可能存在的函数
$functionsToClean = @('ll', 'la', 'l', 'git_log', 'git_status', 'home_ls', 'config_path', 
                      'grep', 'ps', 'editor', 'single_quote', 'double_quote', 'mixed_quote',
                      'empty_alias', 'special_chars', 'long_command', 'spaced_alias', 'last_alias')
foreach ($func in $functionsToClean) {
    if (Get-Command $func -ErrorAction SilentlyContinue) {
        Remove-Item "Function:\$func" -ErrorAction SilentlyContinue
    }
}

# 加载复杂别名文件
Import-AliasFile -FilePath $testAliasFile -Silent $true

# 测试基本别名
if (Get-Command ll -ErrorAction SilentlyContinue) {
    $llResult = ll
    Test-Result "基本别名ll" "ls -la" $llResult
} else {
    Test-BoolResult "ll别名创建" $true $false
}

# 测试变量展开
if (Get-Command config_path -ErrorAction SilentlyContinue) {
    $configResult = config_path
    $expected = "echo $HOME/.config"
    Test-Result "变量展开" $expected $configResult
} else {
    Test-BoolResult "config_path别名创建" $true $false
}

# 测试优先级（PowerShell特定应该优先）
if (Get-Command editor -ErrorAction SilentlyContinue) {
    $editorResult = editor
    Test-Result "优先级测试" "notepad" $editorResult
} else {
    Test-BoolResult "editor别名创建" $true $false
}

if (Get-Command grep -ErrorAction SilentlyContinue) {
    $grepResult = grep
    Test-Result "PowerShell特定grep" "Select-String" $grepResult
} else {
    Test-BoolResult "grep别名创建" $true $false
}

# 测试引号处理
if (Get-Command single_quote -ErrorAction SilentlyContinue) {
    $singleResult = single_quote
    Test-Result "单引号处理" 'echo "Hello World"' $singleResult
} else {
    Test-BoolResult "single_quote别名创建" $true $false
}

# 测试长命令
if (Get-Command long_command -ErrorAction SilentlyContinue) {
    $longResult = long_command
    Test-Result "长命令处理" "echo this is a very long command that spans multiple words and should be handled correctly" $longResult
} else {
    Test-BoolResult "long_command别名创建" $true $false
}

# 测试空别名不被创建
Test-BoolResult "空别名不被创建" $false (Get-Command empty_alias -ErrorAction SilentlyContinue -ne $null)

Write-Host

# 测试2: 文件不存在的情况
Write-Host "--- 测试2: 文件不存在的情况 ---"
$nonexistentFile = Join-Path $TmpDir 'nonexistent.alias'
try {
    Import-AliasFile -FilePath $nonexistentFile -Silent $true
    Test-BoolResult "不存在文件处理" $true $true
} catch {
    Test-BoolResult "不存在文件处理" $true $false
    Write-Host "  错误: $($_.Exception.Message)"
}

Write-Host

# 测试3: 空文件的情况
Write-Host "--- 测试3: 空文件的情况 ---"
$emptyFile = Join-Path $TmpDir 'test_empty.alias'
Set-Content -Path $emptyFile -Value ""
try {
    Import-AliasFile -FilePath $emptyFile -Silent $true
    Test-BoolResult "空文件处理" $true $true
} catch {
    Test-BoolResult "空文件处理" $true $false
    Write-Host "  错误: $($_.Exception.Message)"
}

Write-Host

# 测试4: 只有注释的文件
Write-Host "--- 测试4: 只有注释的文件 ---"
$commentOnlyContent = @'
# 这个文件只有注释
# 没有任何别名定义
# 应该正常处理而不报错

# 空行也应该被正确处理


# 最后一行注释
'@

$commentOnlyFile = Join-Path $TmpDir 'test_comments_only.alias'
Set-Content -Path $commentOnlyFile -Value $commentOnlyContent
try {
    Import-AliasFile -FilePath $commentOnlyFile -Silent $true
    Test-BoolResult "只有注释的文件处理" $true $true
} catch {
    Test-BoolResult "只有注释的文件处理" $true $false
    Write-Host "  错误: $($_.Exception.Message)"
}

Write-Host

# 测试5: 错误格式的处理
Write-Host "--- 测试5: 错误格式的处理 ---"
$invalidFormatContent = @'
# 测试各种无效格式

# 这些应该被忽略
no_equals_sign
multiple===equals
=starts_with_equals
alias_name=
=value_only

# 这些是有效的
valid_alias="echo valid"
'@

$invalidFormatFile = Join-Path $TmpDir 'test_invalid.alias'
Set-Content -Path $invalidFormatFile -Value $invalidFormatContent

# 清理可能存在的函数
if (Get-Command valid_alias -ErrorAction SilentlyContinue) {
    Remove-Item Function:\valid_alias -ErrorAction SilentlyContinue
}

try {
    Import-AliasFile -FilePath $invalidFormatFile -Silent $true
    
    # 有效别名应该被创建
    if (Get-Command valid_alias -ErrorAction SilentlyContinue) {
        Test-BoolResult "有效别名在无效格式文件中被创建" $true $true
    } else {
        Test-BoolResult "有效别名在无效格式文件中被创建" $true $false
    }
    
    # 无效格式不应该创建函数
    $invalidFunctions = @('no_equals_sign', 'multiple', 'starts_with_equals', 'alias_name')
    $allInvalidIgnored = $true
    foreach ($func in $invalidFunctions) {
        if (Get-Command $func -ErrorAction SilentlyContinue) {
            $allInvalidIgnored = $false
            break
        }
    }
    Test-BoolResult "无效格式被正确忽略" $true $allInvalidIgnored
    
} catch {
    Test-BoolResult "无效格式文件处理" $true $false
    Write-Host "  错误: $($_.Exception.Message)"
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
    Write-Host "✓ 所有.alias文件测试通过"
    exit 0
} else {
    Write-Host "✗ 有 $Global:TESTS_FAILED 个测试失败"
    exit 1
}