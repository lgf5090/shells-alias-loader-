#!/usr/bin/env fish
# Fish 平台检测测试

set TEST_DIR (dirname (status --current-filename))
set ROOT_DIR (realpath "$TEST_DIR/../..")
set SRC_DIR "$ROOT_DIR/src"

# 导入主脚本
source "$SRC_DIR/load_alias.fish"

echo "=== Fish平台检测测试 ==="
echo

# 显示当前环境信息
echo "--- 当前环境信息 ---"
echo "OSTYPE: $OSTYPE"
echo "WSL_DISTRO_NAME: $WSL_DISTRO_NAME"
echo "WSLENV: $WSLENV"
echo "MSYSTEM: $MSYSTEM"
echo "uname -s: $(uname -s)"
echo "uname -o: $(uname -o 2>/dev/null || echo 'N/A')"
echo

# 测试平台检测
echo "--- 平台检测结果 ---"
set detected_platform (detect_platform)
echo "检测到的平台: $detected_platform"
echo

# 验证平台检测的有效性
set valid_platforms linux macos windows wsl cygwin msys gitbash bsd unix win
if contains $detected_platform $valid_platforms
    echo "✓ 平台检测结果有效"
else
    echo "✗ 平台检测结果无效: $detected_platform"
end

# 测试缓存机制
echo
echo "--- 测试平台检测缓存 ---"
set platform1 (detect_platform)
set platform2 (detect_platform)
if test "$platform1" = "$platform2"
    echo "✓ 平台检测缓存工作正常"
else
    echo "✗ 平台检测缓存失败: $platform1 vs $platform2"
end

echo
echo "=== Fish平台检测测试完成 ==="