# 测试别名优先级规则的正确性

let test_dir = ($env.PWD | path join "tests" "nushell")
let root_dir = ($test_dir | path join ".." "..")
let src_dir = ($root_dir | path join "src")
let tmp_dir = ($root_dir | path join "tmp")

# 确保tmp目录存在
mkdir $tmp_dir

# 导入被测试的脚本
source ($src_dir | path join "load_alias.nu")

# 测试计数器
mut tests_run = 0
mut tests_passed = 0
mut tests_failed = 0

# 测试结果输出函数
def test_result [test_name: string, expected: string, actual: string] {
    $tests_run = ($tests_run + 1)
    
    if ($expected == $actual) {
        print $"✓ PASS: ($test_name)"
        $tests_passed = ($tests_passed + 1)
    } else {
        print $"✗ FAIL: ($test_name)"
        print $"  Expected: '($expected)'"
        print $"  Actual:   '($actual)'"
        $tests_failed = ($tests_failed + 1)
    }
}

def test_bool_result [test_name: string, expected: bool, actual: bool] {
    $tests_run = ($tests_run + 1)
    
    if ($expected == $actual) {
        print $"✓ PASS: ($test_name)"
        $tests_passed = ($tests_passed + 1)
    } else {
        print $"✗ FAIL: ($test_name)"
        print $"  Expected: ($expected)"
        print $"  Actual:   ($actual)"
        $tests_failed = ($tests_failed + 1)
    }
}

print "=== 测试别名优先级规则 ==="
print ""

# 根据文档要求的优先级规则：
# 特定SHELL(_NU, _NUSHELL) > 特定平台(_WSL) > 
# 平台(_LINUX,_MACOS,_WINDOWS) > 通用平台(_UNIX) > 无后缀

print "--- 当前环境信息 ---"
let current_platform = (detect_platform)
print $"Platform: ($current_platform)"
print ""

print "--- 测试优先级规则 ---"

# 创建测试别名文件，包含所有优先级的别名
let priority_content = "# 优先级测试文件
test_cmd=\"base command\"
test_cmd_UNIX=\"unix command\"
test_cmd_LINUX=\"linux command\"
test_cmd_MACOS=\"macos command\"
test_cmd_WINDOWS=\"windows command\"
test_cmd_WSL=\"wsl command\"
test_cmd_NU=\"nushell command\"
"

let test_file = ($tmp_dir | path join "test_priority_complete.alias")
$priority_content | save $test_file

# 解析测试文件
let candidates = (parse_alias_file $test_file)

# 检查当前环境下的优先级是否正确
let processed_candidates = (process_candidates $candidates)

# Nushell特定应该总是最高优先级
let nu_func = ($processed_candidates | where {|f| $f | str contains "def test_cmd"})
if ($nu_func | length) > 0 {
    let func_content = ($nu_func | first)
    if ($func_content | str contains "nushell command") {
        test_result "优先级规则 (Nushell特定)" "nushell command found" "nushell command found"
    } else {
        test_result "优先级规则 (Nushell特定)" "nushell command" "other command"
    }
} else {
    test_result "优先级规则 (Nushell特定)" "function created" "no function"
}

print ""

# 测试特定场景
print "--- 测试特定优先级场景 ---"

# 场景1: 只有UNIX和base
let scenario1_content = "# 场景1: UNIX vs base
scenario1=\"base\"
scenario1_UNIX=\"unix\"
"

let scenario1_file = ($tmp_dir | path join "test_scenario1.alias")
$scenario1_content | save $scenario1_file

let scenario1_candidates = (parse_alias_file $scenario1_file)
let scenario1_functions = (process_candidates $scenario1_candidates)

let scenario1_func = ($scenario1_functions | where {|f| $f | str contains "def scenario1"})
if ($scenario1_func | length) > 0 {
    let func_content = ($scenario1_func | first)
    let expected = if ($current_platform in ["linux", "macos", "wsl", "unix", "bsd"]) {
        "unix"
    } else {
        "base"
    }
    
    if ($func_content | str contains $expected) {
        test_result "场景1: UNIX vs base" $expected $expected
    } else {
        test_result "场景1: UNIX vs base" $expected "other"
    }
}

# 场景2: Nushell特定 vs 平台特定
let scenario2_content = "# 场景2: Nushell vs Platform
scenario2=\"base\"
scenario2_LINUX=\"linux\"
scenario2_NU=\"nushell\"
"

let scenario2_file = ($tmp_dir | path join "test_scenario2.alias")
$scenario2_content | save $scenario2_file

let scenario2_candidates = (parse_alias_file $scenario2_file)
let scenario2_functions = (process_candidates $scenario2_candidates)

let scenario2_func = ($scenario2_functions | where {|f| $f | str contains "def scenario2"})
if ($scenario2_func | length) > 0 {
    let func_content = ($scenario2_func | first)
    # Nushell特定总是优先
    if ($func_content | str contains "nushell") {
        test_result "场景2: NU vs LINUX" "nushell" "nushell"
    } else {
        test_result "场景2: NU vs LINUX" "nushell" "other"
    }
}

# 场景3: 特定平台 vs 通用平台
let scenario3_content = "# 场景3: Specific vs Generic Platform
scenario3=\"base\"
scenario3_UNIX=\"unix\"
scenario3_WSL=\"wsl\"
"

let scenario3_file = ($tmp_dir | path join "test_scenario3.alias")
$scenario3_content | save $scenario3_file

let scenario3_candidates = (parse_alias_file $scenario3_file)
let scenario3_functions = (process_candidates $scenario3_candidates)

let scenario3_func = ($scenario3_functions | where {|f| $f | str contains "def scenario3"})
if ($scenario3_func | length) > 0 {
    let func_content = ($scenario3_func | first)
    let expected = if ($current_platform == "wsl") {
        "wsl"
    } else if ($current_platform in ["linux", "macos", "wsl", "unix", "bsd"]) {
        "unix"
    } else {
        "base"
    }
    
    if ($func_content | str contains $expected) {
        test_result "场景3: WSL vs UNIX" $expected $expected
    } else {
        test_result "场景3: WSL vs UNIX" $expected "other"
    }
}

print ""

# 清理测试文件
rm -f ($tmp_dir | path join "test_priority_complete.alias")
rm -f ($tmp_dir | path join "test_scenario*.alias")

# 输出测试结果
print "=== 测试结果汇总 ==="
print $"总测试数: ($tests_run)"
print $"通过: ($tests_passed)"
print $"失败: ($tests_failed)"

if ($tests_failed == 0) {
    print "✓ 所有优先级测试通过"
} else {
    print $"✗ 有 ($tests_failed) 个测试失败"
}