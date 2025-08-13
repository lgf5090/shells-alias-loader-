#!/usr/bin/env bash
# 测试别名优先级规则的正确性

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$TEST_DIR/../.." && pwd)"
SRC_DIR="$ROOT_DIR/src"
TMP_DIR="$ROOT_DIR/tmp"

# 导入被测试的脚本
source "$SRC_DIR/load_alias.sh"

# 测试计数器
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

# 测试结果输出函数
test_result() {
    local test_name="$1"
    local expected="$2"
    local actual="$3"
    
    ((TESTS_RUN++))
    
    if [[ "$expected" == "$actual" ]]; then
        echo "✓ PASS: $test_name"
        ((TESTS_PASSED++))
    else
        echo "✗ FAIL: $test_name"
        echo "  Expected: '$expected'"
        echo "  Actual:   '$actual'"
        ((TESTS_FAILED++))
    fi
}

echo "=== 测试别名优先级规则 ==="
echo

# 根据文档要求的优先级规则：
# 特定SHELL(_BASH,_ZSH,_FISH,_PWSH,_NU) > 特定平台(_WSL,_MSYS,_MSYS2,_CYGWIN,_GIT_BASH) > 
# 平台(_LINUX,_MACOS,_WIN) > 通用平台(_UNIX,_WIN) > 无后缀

echo "--- 当前代码存在的优先级问题 ---"
echo

echo "问题1: 缺少平台检测功能"
echo "  当前代码只能检测shell类型(bash/zsh)，无法检测运行平台"
echo "  需要添加detect_platform函数来识别："
echo "    - Linux发行版"
echo "    - macOS"
echo "    - Windows (WSL, Cygwin, MSYS, Git Bash)"
echo "    - BSD系统"
echo

echo "问题2: 优先级处理逻辑错误"
echo "  当前代码按文件中的顺序处理别名，后面的会覆盖前面的"
echo "  正确的做法应该是："
echo "    a) 收集所有匹配的别名候选项"
echo "    b) 按优先级排序"
echo "    c) 选择优先级最高的"
echo

echo "问题3: 缺少完整的后缀支持"
echo "  当前只处理: _UNIX, _BASH, _ZSH"
echo "  缺少: _LINUX, _MACOS, _WIN, _WSL, _CYGWIN, _MSYS, _GITBASH, _BSD, _FISH, _PWSH, _NU"
echo

echo "问题4: Shell特定别名处理不一致"
echo "  _ZSH 别名只在ZSH环境中处理 (正确)"
echo "  _BASH 别名在所有环境中都处理 (错误，应该只在bash中处理)"
echo "  缺少其他shell的条件检查"
echo

# 创建测试用的修正版本函数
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

# 获取别名优先级权重
get_alias_priority() {
    local alias_name="$1"
    local current_shell="$2"
    local current_platform="$3"
    
    # 优先级权重 (数字越大优先级越高)
    local priority=0
    
    # 检查各种后缀的优先级
    case "$alias_name" in
        # 特定SHELL (最高优先级: 100-109)
        *_BASH)
            [[ "$current_shell" == "bash" ]] && priority=105
            ;;
        *_ZSH)
            [[ "$current_shell" == "zsh" ]] && priority=105
            ;;
        *_FISH)
            [[ "$current_shell" == "fish" ]] && priority=105
            ;;
        *_PWSH)
            [[ "$current_shell" == "pwsh" ]] && priority=105
            ;;
        *_NU)
            [[ "$current_shell" == "nu" ]] && priority=105
            ;;
        
        # 特定平台 (优先级: 80-89)
        *_WSL)
            [[ "$current_platform" == "wsl" ]] && priority=85
            ;;
        *_CYGWIN)
            [[ "$current_platform" == "cygwin" ]] && priority=85
            ;;
        *_MSYS)
            [[ "$current_platform" == "msys" ]] && priority=85
            ;;
        *_GITBASH)
            [[ "$current_platform" == "gitbash" ]] && priority=85
            ;;
        
        # 平台 (优先级: 60-69)
        *_LINUX)
            [[ "$current_platform" == "linux" ]] && priority=65
            ;;
        *_MACOS)
            [[ "$current_platform" == "macos" ]] && priority=65
            ;;
        *_WIN)
            [[ "$current_platform" == "win" ]] && priority=65
            ;;
        *_BSD)
            [[ "$current_platform" == "bsd" ]] && priority=65
            ;;
        
        # 通用平台 (优先级: 40-49)
        *_UNIX)
            case "$current_platform" in
                linux|macos|bsd|wsl|cygwin|msys|gitbash) priority=45 ;;
            esac
            ;;
        
        # 无后缀 (最低优先级: 10)
        *)
            priority=10
            ;;
    esac
    
    echo "$priority"
}

echo "--- 演示正确的优先级处理逻辑 ---"
echo

# 模拟当前环境
current_shell=$(detect_shell)
current_platform=$(detect_platform)

echo "当前环境:"
echo "  Shell: $current_shell"
echo "  Platform: $current_platform"
echo

# 创建测试别名集合
test_aliases=(
    "test_cmd"
    "test_cmd_UNIX"
    "test_cmd_LINUX"
    "test_cmd_MACOS"
    "test_cmd_WIN"
    "test_cmd_WSL"
    "test_cmd_CYGWIN"
    "test_cmd_MSYS"
    "test_cmd_GITBASH"
    "test_cmd_BSD"
    "test_cmd_BASH"
    "test_cmd_ZSH"
    "test_cmd_FISH"
    "test_cmd_PWSH"
    "test_cmd_NU"
)

echo "测试别名优先级计算:"
for alias_name in "${test_aliases[@]}"; do
    priority=$(get_alias_priority "$alias_name" "$current_shell" "$current_platform")
    printf "  %-20s 优先级: %3d\n" "$alias_name" "$priority"
done
echo

# 找出最高优先级的别名
echo "优先级排序结果:"
declare -A alias_priorities
max_priority=0
best_alias=""

for alias_name in "${test_aliases[@]}"; do
    priority=$(get_alias_priority "$alias_name" "$current_shell" "$current_platform")
    alias_priorities["$alias_name"]=$priority
    
    if [[ $priority -gt $max_priority ]]; then
        max_priority=$priority
        best_alias="$alias_name"
    fi
done

# 按优先级排序显示
for alias_name in "${test_aliases[@]}"; do
    priority=${alias_priorities["$alias_name"]}
    if [[ $priority -gt 0 ]]; then
        marker=""
        [[ "$alias_name" == "$best_alias" ]] && marker=" ← 最高优先级"
        printf "  %-20s 优先级: %3d%s\n" "$alias_name" "$priority" "$marker"
    fi
done | sort -k3 -nr

echo
echo "结论: 在当前环境中，应该选择 '$best_alias' (优先级: $max_priority)"
echo

# 验证不同环境下的优先级
echo "--- 不同环境下的优先级验证 ---"
echo

test_environments=(
    "bash linux"
    "zsh macos" 
    "bash wsl"
    "zsh bsd"
    "pwsh win"
)

for env in "${test_environments[@]}"; do
    read -r shell platform <<< "$env"
    echo "环境: $shell on $platform"
    
    max_priority=0
    best_alias=""
    
    for alias_name in "${test_aliases[@]}"; do
        priority=$(get_alias_priority "$alias_name" "$shell" "$platform")
        if [[ $priority -gt $max_priority ]]; then
            max_priority=$priority
            best_alias="$alias_name"
        fi
    done
    
    echo "  最佳选择: $best_alias (优先级: $max_priority)"
    echo
done

echo "=== 测试结果汇总 ==="
echo "发现的主要问题:"
echo "1. 缺少平台检测功能"
echo "2. 优先级处理逻辑错误"  
echo "3. 缺少完整的后缀支持"
echo "4. Shell特定别名处理不一致"
echo
echo "建议的修复方案:"
echo "1. 添加 detect_platform() 函数"
echo "2. 重写别名加载逻辑，实现正确的优先级处理"
echo "3. 添加所有缺少的后缀支持"
echo "4. 为所有shell特定别名添加条件检查"