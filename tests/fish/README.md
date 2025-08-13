# Fish Shell 别名加载器

## 功能特点

- 100% 1:1 功能复刻bash版本
- 使用Fish内置语法糖，避免外部命令和子shell
- 支持完整的优先级系统
- 跨平台支持（Linux、macOS、WSL、BSD等）
- 性能优化的缓存机制

## 使用方法

### 基本使用

```fish
# 直接source（默认静默模式）
source src/load_alias.fish

# 手动调用
load_fish_aliases true   # 静默模式
load_fish_aliases false  # 显示基本信息
```

### 调试模式

#### 1. 静默模式（默认）
```fish
source src/load_alias.fish
# 不显示任何加载信息
```

#### 2. Verbose模式
```fish
set -x LOAD_ALIAS_VERBOSE true
source src/load_alias.fish
# 显示：
# === Loading Aliases (Shell: fish) ===
# Loading aliases from: /home/user/.alias
# Loading aliases from: /home/user/.cfgs/.alias
# === Aliases Loaded ===
```

#### 3. Debug模式
```fish
set -x LOAD_ALIAS_DEBUG true
source src/load_alias.fish
# 显示详细信息，包括每个别名的设置过程：
# === Loading Aliases (Shell: fish) ===
# Loading aliases from: /home/user/.alias
#   Set alias ll='ls -la' (from ll_FISH)
#   Set alias la='ls -A' (from la_FISH)
# === Aliases Loaded ===
```

## 优先级规则

按照以下优先级顺序加载别名：

1. **特定SHELL** (优先级: 105)
   - `alias_FISH` - Fish shell特定
   - `alias_BASH` - Bash shell特定
   - `alias_ZSH` - Zsh shell特定

2. **特定平台** (优先级: 85)
   - `alias_WSL` - Windows Subsystem for Linux
   - `alias_CYGWIN` - Cygwin环境
   - `alias_MSYS` - MSYS环境
   - `alias_GITBASH` - Git Bash环境

3. **平台** (优先级: 65)
   - `alias_LINUX` - Linux系统
   - `alias_MACOS` - macOS系统
   - `alias_WIN` - Windows系统
   - `alias_BSD` - BSD系统

4. **通用平台** (优先级: 45)
   - `alias_UNIX` - Unix-like系统

5. **无后缀** (优先级: 10)
   - `alias` - 基础别名

## 示例

在Linux + Fish环境中，以下别名的优先级为：
```
test_cmd_FISH > test_cmd_LINUX > test_cmd_UNIX > test_cmd
```

## 环境变量

- `LOAD_ALIAS_DEBUG`: 设置为"true"启用debug模式
- `LOAD_ALIAS_VERBOSE`: 设置为"true"启用verbose模式  
- `CONFIG_DIR`: 配置目录路径（默认: `$HOME/.cfgs`）

## 文件加载顺序

1. `$HOME/.alias`
2. `$CONFIG_DIR/.alias` (默认: `$HOME/.cfgs/.alias`)
3. `$PWD/.alias` (如果与前两个不同)