#!/usr/bin/env bash
# 测试修复后的优先级功能

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$TEST_DIR/../.." && pwd)"
SRC_DIR="$ROOT_DIR/src"
TMP_DIR="$ROOT_DIR/tmp"

# 导入修复后的脚本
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

# 测试布尔结果
test_bool() {
    local test_name="$1"
    local condition="$2"
    
    ((TESTS_RUN++))
    
    if eval "$condition"; then
        echo "✓ PASS: $test_name"
        ((TESTS_PASSED++))
    else
        echo "✗ FAIL: $test_name"
        echo "  Condition failed: $condition"
        ((TESTS_FAILED++))
    fi
}

echo "=== 测试修复后的优先级功能 ==="
echo

# 测试1: 新增的平台检测功能
echo "--- 测试1: 平台检测功能 ---"
platform=$(detect_platform)
echo "检测到的平台: $platform"
test_bool "平台检测返回值不为空" "[[ -n '$platform' ]]"
echo

# 测试2: 改进的Shell检测功能
echo "--- 测试2: Shell检测功能 ---"
shell=$(detect_shell)
echo "检测到的Shell: $shell"
test_bool "Shell检测返回值不为空" "[[ -n '$shell' ]]"
echo

# 测试3: 优先级计算功能
echo "--- 测试3: 优先级计算功能 ---"
current_shell=$(detect_shell)
current_platform=$(detect_platform)

# 测试不同后缀的优先级
priority_base=$(get_alias_priority "test_cmd" "$current_shell" "$current_platform")
priority_unix=$(get_alias_priority "test_cmd_UNIX" "$current_shell" "$current_platform")
priority_shell=$(get_alias_priority "test_cmd_${current_shell^^}" "$current_shell" "$current_platform")

echo "优先级测试结果:"
echo "  test_cmd: $priority_base"
echo "  test_cmd_UNIX: $priority_unix"
echo "  test_cmd_${current_shell^^}: $priority_shell"

test_bool "基础别名优先级最低" "[[ $priority_base -lt $priority_unix ]]"
test_bool "Shell特定别名优先级最高" "[[ $priority_shell -gt $priority_unix ]]"
echo

# 测试4: 完整的优先级处理
echo "--- 测试4: 完整的优先级处理 ---"

# 创建测试别名文件
cat > "$TMP_DIR/test_priority_fixed.alias" << 'EOF'
# 优先级测试文件
priority_test="base command"
priority_test_UNIX="unix command"
priority_test_LINUX="linux command"
priority_test_MACOS="macos command"
priority_test_WIN="win command"
priority_test_WSL="wsl command"
priority_test_CYGWIN="cygwin command"
priority_test_MSYS="msys command"
priority_test_GITBASH="gitbash command"
priority_test_BSD="bsd command"
priority_test_BASH="bash command"
priority_test_ZSH="zsh command"
priority_test_FISH="fish command"
priority_test_PWSH="pwsh command"
priority_test_NU="nu command"
EOF

# 清理之前的别名
unalias priority_test 2>/dev/null || true

# 加载测试文件
load_alias_file "$TMP_DIR/test_priority_fixed.alias" true

# 检查结果
if alias_exists 'priority_test'; then
    alias_content=$(alias priority_test | sed "s/alias priority_test='//;s/'$//")
    echo "选择的别名内容: $alias_content"
    
    # 根据当前环境验证优先级
    if [[ "$current_shell" == "bash" ]]; then
        test_result "Bash环境优先级" "bash command" "$alias_content"
    elif [[ "$current_shell" == "zsh" ]]; then
        test_result "Zsh环境优先级" "zsh command" "$alias_content"
    else
        # 其他shell应该选择平台或UNIX
        case "$current_platform" in
            linux)
                expected="linux command"
                ;;
            macos)
                expected="macos command"
                ;;
            bsd)
                expected="bsd command"
                ;;
            wsl)
                expected="wsl command"
                ;;
            *)
                expected="unix command"
                ;;
        esac
        test_result "其他环境优先级" "$expected" "$alias_content"
    fi
else
    echo "✗ FAIL: 别名未加载"
    ((TESTS_FAILED++))
fi
echo

# 测试5: 多个别名的优先级处理
echo "--- 测试5: 多个别名的优先级处理 ---"

cat > "$TMP_DIR/test_multiple_aliases.alias" << 'EOF'
# 多个别名测试
ls_test="base ls"
ls_test_UNIX="unix ls"
ls_test_BASH="bash ls"

grep_test="base grep"
grep_test_UNIX="unix grep"
grep_test_LINUX="linux grep"

cd_test="base cd"
cd_test_ZSH="zsh cd"
EOF

# 清理之前的别名
unalias ls_test grep_test cd_test 2>/dev/null || true

# 加载测试文件
load_alias_file "$TMP_DIR/test_multiple_aliases.alias" true

# 检查ls_test
if alias_exists 'ls_test'; then
    alias_content=$(alias ls_test | sed "s/alias ls_test='//;s/'$//")
    if [[ "$current_shell" == "bash" ]]; then
        test_result "ls_test在Bash中的优先级" "bash ls" "$alias_content"
    else
        test_result "ls_test在其他Shell中的优先级" "unix ls" "$alias_content"
    fi
fi

# 检查grep_test
if alias_exists 'grep_test'; then
    alias_content=$(alias grep_test | sed "s/alias grep_test='//;s/'$//")
    if [[ "$current_platform" == "linux" ]]; then
        test_result "grep_test在Linux中的优先级" "linux grep" "$alias_content"
    else
        test_result "grep_test在其他平台中的优先级" "unix grep" "$alias_content"
    fi
fi

# 检查cd_test
if alias_exists 'cd_test'; then
    alias_content=$(alias cd_test | sed "s/alias cd_test='//;s/'$//")
    if [[ "$current_shell" == "zsh" ]]; then
        test_result "cd_test在Zsh中的优先级" "zsh cd" "$alias_content"
    else
        test_result "cd_test在其他Shell中的优先级" "base cd" "$alias_content"
    fi
fi
echo

# 测试6: 无效后缀处理
echo "--- 测试6: 无效后缀处理 ---"

cat > "$TMP_DIR/test_invalid_suffix.alias" << 'EOF'
# 无效后缀测试
test_invalid="base command"
test_invalid_INVALID="invalid suffix"
test_invalid_UNKNOWN="unknown suffix"
EOF

# 清理之前的别名
unalias test_invalid 2>/dev/null || true

# 加载测试文件
load_alias_file "$TMP_DIR/test_invalid_suffix.alias" true

# 检查结果 - 应该选择基础��名
if alias_exists 'test_invalid'; then
    alias_content=$(alias test_invalid | sed "s/alias test_invalid='//;s/'$//")
    test_result "无效后缀处理" "base command" "$alias_content"
fi
echo

# 清理测试文件
rm -f "$TMP_DIR"/test_priority_fixed.alias
rm -f "$TMP_DIR"/test_multiple_aliases.alias
rm -f "$TMP_DIR"/test_invalid_suffix.alias

# 清理测试别名
unalias priority_test ls_test grep_test cd_test test_invalid 2>/dev/null || true

# 输出测试结果
echo "=== 修复验证测试结果 ==="
echo "总测试数: $TESTS_RUN"
echo "通过: $TESTS_PASSED"
echo "失败: $TESTS_FAILED"

if [[ $TESTS_FAILED -eq 0 ]]; then
    echo "✓ 所有修复验证测试通过"
    echo "✓ 优先级功能已正确实现"
    exit 0
else
    echo "✗ 有 $TESTS_FAILED 个测试失败"
    echo "✗ 需要进一步修复"
    exit 1
fi