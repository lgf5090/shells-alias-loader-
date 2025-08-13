# Nushell简化测试

let test_dir = ($env.PWD | path join "tests" "nushell")
let root_dir = ($test_dir | path join ".." "..")
let src_dir = ($root_dir | path join "src")
let tmp_dir = ($root_dir | path join "tmp")

# 确保tmp目录存在
mkdir $tmp_dir

# 导入脚本
source ($src_dir | path join "load_alias.nu")

print "=== Nushell别名加载器测试 ==="
print ""

# 测试1: 平台检测
print "--- 测试1: 平台检测 ---"
let platform = (detect_platform)
print $"检测到平台: ($platform)"
let valid_platforms = ["linux", "macos", "windows", "wsl", "cygwin", "msys", "gitbash", "bsd", "unix", "win"]
if ($platform in $valid_platforms) {
    print "✓ 平台检测正常"
} else {
    print $"✗ 平台检测失败: ($platform)"
}
print ""

# 测试2: 变量展开
print "--- 测试2: 变量展开 ---"
let test_path = "$HOME/test/path"
let expanded = (safe_expand_alias_vars $test_path)
if ($expanded | str contains $env.HOME) {
    print "✓ 变量展开正常"
} else {
    print $"✗ 变量展开失败: ($expanded)"
}
print ""

# 测试3: 名称验证
print "--- 测试3: 名称验证 ---"
if (is_valid_alias_name "valid_name") {
    print "✓ 有效名称验证通过"
} else {
    print "✗ 有效名称验证失败"
}

if not (is_valid_alias_name "invalid name") {
    print "✓ 无效名称验证通过"
} else {
    print "✗ 无效名称验证失败"
}
print ""

# 测试4: 优先级测试
print "--- 测试4: 优先级测试 ---"
let priority_nu = (get_priority "test_NU" $platform)
let priority_unix = (get_priority "test_UNIX" $platform)
let priority_base = (get_priority "test" $platform)

if ($priority_nu.priority == 105) {
    print "✓ Nushell特定优先级正确"
} else {
    print $"✗ Nushell特定优先级错误: ($priority_nu.priority)"
}

if ($priority_unix.priority == 45) and ($platform in ["linux", "macos", "wsl", "unix", "bsd"]) {
    print "✓ UNIX优先级正确"
} else if ($priority_unix.priority == 0) and not ($platform in ["linux", "macos", "wsl", "unix", "bsd"]) {
    print "✓ UNIX优先级正确(非UNIX平台)"
} else {
    print $"✗ UNIX优先级错误: ($priority_unix.priority)"
}

if ($priority_base.priority == 10) {
    print "✓ 基础优先级正确"
} else {
    print $"✗ 基础优先级错误: ($priority_base.priority)"
}
print ""

# 测试5: 别名文件解析
print "--- 测试5: 别名文件解析 ---"
let test_alias_content = "# 测试别名文件
test_basic=\"echo basic works\"
test_priority=\"base command\"
test_priority_UNIX=\"unix command\"
test_priority_NU=\"nushell command\"
"

let test_alias_file = ($tmp_dir | path join "test_basic.alias")
$test_alias_content | save $test_alias_file

let result = (load_alias_file $test_alias_file true false)
let alias_count = ($result.aliases | columns | length)

if ($alias_count > 0) {
    print $"✓ 别名文件解析成功，找到 ($alias_count) 个别名"
    
    # 检查优先级
    if ("test_priority" in ($result.aliases | columns)) {
        let test_priority_cmd = ($result.aliases.test_priority)
        if ($test_priority_cmd == "nushell command") {
            print "✓ Nushell特定别名优先级正确"
        } else {
            print $"✗ Nushell特定别名优先级错误: ($test_priority_cmd)"
        }
    } else {
        print "✗ 未找到test_priority别名"
    }
} else {
    print "✗ 别名文件解析失败"
}
print ""

# 清理测试文件
rm -f ($tmp_dir | path join "test_*.alias")

print "=== 测试完成 ==="