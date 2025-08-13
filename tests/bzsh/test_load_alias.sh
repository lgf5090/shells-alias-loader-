#!/usr/bin/env bash
# 测试 load_alias.sh 的功能和优先级规则

# 设置测试环境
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

# 清理函数
cleanup() {
    # 清理临时文件
    rm -f "$TMP_DIR"/test_alias_*
    
    # 清理测试别名
    unalias test_alias 2>/dev/null || true
    unalias test_priority 2>/dev/null || true
    unalias test_var 2>/dev/null || true
}

# 开始测试
echo "=== 测试 load_alias.sh 功能 ==="
echo

# 测试1: 别名名称验证
echo "--- 测试1: 别名名称验证 ---"
test_bool "有效别名名称 'test_alias'" "is_valid_alias_name 'test_alias'"
test_bool "有效别名名称 'TEST123'" "is_valid_alias_name 'TEST123'"
test_bool "有效别名名称 '_private'" "is_valid_alias_name '_private'"
test_bool "无效别名名称 '123test'" "! is_valid_alias_name '123test'"
test_bool "无效别名名称 'test-alias'" "! is_valid_alias_name 'test-alias'"
test_bool "无效别名名称 'test alias'" "! is_valid_alias_name 'test alias'"
echo

# 测试2: 变量扩展安全性
echo "--- 测试2: 变量扩展安全性 ---"
export TEST_VAR="test_value"
result=$(safe_expand_alias_vars "echo \$TEST_VAR")
test_result "变量扩展" "echo test_value" "$result"

# 测试命令注入防护
result=$(safe_expand_alias_vars "echo \$(whoami)")
test_result "命令注入防护" "echo \$(whoami)" "$result"

result=$(safe_expand_alias_vars "echo \`date\`")
test_result "反引号命令注入防护" "echo \`date\`" "$result"
echo

# 测试3: Shell类型检测
echo "--- 测试3: Shell类型检测 ---"
shell_type=$(detect_shell)
if [[ -n "$BASH_VERSION" ]]; then
    test_result "Bash检测" "bash" "$shell_type"
elif [[ -n "$ZSH_VERSION" ]]; then
    test_result "Zsh检测" "zsh" "$shell_type"
else
    test_result "未知Shell检测" "unknown" "$shell_type"
fi
echo# 测试4: 别名
文件加载
echo "--- 测试4: 别名文件加载 ---"

# 创建测试别名文件
cat > "$TMP_DIR/test_alias_basic.alias" << 'EOF'
# 测试别名文件
test_alias="echo basic test"
test_var="echo $TEST_VAR"
# 注释行应该被忽略
invalid-name="should be ignored"
EOF

# 测试基本别名加载
load_alias_file "$TMP_DIR/test_alias_basic.alias" true
test_bool "基本别名加载" "alias_exists 'test_alias'"

# 测试别名内容
if alias_exists 'test_alias'; then
    alias_content=$(alias test_alias | sed "s/alias test_alias='//;s/'$//")
    test_result "别名内容" "echo basic test" "$alias_content"
fi
echo

# 测试5: 平台特定别名优先级
echo "--- 测试5: 平台特定别名优先级 ---"

# 创建优先级测试文件
cat > "$TMP_DIR/test_alias_priority.alias" << 'EOF'
# 优先级测试
test_priority="base command"
test_priority_UNIX="unix command"
test_priority_BASH="bash command"
test_priority_ZSH="zsh command"
EOF

# 清理之前的别名
unalias test_priority 2>/dev/null || true

# 加载优先级测试文件
load_alias_file "$TMP_DIR/test_alias_priority.alias" true

# 检查优先级是否正确
if alias_exists 'test_priority'; then
    alias_content=$(alias test_priority | sed "s/alias test_priority='//;s/'$//")
    
    # 在bash中，应该优先使用 _BASH 后缀
    if [[ -n "$BASH_VERSION" ]]; then
        test_result "Bash优先级" "bash command" "$alias_content"
    elif [[ -n "$ZSH_VERSION" ]]; then
        test_result "Zsh优先级" "zsh command" "$alias_content"
    else
        # 其他shell应该使用UNIX后缀
        test_result "Unix优先级" "unix command" "$alias_content"
    fi
fi
echo

# 测试6: 文件验证功能
echo "--- 测试6: 文件验证功能 ---"

# 创建有效的别名文件
cat > "$TMP_DIR/test_alias_valid.alias" << 'EOF'
# 有效的别名文件
valid_alias="echo valid"
another_alias="ls -la"
EOF

# 创建无效的别名文件
cat > "$TMP_DIR/test_alias_invalid.alias" << 'EOF'
# 无效的别名文件
123invalid="should fail"
valid_alias="echo valid"
no_equals_sign
EOF

# 测试有效文件验证
validate_alias_file "$TMP_DIR/test_alias_valid.alias" > /dev/null 2>&1
test_bool "有效文件验证通过" "[[ $? -eq 0 ]]"

# 测试无效文件验证
validate_alias_file "$TMP_DIR/test_alias_invalid.alias" > /dev/null 2>&1
test_bool "无效文件验证失败" "[[ $? -ne 0 ]]"
echo

# 测试7: 引号处理
echo "--- 测试7: 引号处理 ---"

cat > "$TMP_DIR/test_alias_quotes.alias" << 'EOF'
# 引号测试
double_quoted="echo double"
single_quoted='echo single'
no_quotes=echo no quotes
mixed_quotes="echo 'mixed' quotes"
EOF

load_alias_file "$TMP_DIR/test_alias_quotes.alias" true

# 测试双引号处理
if alias_exists 'double_quoted'; then
    alias_content=$(alias double_quoted | sed "s/alias double_quoted='//;s/'$//")
    test_result "双引号处理" "echo double" "$alias_content"
fi

# 测试单引号处理
if alias_exists 'single_quoted'; then
    alias_content=$(alias single_quoted | sed "s/alias single_quoted='//;s/'$//")
    test_result "单引号处理" "echo single" "$alias_content"
fi

# 测试无引号处理
if alias_exists 'no_quotes'; then
    alias_content=$(alias no_quotes | sed "s/alias no_quotes='//;s/'$//")
    test_result "无引号处理" "echo no quotes" "$alias_content"
fi
echo

# 测试8: 重复加载防护
echo "--- 测试8: 重复加载防护 ---"

# 测试PWD与HOME相同时的去重
original_pwd="$PWD"
cd "$HOME" 2>/dev/null || true

# 模拟load_aliases函数的去重逻辑
should_load_pwd=true
if [[ "$PWD" == "$HOME" ]] || [[ "$PWD" == "$HOME/.cfgs" ]]; then
    should_load_pwd=false
fi

test_bool "HOME目录去重" "[[ \$should_load_pwd == false ]]"

cd "$original_pwd"
echo# 测试9:
 优先级规则完整性检查
echo "--- 测试9: 优先级规则完整性检查 ---"

# 创建完整优先级测试文件
cat > "$TMP_DIR/test_priority_complete.alias" << 'EOF'
# 完整优先级测试
priority_test="base"
priority_test_UNIX="unix"
priority_test_LINUX="linux"
priority_test_MACOS="macos"
priority_test_WIN="win"
priority_test_WSL="wsl"
priority_test_CYGWIN="cygwin"
priority_test_MSYS="msys"
priority_test_GITBASH="gitbash"
priority_test_BSD="bsd"
priority_test_BASH="bash"
priority_test_ZSH="zsh"
priority_test_FISH="fish"
priority_test_PWSH="pwsh"
priority_test_NU="nu"
EOF

# 清理之前的别名
unalias priority_test 2>/dev/null || true

# 加载测试文件
load_alias_file "$TMP_DIR/test_priority_complete.alias" true

# 检查当前shell的优先级是否正确
if alias_exists 'priority_test'; then
    alias_content=$(alias priority_test | sed "s/alias priority_test='//;s/'$//")
    
    if [[ -n "$BASH_VERSION" ]]; then
        # 在bash中，应该是: _BASH > _UNIX > base
        expected="bash"
        test_result "Bash完整优先级" "$expected" "$alias_content"
    elif [[ -n "$ZSH_VERSION" ]]; then
        # 在zsh中，应该是: _ZSH > _UNIX > base
        expected="zsh"
        test_result "Zsh完整优先级" "$expected" "$alias_content"
    else
        # 其他情况应该使用UNIX
        expected="unix"
        test_result "Unix完整优先级" "$expected" "$alias_content"
    fi
fi
echo

# 测试10: 错误处理
echo "--- 测试10: 错误处理 ---"

# 测试不存在的文件
load_alias_file "/nonexistent/file.alias" true
test_bool "不存在文件处理" "[[ $? -eq 0 ]]"

# 测试空文件
touch "$TMP_DIR/empty.alias"
load_alias_file "$TMP_DIR/empty.alias" true
test_bool "空文件处理" "[[ $? -eq 0 ]]"

# 测试只有注释的文件
cat > "$TMP_DIR/comments_only.alias" << 'EOF'
# 只有注释的文件
# 另一个注释
EOF

load_alias_file "$TMP_DIR/comments_only.alias" true
test_bool "只有注释文件处理" "[[ $? -eq 0 ]]"
echo

# 测试11: 代码问题检查
echo "--- 测试11: 代码问题检查 ---"

# 检查优先级实现问题
echo "检查当前代码的优先级实现问题："

# 问题1: 缺少平台检测
echo "  问题1: 代码中缺少平台检测逻辑"
echo "    当前只处理了 _UNIX, _BASH, _ZSH 后缀"
echo "    缺少 _LINUX, _MACOS, _WIN, _WSL, _CYGWIN, _MSYS, _GITBASH, _BSD 等平台检测"

# 问题2: 优先级顺序错误
echo "  问题2: 优先级顺序实现不正确"
echo "    当前代码按文件顺序处理，后面的会覆盖前面的"
echo "    应该按优先级从低到高处理，或者收集所有候选项后选择最高优先级"

# 问题3: ZSH特定处理有条件限制
echo "  问题3: ZSH别名只在ZSH环境中处理"
echo "    这是正确的，但其他shell特定别名也应该有类似限制"

# 问题4: 缺少平台检测函数
echo "  问题4: 缺少平台检测函数"
echo "    需要添加detect_platform函数来识别当前运行平台"

echo

# 清理测试环境
cleanup

# 输出测试结果
echo "=== 测试结果汇总 ==="
echo "总测试数: $TESTS_RUN"
echo "通过: $TESTS_PASSED"
echo "失败: $TESTS_FAILED"

if [[ $TESTS_FAILED -eq 0 ]]; then
    echo "✓ 所有测试通过"
    exit 0
else
    echo "✗ 有 $TESTS_FAILED 个测试失败"
    exit 1
fi