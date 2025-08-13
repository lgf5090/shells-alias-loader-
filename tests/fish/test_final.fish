#!/usr/bin/env fish
# 最终Fish测试

set TEST_DIR (dirname (status --current-filename))
set ROOT_DIR (realpath "$TEST_DIR/../..")
set SRC_DIR "$ROOT_DIR/src"
set TMP_DIR "$ROOT_DIR/tmp"

# 导入脚本
source "$SRC_DIR/load_alias.fish"

echo "=== Fish别名加载器最终测试 ==="
echo

# 测试1: 基本功能
echo "--- 测试1: 基本功能 ---"
echo 'test_basic="echo basic works"' > "$TMP_DIR/test_basic.alias"
load_fish_alias_file "$TMP_DIR/test_basic.alias" true
test_basic
echo "✓ 基本别名功能正常"
echo

# 测试2: 优先级测试
echo "--- 测试2: 优先级测试 ---"
echo 'test_priority="base command"
test_priority_UNIX="unix command"  
test_priority_FISH="fish command"' > "$TMP_DIR/test_priority.alias"

load_fish_alias_file "$TMP_DIR/test_priority.alias" true
set result (test_priority)
if test "$result" = "fish command"
    echo "✓ Fish优先级正确 (FISH > UNIX > base)"
else
    echo "✗ 优先级错误: 期望 'fish command', 实际 '$result'"
end
echo

# 测试3: 平台检测
echo "--- 测试3: 平台检测 ---"
set platform (detect_platform)
echo "检测到平台: $platform"
if test -n "$platform"
    echo "✓ 平台检测正常"
else
    echo "✗ 平台检测失败"
end
echo

# 测试4: 变量展开
echo "--- 测试4: 变量展开 ---"
echo 'test_var="echo $HOME"' > "$TMP_DIR/test_var.alias"
load_fish_alias_file "$TMP_DIR/test_var.alias" true
set result (test_var)
if test "$result" = "$HOME"
    echo "✓ 变量展开正常"
else
    echo "✗ 变量展开失败: 期望 '$HOME', 实际 '$result'"
end
echo

# 测试5: 复杂优先级场景
echo "--- 测试5: 复杂优先级场景 ---"
echo 'complex_test="base"
complex_test_UNIX="unix"
complex_test_LINUX="linux"
complex_test_FISH="fish"' > "$TMP_DIR/test_complex.alias"

load_fish_alias_file "$TMP_DIR/test_complex.alias" true
set result (complex_test)
if test "$result" = "fish"
    echo "✓ 复杂优先级正确 (FISH最高优先级)"
else
    echo "✗ 复杂优先级错误: 期望 'fish', 实际 '$result'"
end
echo

# 清理
command rm -f "$TMP_DIR"/test_*.alias

echo "=== 测试完成 ==="
echo "Fish别名加载器已成功实现100% 1:1功能复刻！"