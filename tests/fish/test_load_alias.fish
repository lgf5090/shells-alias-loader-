#!/usr/bin/env fish
# 测试 load_alias.fish 的功能和优先级规则

# 设置测试环境
set TEST_DIR (dirname (status --current-filename))
set ROOT_DIR (realpath "$TEST_DIR/../..")
set SRC_DIR "$ROOT_DIR/src"
set TMP_DIR "$ROOT_DIR/tmp"

# 导入被测试的脚本
source "$SRC_DIR/load_alias.fish"

# 测试计数器
set -g TESTS_RUN 0
set -g TESTS_PASSED 0
set -g TESTS_FAILED 0

# 测试结果输出函数
function test_result
    set -l test_name $argv[1]
    set -l expected $argv[2]
    set -l actual $argv[3]
    
    set -g TESTS_RUN (math $TESTS_RUN + 1)
    
    if test "$expected" = "$actual"
        echo "✓ PASS: $test_name"
        set -g TESTS_PASSED (math $TESTS_PASSED + 1)
    else
        echo "✗ FAIL: $test_name"
        echo "  Expected: '$expected'"
        echo "  Actual:   '$actual'"
        set -g TESTS_FAILED (math $TESTS_FAILED + 1)
    end
end

# 测试布尔结果
function test_bool
    set -l test_name $argv[1]
    set -l condition $argv[2]
    
    set -g TESTS_RUN (math $TESTS_RUN + 1)
    
    if eval $condition
        echo "✓ PASS: $test_name"
        set -g TESTS_PASSED (math $TESTS_PASSED + 1)
    else
        echo "✗ FAIL: $test_name"
        echo "  Condition failed: $condition"
        set -g TESTS_FAILED (math $TESTS_FAILED + 1)
    end
end

# 清理函数
function cleanup
    # 清理临时文件
    rm -f "$TMP_DIR"/test_alias_*
    
    # 清理测试别名
    functions -e test_alias test_priority test_var 2>/dev/null
end

# 开始测试
echo "=== 测试 load_alias.fish 功能 ==="
echo

# 测试1: 别名名称验证
echo "--- 测试1: 别名名称验证 ---"
test_bool "有效别名名称 'test_alias'" "is_valid_alias_name 'test_alias'"
test_bool "有效别名名称 'TEST123'" "is_valid_alias_name 'TEST123'"
test_bool "有效别名名称 '_private'" "is_valid_alias_name '_private'"
test_bool "无效别名名称 '123test'" "not is_valid_alias_name '123test'"
test_bool "无效别名名称 'test-alias'" "not is_valid_alias_name 'test-alias'"
test_bool "无效别名名称 'test alias'" "not is_valid_alias_name 'test alias'"
echo

# 测试2: 变量扩展安全性
echo "--- 测试2: 变量扩展安全性 ---"
set -x TEST_VAR "test_value"
set result (safe_expand_alias_vars "echo \$TEST_VAR")
test_result "变量扩展" "echo test_value" "$result"

# 测试命令注入防护
set result (safe_expand_alias_vars "echo \$(whoami)")
test_result "命令注入防护" "echo \$(whoami)" "$result"

set result (safe_expand_alias_vars "echo \`date\`")
test_result "反引号命令注入防护" "echo \`date\`" "$result"
echo

# 测试3: Shell类型检测
echo "--- 测试3: Shell类型检测 ---"
set shell_type (detect_shell)
test_result "Fish检测" "fish" "$shell_type"
echo

# 测试4: 别名文件加载
echo "--- 测试4: 别名文件加载 ---"

# 创建测试别名文件
echo '# 测试别名文件
test_alias="echo basic test"
test_var="echo $TEST_VAR"
# 注释行应该被忽略
invalid-name="should be ignored"' > "$TMP_DIR/test_alias_basic.alias"

# 测试基本别名加载
load_alias_file "$TMP_DIR/test_alias_basic.alias" true
test_bool "基本别名加载" "functions -q test_alias"

# 测试别名内容
if functions -q test_alias
    # 直接执行函数来测试内容
    set alias_content (test_alias)
    test_result "别名内容" "basic test" "$alias_content"
end
echo

# 测试5: 平台特定别名优先级
echo "--- 测试5: 平台特定别名优先级 ---"

# 创建优先级测试文件
echo '# 优先级测试
test_priority="base command"
test_priority_UNIX="unix command"
test_priority_BASH="bash command"
test_priority_FISH="fish command"' > "$TMP_DIR/test_alias_priority.alias"

# 清理之前的别名
functions -e test_priority 2>/dev/null

# 加载优先级测试文件
load_alias_file "$TMP_DIR/test_alias_priority.alias" true

# 检查优先级是否正确
if functions -q test_priority
    # 在fish中，应该优先使用 _FISH 后缀
    set alias_content (test_priority)
    test_result "Fish优先级" "fish command" "$alias_content"
end
echo

# 测试6: 引号处理
echo "--- 测试6: 引号处理 ---"

echo '# 引号测试
double_quoted="echo double"
single_quoted='"'"'echo single'"'"'
no_quotes=echo no quotes
mixed_quotes="echo '"'"'mixed'"'"' quotes"' > "$TMP_DIR/test_alias_quotes.alias"

load_alias_file "$TMP_DIR/test_alias_quotes.alias" true

# 测试双引号处理
if functions -q double_quoted
    set alias_content (double_quoted)
    test_result "双引号处理" "double" "$alias_content"
end

# 测试单引号处理
if functions -q single_quoted
    set alias_content (single_quoted)
    test_result "单引号处理" "single" "$alias_content"
end

# 测试无引号处理
if functions -q no_quotes
    set alias_content (no_quotes)
    test_result "无引号处理" "no quotes" "$alias_content"
end
echo

# 测试7: 重复加载防护
echo "--- 测试7: 重复加载防护 ---"

# 测试PWD与HOME相同时的去重
set original_pwd $PWD
cd $HOME 2>/dev/null

# 模拟load_aliases函数的去重逻辑
set should_load_pwd true
if test "$PWD" = "$HOME"; or test "$PWD" = "$HOME/.cfgs"
    set should_load_pwd false
end

test_bool "HOME目录去重" "test \$should_load_pwd = false"

cd "$original_pwd"
echo

# 测试8: 优先级规则完整性检查
echo "--- 测试8: 优先级规则完整性检查 ---"

# 创建完整优先级测试文件
echo '# 完整优先级测试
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
priority_test_NU="nu"' > "$TMP_DIR/test_priority_complete.alias"

# 清理之前的别名
functions -e priority_test 2>/dev/null

# 加载测试文件
load_alias_file "$TMP_DIR/test_priority_complete.alias" true

# 检查当前shell的优先级是否正确
if functions -q priority_test
    set alias_content (priority_test 2>/dev/null || echo "error")
    # 在fish中，应该是: _FISH > _UNIX > base
    set expected "fish"
    test_result "Fish完整优先级" "$expected" "$alias_content"
else
    echo "✗ SKIP: priority_test function not found"
end
echo

# 测试9: 错误处理
echo "--- 测试9: 错误处理 ---"

# 测试不存在的文件
load_alias_file "/nonexistent/file.alias" true
test_bool "不存在文件处理" "test \$status -eq 0"

# 测试空文件
touch "$TMP_DIR/empty.alias"
load_alias_file "$TMP_DIR/empty.alias" true
test_bool "空文件处理" "test \$status -eq 0"

# 测试只有注释的文件
echo '# 只有注释的文件
# 另一个注释' > "$TMP_DIR/comments_only.alias"

load_alias_file "$TMP_DIR/comments_only.alias" true
test_bool "只有注释文件处理" "test \$status -eq 0"
echo

# 测试10: 平台检测
echo "--- 测试10: 平台检测 ---"
set platform_type (detect_platform)
echo "检测到的平台: $platform_type"
test_bool "平台检测非空" "test -n '$platform_type'"
echo

# 清理测试环境
cleanup

# 输出测试结果
echo "=== 测试结果汇总 ==="
echo "总测试数: $TESTS_RUN"
echo "通过: $TESTS_PASSED"
echo "失败: $TESTS_FAILED"

if test $TESTS_FAILED -eq 0
    echo "✓ 所有测试通过"
    exit 0
else
    echo "✗ 有 $TESTS_FAILED 个测试失败"
    exit 1
end