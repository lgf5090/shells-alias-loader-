#!/usr/bin/env fish
# 测试别名优先级规则的正确性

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

echo "=== 测试别名优先级规则 ==="
echo

# 根据文档要求的优先级规则：
# 特定SHELL(_BASH,_ZSH,_FISH,_PWSH,_NU) > 特定平台(_WSL,_MSYS,_MSYS2,_CYGWIN,_GIT_BASH) > 
# 平台(_LINUX,_MACOS,_WIN) > 通用平台(_UNIX,_WIN) > 无后缀

echo "--- 当前环境信息 ---"
set current_shell (detect_shell)
set current_platform (detect_platform)
echo "Shell: $current_shell"
echo "Platform: $current_platform"
echo

echo "--- 测试优先级规则 ---"

# 创建测试别名文件，包含所有优先级的别名
echo '# 优先级测试文件
test_cmd="base command"
test_cmd_UNIX="unix command"
test_cmd_LINUX="linux command"
test_cmd_MACOS="macos command"
test_cmd_WIN="win command"
test_cmd_BSD="bsd command"
test_cmd_WSL="wsl command"
test_cmd_CYGWIN="cygwin command"
test_cmd_MSYS="msys command"
test_cmd_MSYS2="msys2 command"
test_cmd_GITBASH="gitbash command"
test_cmd_GIT_BASH="git_bash command"
test_cmd_BASH="bash command"
test_cmd_ZSH="zsh command"
test_cmd_FISH="fish command"
test_cmd_PWSH="pwsh command"
test_cmd_NU="nu command"' > "$TMP_DIR/test_priority_complete.alias"

# 清理之前的别名
functions -e test_cmd 2>/dev/null

# 加载测试文件
load_alias_file "$TMP_DIR/test_priority_complete.alias" true

# 检查当前环境下的优先级是否正确
if functions -q test_cmd
    set actual_result (test_cmd 2>/dev/null || echo "error")
    
    # 根据当前环境确定期望结果
    set expected_result ""
    
    # 优先级顺序检查
    switch $current_shell
        case fish
            set expected_result "fish command"
        case zsh
            set expected_result "zsh command"
        case bash
            set expected_result "bash command"
        case pwsh
            set expected_result "pwsh command"
        case nu
            set expected_result "nu command"
        case '*'
            # 如果不是特定shell，检查平台优先级
            switch $current_platform
                case wsl
                    set expected_result "wsl command"
                case cygwin
                    set expected_result "cygwin command"
                case msys
                    set expected_result "msys command"
                case gitbash
                    set expected_result "gitbash command"
                case linux
                    set expected_result "linux command"
                case macos
                    set expected_result "macos command"
                case win
                    set expected_result "win command"
                case bsd
                    set expected_result "bsd command"
                case '*'
                    # 最后检查UNIX
                    switch $current_platform
                        case linux macos bsd wsl cygwin msys gitbash unix
                            set expected_result "unix command"
                        case '*'
                            set expected_result "base command"
                    end
            end
    end
    
    test_result "优先级规则 ($current_shell on $current_platform)" "$expected_result" "$actual_result"
else
    echo "✗ FAIL: test_cmd function not created"
    set -g TESTS_RUN (math $TESTS_RUN + 1)
    set -g TESTS_FAILED (math $TESTS_FAILED + 1)
end

echo

# 测试特定场景
echo "--- 测试特定优先级场景 ---"

# 场景1: 只有UNIX和base
echo '# 场景1: UNIX vs base
scenario1="base"
scenario1_UNIX="unix"' > "$TMP_DIR/test_scenario1.alias"

functions -e scenario1 2>/dev/null
load_alias_file "$TMP_DIR/test_scenario1.alias" true

if functions -q scenario1
    set result (scenario1)
    switch $current_platform
        case linux macos bsd wsl cygwin msys gitbash unix
            test_result "场景1: UNIX vs base" "unix" "$result"
        case '*'
            test_result "场景1: UNIX vs base" "base" "$result"
    end
end

# 场景2: Shell特定 vs 平台特定
echo '# 场景2: Shell vs Platform
scenario2="base"
scenario2_LINUX="linux"
scenario2_FISH="fish"' > "$TMP_DIR/test_scenario2.alias"

functions -e scenario2 2>/dev/null
load_alias_file "$TMP_DIR/test_scenario2.alias" true

if functions -q scenario2
    set result (scenario2)
    if test "$current_shell" = "fish"
        test_result "场景2: FISH vs LINUX" "fish" "$result"
    else if test "$current_platform" = "linux"
        test_result "场景2: FISH vs LINUX" "linux" "$result"
    else
        test_result "场景2: FISH vs LINUX" "base" "$result"
    end
end

# 场景3: 特定平台 vs 通用平台
echo '# 场景3: Specific vs Generic Platform
scenario3="base"
scenario3_UNIX="unix"
scenario3_WSL="wsl"' > "$TMP_DIR/test_scenario3.alias"

functions -e scenario3 2>/dev/null
load_alias_file "$TMP_DIR/test_scenario3.alias" true

if functions -q scenario3
    set result (scenario3)
    if test "$current_platform" = "wsl"
        test_result "场景3: WSL vs UNIX" "wsl" "$result"
    else
        switch $current_platform
            case linux macos bsd wsl cygwin msys gitbash unix
                test_result "场景3: WSL vs UNIX" "unix" "$result"
            case '*'
                test_result "场景3: WSL vs UNIX" "base" "$result"
        end
    end
end

echo

# 清理测试文件
rm -f "$TMP_DIR"/test_priority_complete.alias "$TMP_DIR"/test_scenario*.alias

# 输出测试结果
echo "=== 测试结果汇总 ==="
echo "总测试数: $TESTS_RUN"
echo "通过: $TESTS_PASSED"
echo "失败: $TESTS_FAILED"

if test $TESTS_FAILED -eq 0
    echo "✓ 所有优先级测试通过"
    exit 0
else
    echo "✗ 有 $TESTS_FAILED 个测试失败"
    exit 1
end