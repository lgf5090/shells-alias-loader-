#!/usr/bin/env bash
# 测试bash/zsh版本的debug模式功能

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$TEST_DIR/../.." && pwd)"
SRC_DIR="$ROOT_DIR/src"

echo "=== Bash/Zsh别名加载器Debug模式测试 ==="
echo

# 测试1: 静默模式（默认）
echo "--- 测试1: 静默模式（默认） ---"
output=$(bash -c "source $SRC_DIR/load_alias.sh; echo 'Test complete'" 2>&1)
if [[ "$output" == "Test complete" ]]; then
    echo "✓ 静默模式正常工作"
else
    echo "✗ 静默模式失败"
    echo "输出: $output"
fi
echo

# 测试2: Verbose模式
echo "--- 测试2: Verbose模式 ---"
output=$(bash -c "LOAD_ALIAS_VERBOSE=true source $SRC_DIR/load_alias.sh; echo 'Test complete'" 2>&1)
if [[ "$output" == *"=== Loading Aliases"* ]] && [[ "$output" == *"Loading aliases from:"* ]] && [[ "$output" == *"=== Aliases Loaded"* ]]; then
    echo "✓ Verbose模式正常工作"
else
    echo "✗ Verbose模式失败"
fi
echo

# 测试3: Debug模式
echo "--- 测试3: Debug模式 ---"
output=$(bash -c "LOAD_ALIAS_DEBUG=true source $SRC_DIR/load_alias.sh; echo 'Test complete'" 2>&1)
if [[ "$output" == *"Set alias"* ]] && [[ "$output" == *"from"* ]]; then
    echo "✓ Debug模式正常工作"
else
    echo "✗ Debug模式失败"
fi
echo

# 测试4: Zsh兼容性
echo "--- 测试4: Zsh兼容性 ---"
if command -v zsh >/dev/null 2>&1; then
    # 静默模式
    output=$(zsh -c "source $SRC_DIR/load_alias.sh; echo 'Zsh silent works'" 2>&1)
    if [[ "$output" == "Zsh silent works" ]]; then
        echo "✓ Zsh静默模式正常"
    else
        echo "✗ Zsh静默模式失败"
    fi
    
    # Verbose模式
    output=$(zsh -c "LOAD_ALIAS_VERBOSE=true source $SRC_DIR/load_alias.sh; echo 'Zsh verbose works'" 2>&1)
    if [[ "$output" == *"=== Loading Aliases (Shell: zsh)"* ]]; then
        echo "✓ Zsh Verbose模式正常"
    else
        echo "✗ Zsh Verbose模式失败"
    fi
    
    # Debug模式
    output=$(zsh -c "LOAD_ALIAS_DEBUG=true source $SRC_DIR/load_alias.sh; echo 'Zsh debug works'" 2>&1)
    if [[ "$output" == *"Set alias"* ]]; then
        echo "✓ Zsh Debug模式正常"
    else
        echo "✗ Zsh Debug模式失败"
    fi
else
    echo "⚠ Zsh未安装，跳过Zsh测试"
fi
echo

# 测试5: 环境变量优先级
echo "--- 测试5: 环境变量优先级 ---"
# Debug模式应该覆盖verbose模式
output=$(bash -c "LOAD_ALIAS_VERBOSE=true LOAD_ALIAS_DEBUG=true source $SRC_DIR/load_alias.sh; echo 'Priority test'" 2>&1)
if [[ "$output" == *"Set alias"* ]]; then
    echo "✓ Debug模式优先级正确"
else
    echo "✗ Debug模式优先级错误"
fi
echo

echo "=== 测试完成 ==="
echo
echo "使用方法："
echo "# 静默加载（默认）"
echo "source src/load_alias.sh"
echo
echo "# 显示基本信息"
echo "LOAD_ALIAS_VERBOSE=true source src/load_alias.sh"
echo
echo "# 显示详细debug信息"
echo "LOAD_ALIAS_DEBUG=true source src/load_alias.sh"