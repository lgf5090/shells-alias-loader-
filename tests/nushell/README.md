# Nushell 别名加载器测试

这个目录包含 Nushell 别名加载器的测试文件，100% 复刻了其他版本的功能测试。

## 测试文件

- `test_simple.nu` - 基本功能测试
- `test_load_alias.nu` - 完整功能测试
- `test_priority_rules.nu` - 优先级规则测试

## 运行测试

### 前置要求
确保已安装 Nushell 0.80+ 版本：
```bash
# 检查Nushell版本
nu --version
```

### 在Linux/macOS中运行
```bash
# 单个测试
nu tests/nushell/test_simple.nu

# 所有测试
for test in tests/nushell/test_*.nu; do
    echo "=== 运行 $(basename $test) ==="
    nu "$test"
    echo ""
done
```

### 在Windows中运行
```powershell
# 单个测试
nu tests/nushell/test_simple.nu

# 所有测试
Get-ChildItem "tests/nushell/test_*.nu" | ForEach-Object { 
    Write-Host "=== 运行 $($_.Name) ==="
    nu $_.FullName
    Write-Host ""
}
```

## 测试功能

### test_simple.nu
- ✅ 平台检测功能
- ✅ 变量展开功能 ($HOME)
- ✅ 名称验证功能
- ✅ 优先级计算功能
- ✅ 函数生成功能
- ✅ 别名文件解析功能

### test_load_alias.nu
- ✅ 平台检测功能
- ✅ 名称验证功能
- ✅ 变量展开功能
- ✅ 优先级获取功能
- ✅ 函数生成功能
- ✅ 文件解析和加载
- ✅ 完整加载流程
- ✅ 环境变量控制

### test_priority_rules.nu
- ✅ Nushell 特定优先级 (_NU, _NUSHELL)
- ✅ 平台特定优先级 (_WSL, _LINUX, _MACOS, _WINDOWS)
- ✅ 通用平台优先级 (_UNIX)
- ✅ 无后缀基础别名
- ✅ 复杂优先级场景测试

## 实现特点

1. **函数写入文件**: 由于Nushell不能动态生成全局函数，所有别名转换为函数并写入 `~/.config/nushell/autoload/alias.nu`
2. **自动加载**: Nushell会自动加载autoload目录中的文件
3. **带参数函数**: 每个函数都支持默认参数为空字符串，格式如：`def gcmm [message: string = ""] { git commit -m $message }`
4. **平台检测**: 使用Nushell内置的 `$nu.os-info` 进行平台检测
5. **优先级系统**: 完全复刻其他版本的优先级规则
6. **变量展开**: 安全的 $HOME 变量展开
7. **复合命令处理**: 对包含管道或复合命令的别名使用 `nu -c` 执行

## 优先级规则

1. **105**: `_NU`, `_NUSHELL` (Nushell特定) - 无条件最高优先级
2. **85**: `_WSL`, `_CYGWIN`, `_MSYS`等 (特定平台)
3. **65**: `_LINUX`, `_MACOS`, `_WINDOWS`等 (平台)
4. **45**: `_UNIX` (通用平台)
5. **10**: 无后缀 (基础)

## 函数生成规则

- **简单命令**: 直接调用，如 `echo hello` → `def cmd [args: string = ""] { if ($args | is-empty) { echo hello } else { echo hello $args } }`
- **复合命令**: 使用 `nu -c`，如 `ls | head -5` → `def cmd [args: string = ""] { if ($args | is-empty) { nu -c "ls | head -5" } else { nu -c "ls | head -5 $args" } }`

## 文件位置

- **源文件**: `src/load_alias.nu`
- **生成的函数文件**: `~/.config/nushell/autoload/alias.nu`
- **临时文件**: `tmp/` 目录（测试时使用）

## 使用示例

```nushell
# 静默加载
source src/load_alias.nu

# 显示详细信息
$env.LOAD_ALIAS_VERBOSE = "true"
source src/load_alias.nu

# 显示debug信息
$env.LOAD_ALIAS_DEBUG = "true"
source src/load_alias.nu

# 检查生成的函数文件
open ~/.config/nushell/autoload/alias.nu
```

## 测试结果格式

每个测试都会输出：
- ✓ PASS: 测试名称 (通过)
- ✗ FAIL: 测试名称 (失败，包含期望值和实际值)
- 最终汇总：总测试数、通过数、失败数