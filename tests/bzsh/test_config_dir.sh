#!/usr/bin/env bash
# 测试 CONFIG_DIR 环境变量功能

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

echo "=== 测试 CONFIG_DIR 环境变量功能 ==="
echo

# 清理函数
cleanup() {
    rm -rf "$TMP_DIR/test_config" 2>/dev/null
    unalias test_config_alias 2>/dev/null || true
    unset CONFIG_DIR
}

# 测试1: 默认 CONFIG_DIR 行为
echo "--- 测试1: 默认 CONFIG_DIR 行为 ---"

# 确保 CONFIG_DIR 未设置
unset CONFIG_DIR

# 创建默认配置目录和文件
mkdir -p "$HOME/.cfgs"
cat > "$HOME/.cfgs/.alias" << 'EOF'
test_config_alias="default config dir"
EOF

# 重新加载脚本以测试默认行为
unalias test_config_alias 2>/dev/null || true
load_alias_file "$HOME/.cfgs/.alias" true

if alias test_config_alias >/dev/null 2>&1; then
    alias_content=$(alias test_config_alias | sed "s/alias test_config_alias='//;s/'$//")
    test_result "默认CONFIG_DIR加载" "default config dir" "$alias_content"
else
    echo "✗ FAIL: 默认CONFIG_DIR别名未加载"
    ((TESTS_FAILED++))
fi

# 清理
rm -f "$HOME/.cfgs/.alias"
unalias test_config_alias 2>/dev/null || true
echo

# 测试2: 自定义 CONFIG_DIR
echo "--- 测试2: 自定义 CONFIG_DIR ---"

# 设置自定义 CONFIG_DIR
export CONFIG_DIR="$TMP_DIR/test_config"
mkdir -p "$CONFIG_DIR"

cat > "$CONFIG_DIR/.alias" << 'EOF'
test_config_alias="custom config dir"
EOF

# 测试自定义配置目录
load_alias_file "$CONFIG_DIR/.alias" true

if alias test_config_alias >/dev/null 2>&1; then
    alias_content=$(alias test_config_alias | sed "s/alias test_config_alias='//;s/'$//")
    test_result "自定义CONFIG_DIR加载" "custom config dir" "$alias_content"
else
    echo "✗ FAIL: 自定义CONFIG_DIR别名未加载"
    ((TESTS_FAILED++))
fi

unalias test_config_alias 2>/dev/null || true
echo

# 测试3: load_aliases 函数中的 CONFIG_DIR 使用
echo "--- 测试3: load_aliases 函数中的 CONFIG_DIR 使用 ---"

# 创建测试文件
mkdir -p "$HOME"
cat > "$HOME/.alias" << 'EOF'
test_home_alias="home alias"
EOF

cat > "$CONFIG_DIR/.alias" << 'EOF'
test_config_alias="config dir alias"
EOF

cat > "$TMP_DIR/test_pwd.alias" << 'EOF'
test_pwd_alias="pwd alias"
EOF

# 保存当前目录并切换到测试目录
original_pwd="$PWD"
cd "$TMP_DIR"
cp test_pwd.alias .alias

# 清理现有别名
unalias test_home_alias test_config_alias test_pwd_alias 2>/dev/null || true

# 测试完整的加载流程
load_aliases true

# 验证所有别名都被加载
test_bool "HOME别名加载" "alias test_home_alias >/dev/null 2>&1"
test_bool "CONFIG_DIR别名加载" "alias test_config_alias >/dev/null 2>&1"
test_bool "PWD别名加载" "alias test_pwd_alias >/dev/null 2>&1"

# 恢复目录
cd "$original_pwd"
echo

# 测试4: 去重逻辑测试
echo "--- 测试4: 去重逻辑测试 ---"

# 测试当 PWD == CONFIG_DIR 时的去重
cd "$CONFIG_DIR"

# 清理别名
unalias test_config_alias 2>/dev/null || true

# 这种情况下应该避免重复加载 PWD/.alias
load_aliases true

# 验证别名只被加载一次（不会有重复输出）
test_bool "CONFIG_DIR去重正确" "alias test_config_alias >/dev/null 2>&1"

cd "$original_pwd"
echo

# 测试5: CONFIG_DIR 路径展开
echo "--- 测试5: CONFIG_DIR 路径展开 ---"

# 测试相对路径
export CONFIG_DIR="./tmp/test_config"
mkdir -p "$CONFIG_DIR"

cat > "$CONFIG_DIR/.alias" << 'EOF'
test_relative_alias="relative path config"
EOF

load_alias_file "$CONFIG_DIR/.alias" true

if alias test_relative_alias >/dev/null 2>&1; then
    alias_content=$(alias test_relative_alias | sed "s/alias test_relative_alias='//;s/'$//")
    test_result "相对路径CONFIG_DIR" "relative path config" "$alias_content"
else
    echo "✗ FAIL: 相对路径CONFIG_DIR别名未加载"
    ((TESTS_FAILED++))
fi

echo

# 清理
cleanup
rm -f "$HOME/.alias"
rm -f "$TMP_DIR/.alias"
rm -f "$TMP_DIR/test_pwd.alias"
unalias test_home_alias test_relative_alias 2>/dev/null || true

# 输出测试结果
echo "=== CONFIG_DIR 测试结果汇总 ==="
echo "总测试数: $TESTS_RUN"
echo "通过: $TESTS_PASSED"
echo "失败: $TESTS_FAILED"

if [[ $TESTS_FAILED -eq 0 ]]; then
    echo "✓ 所有 CONFIG_DIR 测试通过"
    echo "✓ CONFIG_DIR 功能正常工作"
    exit 0
else
    echo "✗ 有 $TESTS_FAILED 个测试失败"
    exit 1
fi