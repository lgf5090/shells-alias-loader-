# Nushell别名加载器完整测试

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

print "=== Nushell别名加载器完整测试 ==="
print ""

# 测试1: 平台检测功能
print "--- 测试1: 平台检测功能 ---"
let platform = (detect_platform)
let valid_platforms = ["windows", "linux", "macos", "wsl", "unix", "cygwin", "msys", "gitbash", "bsd", "win"]
test_bool_result "平台检测返回有效值" true ($platform in $valid_platforms)
print $"检测到的平台: ($platform)"
print ""

# 测试2: 名称验证功能
print "--- 测试2: 名称验证功能 ---"
test_bool_result "有效名称" true (is_valid_name "valid_name")
test_bool_result "空字符串" false (is_valid_name "")
test_bool_result "包含空格" false (is_valid_name "invalid name")
print ""

# 测试3: 变量展开功能
print "--- 测试3: 变量展开功能 ---"
let test_path = "$HOME/test/path"
let expanded = (expand_variables $test_path)
let expected = ($env.HOME | path join "test" "path")
test_result "HOME变量展开" $expected $expanded

let no_var_path = "/absolute/path"
let no_expansion = (expand_variables $no_var_path)
test_result "无变量路径保持不变" $no_var_path $no_expansion
print ""

# 测试4: 优先级获取功能
print "--- 测试4: 优先级获取功能 ---"
let priority_nu = (get_priority "test_NU" $platform)
test_result "Nushell特定优先级" "105" ($priority_nu.priority | into string)

let priority_unix = (get_priority "test_UNIX" $platform)
let expected_unix_priority = if ($platform in ["linux", "macos", "wsl", "unix", "bsd"]) { "45" } else { "0" }
test_result "UNIX优先级" $expected_unix_priority ($priority_unix.priority | into string)

let priority_base = (get_priority "test" $platform)
test_result "基础优先级" "10" ($priority_base.priority | into string)
print ""

# 测试5: 函数生成功能
print "--- 测试5: 函数生成功能 ---"
let simple_func = (generate_nu_function "test_basic" "echo")
test_bool_result "简单函数包含def" true ($simple_func | str contains "def test_basic")

let complex_func = (generate_nu_function "test_pipe" "ls | head -5")
test_bool_result "复杂函数使用nu -c" true ($complex_func | str contains "nu -c")

let args_func = (generate_nu_function "test_args" "echo hello")
test_bool_result "函数包含参数处理" true ($args_func | str contains "args: string")
print ""

# 测试6: 文件解析和加载
print "--- 测试6: 文件解析和加载 ---"

# 创建测试别名文件
let test_alias_content = "# 测试别名文件
ll=\"ls -la\"
grep_color=\"grep --color=always\"
test_var=\"echo $HOME\"

# 平台特定别名
ls_WINDOWS=\"dir\"
ls_LINUX=\"ls --color=auto\"
ls_NU=\"ls\"

# 带引号的别名
quoted_single='echo \"single quotes\"'
quoted_double=\"echo 'double quotes'\"

# 空行和注释应该被忽略

empty_command=\"\"
"

let test_alias_file = ($tmp_dir | path join "test_complete.alias")
$test_alias_content | save $test_alias_file

# 解析别名文件
let candidates = (parse_alias_file $test_alias_file)
test_bool_result "别名文件解析成功" true (($candidates | length) > 0)

# 测试加载的别名数量
let functions = (process_candidates $candidates)
test_bool_result "生成函数数量正确" true (($functions | length) > 0)

# 测试平台特定优先级
let ls_candidates = ($candidates | where base_name == "ls")
if ($ls_candidates | length) > 0 {
    let ls_candidate = ($ls_candidates | first)
    # Nushell特定应该优先
    test_result "Nushell特定别名优先级" "ls" $ls_candidate.command
} else {
    test_bool_result "ls别名候选项存在" true false
}

print ""

# 测试7: 完整加载流程
print "--- 测试7: 完整加载流程 ---"

# 创建测试配置目录和文件
let test_config_dir = ($tmp_dir | path join "test_config")
mkdir $test_config_dir

let home_alias_file = ($env.HOME | path join ".alias")
let config_alias_file = ($test_config_dir | path join ".alias")

# 备份现有文件（如果存在）
let home_backup = if ($home_alias_file | path exists) {
    open $home_alias_file
} else {
    null
}

let config_backup = if ($config_alias_file | path exists) {
    open $config_alias_file
} else {
    null
}

# 创建测试文件
"home_alias=\"from home\"" | save $home_alias_file
"config_alias=\"from config\"" | save $config_alias_file

# 设置CONFIG_DIR环境变量
let old_config_dir = ($env.CONFIG_DIR? | default "")
$env.CONFIG_DIR = $test_config_dir

# 测试主加载函数
try {
    load_nushell_aliases --silent=true
    test_bool_result "主加载函数执行成功" true true
    
    # 检查是否生成了autoload文件
    let autoload_file = ($env.HOME | path join ".config" "nushell" "autoload" "alias.nu")
    test_bool_result "生成autoload文件" true ($autoload_file | path exists)
    
    if ($autoload_file | path exists) {
        let content = (open $autoload_file)
        test_bool_result "autoload文件包含函数" true ($content | str contains "def home_alias")
    }
} catch { |e|
    test_bool_result "主加载函数执行成功" true false
    print $"  错误: ($e.msg)"
}

# 恢复环境
if ($old_config_dir | is-not-empty) {
    $env.CONFIG_DIR = $old_config_dir
} else {
    hide-env CONFIG_DIR
}

# 恢复备份文件或删除测试文件
if ($home_backup != null) {
    $home_backup | save $home_alias_file
} else {
    rm -f $home_alias_file
}

if ($config_backup != null) {
    $config_backup | save $config_alias_file
} else {
    rm -f $config_alias_file
}

# 清理测试配置目录
rm -rf $test_config_dir

print ""

# 测试8: 环境变量控制
print "--- 测试8: 环境变量控制 ---"

# 测试VERBOSE模式
let old_verbose = ($env.LOAD_ALIAS_VERBOSE? | default "")
let old_debug = ($env.LOAD_ALIAS_DEBUG? | default "")

$env.LOAD_ALIAS_VERBOSE = "true"
$env.LOAD_ALIAS_DEBUG = "false"

try {
    # 这里简单检查函数是否工作（实际的verbose输出测试需要更复杂的捕获机制）
    let test_alias_file_verbose = ($tmp_dir | path join "test_verbose.alias")
    "verbose_test=\"echo verbose\"" | save $test_alias_file_verbose
    
    let candidates = (parse_alias_file $test_alias_file_verbose)
    test_bool_result "Verbose模式文件解析" true (($candidates | length) > 0)
    
    rm -f $test_alias_file_verbose
} catch { |e|
    test_bool_result "Verbose模式文件解析" true false
    print $"  错误: ($e.msg)"
}

# 恢复环境变量
if ($old_verbose | is-not-empty) {
    $env.LOAD_ALIAS_VERBOSE = $old_verbose
} else {
    hide-env LOAD_ALIAS_VERBOSE
}

if ($old_debug | is-not-empty) {
    $env.LOAD_ALIAS_DEBUG = $old_debug
} else {
    hide-env LOAD_ALIAS_DEBUG
}

print ""

# 清理所有测试文件
rm -f ($tmp_dir | path join "test_*.alias")

# 输出测试结果
print "=== 测试结果汇总 ==="
print $"总测试数: ($tests_run)"
print $"通过: ($tests_passed)"
print $"失败: ($tests_failed)"

if ($tests_failed == 0) {
    print "✓ 所有测试通过"
} else {
    print $"✗ 有 ($tests_failed) 个测试失败"
}