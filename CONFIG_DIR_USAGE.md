# CONFIG_DIR 环境变量使用指南

## 概述

`load_alias.sh` 现在支持通过 `CONFIG_DIR` 环境变量自定义配置目录，提供更灵活的别名管理方式。

## 默认行为

如果未设置 `CONFIG_DIR`，脚本使用默认路径 `$HOME/.cfgs`：

```bash
# 加载顺序
$HOME/.alias → $HOME/.cfgs/.alias → $PWD/.alias
```

## 自定义配置目录

### 设置 CONFIG_DIR

```bash
# 设置自定义配置目录
export CONFIG_DIR="/path/to/your/configs"

# 加载别名
source src/load_alias.sh
```

### 使用场景

#### 1. 个人 dotfiles 管理
```bash
export CONFIG_DIR="$HOME/dotfiles"
```

#### 2. 项目特定配置
```bash
export CONFIG_DIR="./project-configs"
```

#### 3. 团队共享配置
```bash
export CONFIG_DIR="/shared/team-configs"
```

#### 4. 环境特定配置
```bash
# 开发环境
export CONFIG_DIR="$HOME/configs/dev"

# 生产环境  
export CONFIG_DIR="$HOME/configs/prod"
```

## 配置示例

### ~/.bashrc 或 ~/.zshrc 配置

```bash
# 设置配置目录
export CONFIG_DIR="$HOME/dotfiles"

# 加载别名
source "$HOME/scripts/load_alias.sh"
```

### 项目 .envrc 配置（使用 direnv）

```bash
# .envrc
export CONFIG_DIR="$(pwd)/configs"
```

### Docker 容器配置

```bash
# Dockerfile
ENV CONFIG_DIR=/app/configs
COPY configs/ /app/configs/
```

## 目录结构示例

```
$HOME/
├── .alias                    # 个人全局别名
├── dotfiles/                 # CONFIG_DIR
│   ├── .alias               # 项目/环境特定别名
│   └── other-configs...
└── projects/
    └── myproject/
        ├── .alias           # 项目本地别名
        └── ...
```

## 优先级规则

别名加载优先级（后加载的会覆盖先加载的同名别名）：

1. `$HOME/.alias` （最低优先级）
2. `$CONFIG_DIR/.alias` 
3. `$PWD/.alias` （最高优先级）

在每个文件内部，还会根据平台和Shell特定后缀进行优先级处理。

## 去重逻辑

脚本会自动避免重复加载：
- 如果 `$PWD` 等于 `$HOME`，不会重复加载 `$PWD/.alias`
- 如果 `$PWD` 等于 `$CONFIG_DIR`，不会重复加载 `$PWD/.alias`

## 测试验证

运行测试以验证 CONFIG_DIR 功能：

```bash
cd tests/bzsh
./test_config_dir.sh
```

## 最佳实践

1. **个人配置**：将个人常用别名放在 `$HOME/.alias`
2. **项目配置**：将项目特定别名放在 `$CONFIG_DIR/.alias`
3. **临时配置**：将临时别名放在当前目录的 `.alias`
4. **版本控制**：将 `$CONFIG_DIR` 目录加入版本控制
5. **文档化**：在项目中记录使用的别名和配置

## 故障排除

### 检查 CONFIG_DIR 设置
```bash
echo "CONFIG_DIR: ${CONFIG_DIR:-$HOME/.cfgs}"
```

### 检查文件是否存在
```bash
ls -la "${CONFIG_DIR:-$HOME/.cfgs}/.alias"
```

### 调试加载过程
```bash
LOAD_ALIAS_VERBOSE=true source src/load_alias.sh
```