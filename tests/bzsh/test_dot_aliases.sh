#!/usr/bin/env bash
# 测试点号别名功能

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$TEST_DIR/../.." && pwd)"
SRC_DIR="$ROOT_DIR/src"
TMP_DIR="$ROOT_DIR/tmp"

echo "=== 测试点号别名功能 ==="
echo

# 导入脚本
source "$SRC_DIR/load_alias.sh"

# 测试别名名称验证
echo "--- 测试别名名称验证 ---"

test_names=(
    ".."
    "..."
    "...."
    "~"
    "-"
    "test_alias"
    "123invalid"
    "valid-name"
    "name.with.dots"
)

for name in "${test_names[@]}"; do
    if is_valid_alias_name "$name"; then
        echo "✓ '$name' 是有效的别名名称"
    else
        echo "✗ '$name' 是无效的别名名称"
    fi
done

echo
echo "--- 测试点号别名加载 ---"

# 创建测试别名文件
cat > "$TMP_DIR/test_dot_aliases.alias" << 'EOF'
..="cd .."
...="cd ../.."
....="cd ../../.."
~="cd ~"
-="cd -"
test.alias="echo test with dots"
EOF

# 清理现有别名
unalias .. ... .... ~ - test.alias 2>/dev/null || true

# 加载测试文件
load_alias_file "$TMP_DIR/test_dot_aliases.alias" false

echo
echo "--- 验证别名是否正确加载 ---"

test_aliases=(".." "..." "...." "~" "-" "test.alias")

for alias_name in "${test_aliases[@]}"; do
    if alias "$alias_name" >/dev/null 2>&1; then
        alias_content=$(alias "$alias_name" | sed "s/alias $alias_name='//;s/'$//")
        echo "✓ $alias_name='$alias_content'"
    else
        echo "✗ $alias_name 未加载"
    fi
done

echo
echo "--- 测试 which 命令 ---"

for alias_name in "${test_aliases[@]}"; do
    echo "Testing which $alias_name:"
    which "$alias_name" 2>/dev/null || echo "  $alias_name: not found in PATH (expected for aliases)"
done

# 清理
rm -f "$TMP_DIR/test_dot_aliases.alias"
unalias .. ... .... ~ - test.alias 2>/dev/null || true

echo
echo "=== 测试完成 ==="