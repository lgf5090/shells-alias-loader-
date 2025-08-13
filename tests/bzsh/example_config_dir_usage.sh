#!/usr/bin/env bash
# CONFIG_DIR 使用示例

echo "=== CONFIG_DIR 使用示例 ==="
echo

# 示例1: 默认行为
echo "--- 示例1: 默认行为 ---"
echo "不设置 CONFIG_DIR 时，使用默认路径 \$HOME/.cfgs"
echo "加载顺序: \$HOME/.alias -> \$HOME/.cfgs/.alias -> \$PWD/.alias"
echo

# 示例2: 自定义配置目录
echo "--- 示例2: 自定义配置目录 ---"
echo "export CONFIG_DIR=\"/path/to/my/configs\""
echo "加载顺序: \$HOME/.alias -> /path/to/my/configs/.alias -> \$PWD/.alias"
echo

# 示例3: 项目特定配置
echo "--- 示例3: 项目特定配置 ---"
echo "export CONFIG_DIR=\"./project-configs\""
echo "加载顺序: \$HOME/.alias -> ./project-configs/.alias -> \$PWD/.alias"
echo

# 示例4: 实际演示
echo "--- 示例4: 实际演示 ---"

# 创建测试目录和文件
TEST_CONFIG_DIR="./demo-configs"
mkdir -p "$TEST_CONFIG_DIR"

# 创建示例配置文件
cat > "$TEST_CONFIG_DIR/.alias" << 'EOF'
# 项目特定别名
demo_build="npm run build"
demo_test="npm test"
demo_start="npm start"
demo_deploy="./scripts/deploy.sh"

# 开发工具别名
demo_logs="tail -f logs/app.log"
demo_clean="rm -rf node_modules dist"
demo_reset="git reset --hard HEAD && git clean -fd"
EOF

echo "创建了演示配置目录: $TEST_CONFIG_DIR"
echo "配置文件内容:"
echo "$(cat "$TEST_CONFIG_DIR/.alias")"
echo

# 设置 CONFIG_DIR 并加载
export CONFIG_DIR="$TEST_CONFIG_DIR"
echo "设置 CONFIG_DIR=$CONFIG_DIR"

# 加载别名
source ../../src/load_alias.sh

echo
echo "加载的演示别名:"
alias | grep "demo_" | head -5

echo
echo "测试别名功能:"
echo "demo_build 别名内容: $(alias demo_build 2>/dev/null | sed "s/alias demo_build='//" | sed "s/'$//")"

# 清理
rm -rf "$TEST_CONFIG_DIR"
unset CONFIG_DIR
for alias_name in demo_build demo_test demo_start demo_deploy demo_logs demo_clean demo_reset; do
    unalias "$alias_name" 2>/dev/null || true
done

echo
echo "=== 使用建议 ==="
echo "1. 在 ~/.bashrc 或 ~/.zshrc 中设置 CONFIG_DIR"
echo "2. 将项目特定的别名放在 \$CONFIG_DIR/.alias 中"
echo "3. 将个人别名放在 \$HOME/.alias 中"
echo "4. 将临时别名放在当前目录的 .alias 中"
echo
echo "示例 ~/.bashrc 配置:"
echo "export CONFIG_DIR=\"\$HOME/dotfiles\""
echo "source /path/to/load_alias.sh"