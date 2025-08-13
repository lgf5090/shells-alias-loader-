# Bash/Zsh 别名加载器 Debug 模式

## 功能特点

- 100% 兼容bash和zsh
- 支持完整的优先级系统
- 跨平台支持（Linux、macOS、WSL、BSD等）
- 性能优化的缓存机制
- **新增：三种调试模式**

## Debug 模式使用

### 1. 静默模式（默认）
```bash
source src/load_alias.sh
# 不显示任何加载信息
```

### 2. Verbose模式
```bash
LOAD_ALIAS_VERBOSE=true source src/load_alias.sh
# 显示：
# === Loading Aliases (Shell: bash) ===
#   Backing up 0 existing aliases
# Loading aliases from: /home/user/.alias
# Loading aliases from: /home/user/.cfgs/.alias
# === Aliases Loaded (Total new: 126) ===
```

### 3. Debug模式
```bash
LOAD_ALIAS_DEBUG=true source src/load_alias.sh
# 显示详细信息，包括每个别名的设置过程：
# === Loading Aliases (Shell: bash) ===
#   Backing up 0 existing aliases
# Loading aliases from: /home/user/.alias
#   Set alias home_alias='echo alias from ~/.alias file'
#   Set alias ll='ls -la' (from ll_BASH)
# === Aliases Loaded (Total new: 126) ===
```

## 环境变量

- `LOAD_ALIAS_DEBUG`: 设置为"true"启用debug模式（显示每个别名设置详情）
- `LOAD_ALIAS_VERBOSE`: 设置为"true"启用verbose模式（显示基本加载进度）
- `CONFIG_DIR`: 配置目录路径（默认: `$HOME/.cfgs`）

## 优先级

Debug模式的优先级高于Verbose模式：
```bash
# 即使同时设置，也会使用Debug模式
LOAD_ALIAS_VERBOSE=true LOAD_ALIAS_DEBUG=true source src/load_alias.sh
```

## 输出对比

| 模式 | 显示内容 |
|------|----------|
| 静默模式 | 无输出 |
| Verbose模式 | 文件加载进度 + 统计信息 |
| Debug模式 | 详细的每个别名设置信息 |

## Shell兼容性

支持以下shell：
- **Bash** - 完全支持，包括Bash特定别名（`alias_BASH`）
- **Zsh** - 完全支持，包括Zsh特定别名（`alias_ZSH`）
- **其他POSIX shell** - 基本支持

## 测试

运行测试脚本验证所有功能：
```bash
tests/bzsh/test_debug_modes.sh
```

## 与Fish版本的一致性

bash/zsh版本的debug模式与Fish版本完全一致：
- 相同的环境变量名称
- 相同的输出格式
- 相同的行为逻辑