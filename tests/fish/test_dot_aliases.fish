#!/usr/bin/env fish
# 测试点号别名功能

set TEST_DIR (dirname (status --current-filename))
set ROOT_DIR (realpath "$TEST_DIR/../..")
set SRC_DIR "$ROOT_DIR/src"
set TMP_DIR "$ROOT_DIR/tmp"

echo "=== 测试点号别名功能 ==="
echo

# 导入脚本
source "$SRC_DIR/load_alias.fish"

# 测试别名名称验证
echo "--- 测试别名名称验证 ---"

set test_names ".." "..." "...." "~" "-" "test_alias" "123invalid" "valid-name" "name.with.dots"

for name in $test_names
    if is_valid_alias_name "$name"
        echo "✓ '$name' 是有效的别名名称"
    else
        echo "✗ '$name' 是无效的别名名称"
    end
end

echo
echo "--- 测试点号别名加载 ---"

# 创建测试别名文件
echo '..="cd .."
...="cd ../.."
....="cd ../../.."
~="cd ~"
-="cd -"
test.alias="echo test with dots"' > "$TMP_DIR/test_dot_aliases.alias"

# 清理现有别名
for alias_name in ".." "..." "...." "~" "-" "test.alias"
    functions -e $alias_name 2>/dev/null
end

# 加载测试文件
load_alias_file "$TMP_DIR/test_dot_aliases.alias" false

echo
echo "--- 验证别名是否正确加载 ---"

set test_aliases ".." "..." "...." "~" "-" "test.alias"

for alias_name in $test_aliases
    if functions -q $alias_name
        # 由于这些是cd命令，我们只检查函数是否存在
        echo "✓ $alias_name loaded successfully"
    else
        echo "✗ $alias_name 未加载"
    end
end

echo
echo "--- 测试 which 命令 ---"

for alias_name in $test_aliases
    echo "Testing which $alias_name:"
    which "$alias_name" 2>/dev/null; or echo "  $alias_name: not found in PATH (expected for aliases)"
end

# 清理
rm -f "$TMP_DIR/test_dot_aliases.alias"
for alias_name in $test_aliases
    functions -e $alias_name 2>/dev/null
end

echo
echo "=== 测试完成 ==="