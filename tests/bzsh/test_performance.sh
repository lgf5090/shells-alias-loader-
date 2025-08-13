#!/usr/bin/env bash
# 性能测试脚本

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$TEST_DIR/../.." && pwd)"

echo "=== 性能测试对比 ==="
echo

# 测试原版性能
echo "--- 测试原版 load_alias_raw.sh ---"
time (source "$ROOT_DIR/src/load_alias_raw.sh" >/dev/null 2>&1)
echo

# 测试修复版性能
echo "--- 测试修复版 load_alias.sh ---"
time (source "$ROOT_DIR/src/load_alias.sh" >/dev/null 2>&1)
echo

# 测试优化版性能
echo "--- 测试优化版 load_alias_fast.sh ---"
time (source "$ROOT_DIR/src/load_alias_fast.sh" >/dev/null 2>&1)
echo

# 测试优化版v2性能
echo "--- 测试优化版v2 load_alias_optimized_v2.sh ---"
time (source "$ROOT_DIR/src/load_alias_optimized_v2.sh" >/dev/null 2>&1)
echo

# 测试最终版性能
echo "--- 测试最终版 load_alias_final.sh ---"
time (source "$ROOT_DIR/src/load_alias_final.sh" >/dev/null 2>&1)
echo

echo "=== 功能验证 ==="
echo

# 验证最终版功能是否正确
echo "--- 验证最终版功能 ---"
source "$ROOT_DIR/src/load_alias_final.sh" >/dev/null 2>&1

# 检查一些基本别名
if alias gst >/dev/null 2>&1; then
    echo "✓ Git别名 'gst' 已加载"
else
    echo "✗ Git别名 'gst' 未加载"
fi

if alias ll >/dev/null 2>&1; then
    echo "✓ 文件列表别名 'll' 已加载"
else
    echo "✗ 文件列表别名 'll' 未加载"
fi

# 测试优先级
cat > "$ROOT_DIR/tmp/test_perf_priority.alias" << 'EOF'
test_perf="base"
test_perf_UNIX="unix"
test_perf_BASH="bash"
EOF

# 加载测试文件
source "$ROOT_DIR/src/load_alias_final.sh"
load_alias_file "$ROOT_DIR/tmp/test_perf_priority.alias" true

if alias test_perf >/dev/null 2>&1; then
    priority_result=$(alias test_perf | sed "s/alias test_perf='//;s/'$//")
    echo "优先级测试结果: $priority_result"
    
    if [[ "$priority_result" == "bash" ]]; then
        echo "✓ 优先级正确"
    else
        echo "✗ 优先级错误"
    fi
else
    echo "✗ 优先级测试失败"
fi

# 清理
rm -f "$ROOT_DIR/tmp/test_perf_priority.alias"
unalias test_perf 2>/dev/null || true

echo
echo "=== 性能分析 ==="
echo "原版使用简单的逐行处理，性能最好"
echo "修复版使用复杂的两遍扫描和字符串操作，性能较差"
echo "优化版保持功能完整性的同时，尽可能接近原版性能"