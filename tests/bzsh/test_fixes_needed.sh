#!/usr/bin/env bash
# 展示 load_alias.sh 需要的修复和改进

echo "=== load_alias.sh 代码问题分析和修复建议 ==="
echo

echo "--- 问题1: 缺少平台检测功能 ---"
echo "当前代码只能检测shell类型，无法检测运行平台"
echo "需要添加以下函数："
echo

cat << 'EOF'
# 建议添加的平台检测函数
detect_platform() {
    local platform="unknown"
    
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        if [[ -n "$WSL_DISTRO_NAME" ]] || [[ -n "$WSLENV" ]]; then
            platform="wsl"
        else
            platform="linux"
        fi
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        platform="macos"
    elif [[ "$OSTYPE" == "cygwin" ]]; then
        platform="cygwin"
    elif [[ "$OSTYPE" == "msys" ]]; then
        platform="msys"
    elif [[ "$OSTYPE" == "win32" ]]; then
        platform="win"
    elif [[ "$OSTYPE" == "freebsd"* ]] || [[ "$OSTYPE" == "openbsd"* ]] || [[ "$OSTYPE" == "netbsd"* ]]; then
        platform="bsd"
    fi
    
    # 检查Git Bash
    if [[ -n "$MSYSTEM" ]] && [[ "$MSYSTEM" == "MINGW"* ]]; then
        platform="gitbash"
    fi
    
    echo "$platform"
}
EOF

echo
echo "--- 问题2: 优先级处理逻辑错误 ---"
echo "当前代码按文件顺序处理，后面的覆盖前面的，这是错误的"
echo "正确的优先级处理应该是："
echo

cat << 'EOF'
# 建议的优先级处理函数
get_alias_priority() {
    local alias_name="$1"
    local current_shell="$2"
    local current_platform="$3"
    
    # 优先级权重 (数字越大优先级越高)
    local priority=0
    
    case "$alias_name" in
        # 特定SHELL (最高优先级: 100+)
        *_BASH)   [[ "$current_shell" == "bash" ]] && priority=105 ;;
        *_ZSH)    [[ "$current_shell" == "zsh" ]] && priority=105 ;;
        *_FISH)   [[ "$current_shell" == "fish" ]] && priority=105 ;;
        *_PWSH)   [[ "$current_shell" == "pwsh" ]] && priority=105 ;;
        *_NU)     [[ "$current_shell" == "nu" ]] && priority=105 ;;
        
        # 特定平台 (优先级: 80+)
        *_WSL)     [[ "$current_platform" == "wsl" ]] && priority=85 ;;
        *_CYGWIN)  [[ "$current_platform" == "cygwin" ]] && priority=85 ;;
        *_MSYS)    [[ "$current_platform" == "msys" ]] && priority=85 ;;
        *_GITBASH) [[ "$current_platform" == "gitbash" ]] && priority=85 ;;
        
        # 平台 (优先级: 60+)
        *_LINUX)   [[ "$current_platform" == "linux" ]] && priority=65 ;;
        *_MACOS)   [[ "$current_platform" == "macos" ]] && priority=65 ;;
        *_WIN)     [[ "$current_platform" == "win" ]] && priority=65 ;;
        *_BSD)     [[ "$current_platform" == "bsd" ]] && priority=65 ;;
        
        # 通用平台 (优先级: 40+)
        *_UNIX)
            case "$current_platform" in
                linux|macos|bsd|wsl|cygwin|msys|gitbash) priority=45 ;;
            esac
            ;;
        
        # 无后缀 (最低优先级: 10)
        *) priority=10 ;;
    esac
    
    echo "$priority"
}

# 建议的别名选择函数
select_best_alias() {
    local base_name="$1"
    local -n alias_candidates="$2"  # 关联数组引用
    local current_shell="$3"
    local current_platform="$4"
    
    local max_priority=0
    local best_alias=""
    local best_command=""
    
    for alias_name in "${!alias_candidates[@]}"; do
        if [[ "$alias_name" == "$base_name" ]] || [[ "$alias_name" == "${base_name}_"* ]]; then
            local priority=$(get_alias_priority "$alias_name" "$current_shell" "$current_platform")
            
            if [[ $priority -gt $max_priority ]]; then
                max_priority=$priority
                best_alias="$alias_name"
                best_command="${alias_candidates[$alias_name]}"
            fi
        fi
    done
    
    if [[ -n "$best_command" ]]; then
        echo "$best_command"
        return 0
    else
        return 1
    fi
}
EOF

echo
echo "--- 问题3: load_alias_file函数需要重写 ---"
echo "当前函数需要完全重写以支持正确的优先级处理："
echo

cat << 'EOF'
# 建议的新load_alias_file函数
load_alias_file() {
    local alias_file="$1"
    local silent="${2:-false}"
    
    if [[ ! -f "$alias_file" ]]; then
        return 0
    fi
    
    [[ "$silent" != "true" ]] && echo "Loading aliases from: $alias_file"
    
    local current_shell=$(detect_shell)
    local current_platform=$(detect_platform)
    
    # 第一遍：收集所有别名
    declare -A all_aliases
    declare -A base_names
    
    while IFS= read -r line || [[ -n "$line" ]]; do
        # 跳过空行和注释
        [[ -z "$line" ]] && continue
        [[ "$line" =~ ^[[:space:]]*# ]] && continue
        
        # 移除前后空白
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        
        # 跳过不包含'='的行
        [[ "$line" != *"="* ]] && continue
        
        # 提取别名名称和命令
        local alias_name="${line%%=*}"
        local alias_cmd="${line#*=}"
        
        # 清理空白
        alias_name="${alias_name#"${alias_name%%[![:space:]]*}"}"
        alias_name="${alias_name%"${alias_name##*[![:space:]]}"}"
        alias_cmd="${alias_cmd#"${alias_cmd%%[![:space:]]*}"}"
        alias_cmd="${alias_cmd%"${alias_cmd##*[![:space:]]}"}"
        
        # 验证别名名称
        if ! is_valid_alias_name "$alias_name"; then
            [[ "$silent" != "true" ]] && echo "  Warning: Invalid alias name '$alias_name', skipping"
            continue
        fi
        
        # 移除引号
        if [[ "$alias_cmd" == \"*\" ]]; then
            alias_cmd="${alias_cmd#\"}"
            alias_cmd="${alias_cmd%\"}"
        elif [[ "$alias_cmd" == \'*\' ]]; then
            alias_cmd="${alias_cmd#\'}"
            alias_cmd="${alias_cmd%\'}"
        fi
        
        # 存储别名
        all_aliases["$alias_name"]="$alias_cmd"
        
        # 记录基础名称
        local base_name="$alias_name"
        if [[ "$alias_name" == *_* ]]; then
            base_name="${alias_name%_*}"
        fi
        base_names["$base_name"]=1
        
    done < "$alias_file"
    
    # 第二遍：为每个基础名称选择最佳别名
    for base_name in "${!base_names[@]}"; do
        local best_command=$(select_best_alias "$base_name" all_aliases "$current_shell" "$current_platform")
        
        if [[ -n "$best_command" ]]; then
            best_command=$(safe_expand_alias_vars "$best_command")
            alias "$base_name"="$best_command"
            [[ "$silent" != "true" ]] && echo "  Set alias $base_name='$best_command'"
        fi
    done
}
EOF

echo
echo "--- 问题4: 缺少完整的后缀支持 ---"
echo "当前代码只处理部分后缀，需要支持所有文档中提到的后缀："
echo "  - 特定SHELL: _BASH, _ZSH, _FISH, _PWSH, _NU"
echo "  - 特定平台: _WSL, _MSYS, _MSYS2, _CYGWIN, _GIT_BASH"  
echo "  - 平台: _LINUX, _MACOS, _WIN, _BSD"
echo "  - 通用平台: _UNIX, _WIN"
echo

echo "--- 问题5: Shell检测需要改进 ---"
echo "当前detect_shell函数需要支持更多shell："
echo

cat << 'EOF'
# 改进的shell检测函数
detect_shell() {
    if [[ -n "$BASH_VERSION" ]]; then
        echo "bash"
    elif [[ -n "$ZSH_VERSION" ]]; then
        echo "zsh"
    elif [[ -n "$FISH_VERSION" ]]; then
        echo "fish"
    elif [[ -n "$PSVersionTable" ]]; then
        echo "pwsh"
    elif [[ "$0" == *"nu"* ]] || [[ -n "$NU_VERSION" ]]; then
        echo "nu"
    else
        # 尝试从进程名检测
        local shell_name=$(basename "$SHELL" 2>/dev/null)
        case "$shell_name" in
            bash) echo "bash" ;;
            zsh) echo "zsh" ;;
            fish) echo "fish" ;;
            *) echo "unknown" ;;
        esac
    fi
}
EOF

echo
echo "--- 测试建议 ---"
echo "1. 运行 test_load_alias.sh 查看当前功能测试"
echo "2. 运行 test_priority_rules.sh 查看优先级问题"
echo "3. 实施上述修复后重新测试"
echo "4. 添加更多边界情况测试"
echo

echo "--- 总结 ---"
echo "主要需要修复的问题："
echo "1. ✗ 缺少平台检测功能"
echo "2. ✗ 优先级处理逻辑错误"
echo "3. ✗ 缺少完整的后缀支持"
echo "4. ✗ Shell特定别名处理不一致"
echo "5. ✗ 别名选择算法需要重写"
echo
echo "修复后应该实现的优先级顺序："
echo "特定SHELL > 特定平台 > 平台 > 通用平台 > 无后缀"