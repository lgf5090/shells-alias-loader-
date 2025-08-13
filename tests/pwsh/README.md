# PowerShell 别名加载器测试

这个目录包含 PowerShell 别名加载器的测试文件，100% 复刻了 Fish 版本的功能测试。

## 测试文件

- `Test-Simple.ps1` - 基本功能测试
- `Test-LoadAlias.ps1` - 完整功能测试
- `Test-PriorityRules.ps1` - 优先级规则测试
- `Test-DotAliases.ps1` - .alias 文件格式测试
- `Test-CompletePriority.ps1` - 完整优先级测试（修复版本）
- `Test-PlatformDetection.ps1` - 平台检测测试

## 运行测试

### 在 Windows PowerShell 5.1 中运行
```powershell
# 单个测试
PowerShell -ExecutionPolicy Bypass -File "tests/pwsh/Test-Simple.ps1"

# 所有测试
Get-ChildItem "tests/pwsh/Test-*.ps1" | ForEach-Object { 
    Write-Host "=== 运行 $($_.Name) ==="
    PowerShell -ExecutionPolicy Bypass -File $_.FullName
    Write-Host ""
}
```

### 在 PowerShell Core 6+ 中运行
```powershell
# 单个测试
pwsh -File "tests/pwsh/Test-Simple.ps1"

# 所有测试
Get-ChildItem "tests/pwsh/Test-*.ps1" | ForEach-Object { 
    Write-Host "=== 运行 $($_.Name) ==="
    pwsh -File $_.FullName
    Write-Host ""
}
```

### 在 Linux/macOS 中运行
```bash
# 确保安装了 PowerShell Core
# 单个测试
pwsh -File tests/pwsh/Test-Simple.ps1

# 所有测试
for test in tests/pwsh/Test-*.ps1; do
    echo "=== 运行 $(basename $test) ==="
    pwsh -File "$test"
    echo ""
done
```

## 测试功能

### Test-Simple.ps1
- ✅ 基本别名功能
- ✅ 优先级测试 (POWERSHELL > UNIX > base)
- ✅ 平台检测
- ✅ 变量展开 ($HOME)
- ✅ 函数参数支持

### Test-LoadAlias.ps1
- ✅ 平台检测功能
- ✅ 名称验证功能
- ✅ 变量展开功能
- ✅ 基本别名创建和使用
- ✅ 文件解析和加载
- ✅ 引号处理
- ✅ 主加载函数
- ✅ 环境变量控制

### Test-PriorityRules.ps1
- ✅ PowerShell 特定优先级 (_POWERSHELL)
- ✅ 平台特定优先级 (_WSL, _LINUX, _MACOS, _WINDOWS)
- ✅ 通用平台优先级 (_UNIX)
- ✅ 无后缀基础别名
- ✅ 复杂优先级场景测试

### Test-DotAliases.ps1
- ✅ 复杂 .alias 文件格式解析
- ✅ 注释和空行处理
- ✅ 各种引号格式处理
- ✅ 无效格式容错处理
- ✅ 特殊字符和长命令处理

## 兼容性

这些测试设计为兼容：
- ✅ Windows PowerShell 3.0+
- ✅ PowerShell Core 6+
- ✅ 跨平台 (Windows/Linux/macOS)

## 实现特点

1. **函数替代别名**: 由于 PowerShell 的别名限制，使用函数实现别名功能
2. **默认参数**: 每个函数都支持默认参数为空字符串
3. **平台检测**: 自动检测运行平台 (Windows/Linux/macOS/WSL)
4. **优先级系统**: 完全复刻 Fish 版本的优先级规则
5. **变量展开**: 安全的 $HOME 变量展开
6. **容错处理**: 对无效格式和缺失文件的健壮处理

## 测试结果格式

每个测试都会输出：
- ✓ PASS: 测试名称 (通过)
- ✗ FAIL: 测试名称 (失败，包含期望值和实际值)
- 最终汇总：总测试数、通过数、失败数

退出代码：
- 0: 所有测试通过
- 1: 有测试失败