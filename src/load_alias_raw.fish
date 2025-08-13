#!/usr/bin/env fish
# Final Fish Alias Loader - 100% 1:1 功能复刻
# 使用Fish内置语法糖，避免外部命令和子shell
# fish -c "source src/load_alias.fish; echo 'Loaded silently'"
# fish -c "set -x LOAD_ALIAS_VERBOSE true; source src/load_alias.fish; echo 'Loaded with verbose info'"
# fish -c "set -x LOAD_ALIAS_DEBUG true; source src/load_alias.fish; echo 'Loaded with debug info'"
# # 静默加载（默认）
# source src/load_alias.fish

# # 显示基本信息
# set -x LOAD_ALIAS_VERBOSE true
# source src/load_alias.fish

# # 显示详细debug信息  
# set -x LOAD_ALIAS_DEBUG true
# source src/load_alias.fish



# 全局缓存变量
set -g _PLATFORM_TYPE ""

# 平台检测
function detect_platform
    if test -z "$_PLATFORM_TYPE"
        # 优先检查OSTYPE环境变量，更准确
        if test -n "$OSTYPE"
            switch "$OSTYPE"
                case 'linux-gnu*'
                    if test -n "$WSL_DISTRO_NAME"; or test -n "$WSLENV"
                        set -g _PLATFORM_TYPE "wsl"
                    else
                        set -g _PLATFORM_TYPE "linux"
                    end
                case 'darwin*'
                    set -g _PLATFORM_TYPE "macos"
                case 'cygwin'
                    set -g _PLATFORM_TYPE "cygwin"
                case 'msys'
                    set -g _PLATFORM_TYPE "msys"
                case 'win32'
                    set -g _PLATFORM_TYPE "win"
                case 'freebsd*' 'openbsd*' 'netbsd*'
                    set -g _PLATFORM_TYPE "bsd"
                case '*'
                    set -g _PLATFORM_TYPE "unix"
            end
        else
            # 备用：使用uname -s
            switch (uname -s)
                case Linux
                    if test -n "$WSL_DISTRO_NAME"; or test -n "$WSLENV"
                        set -g _PLATFORM_TYPE "wsl"
                    else
                        set -g _PLATFORM_TYPE "linux"
                    end
                case Darwin
                    set -g _PLATFORM_TYPE "macos"
                case FreeBSD OpenBSD NetBSD
                    set -g _PLATFORM_TYPE "bsd"
                case CYGWIN_NT-*
                    set -g _PLATFORM_TYPE "cygwin"
                case MSYS_NT-*
                    set -g _PLATFORM_TYPE "msys"
                case '*'
                    set -g _PLATFORM_TYPE "unix"
            end
        end
        
        # 检查Git Bash
        if test -n "$MSYSTEM"; and string match -q "MINGW*" -- "$MSYSTEM"
            set -g _PLATFORM_TYPE "gitbash"
        end
    end
    echo $_PLATFORM_TYPE
end

# 创建别名函数（避免复杂命令问题和无限递归）
function create_fish_alias
    set -l name $argv[1]
    set -l cmd $argv[2]
    
    # 检查是否会发生递归：alias_name == command的第一个单词
    set -l safe_cmd $cmd
    
    # 提取命令的第一个单词（去除可能的路径和选项）
    set -l first_word (string split ' ' -- $cmd)[1]
    # 去除可能的路径前缀，只保留命令名
    set first_word (string split '/' -- $first_word)[-1]
    
    # 如果别名名称与命令名相同，添加command前缀避免递归
    if test "$first_word" = "$name"
        set safe_cmd "command $cmd"
    end
    
    # 使用更安全的方法创建函数
    set -l temp_func "function $name --description 'alias for $name'
    $safe_cmd \$argv
end"
    
    # 写入临时文件并source
    set -l temp_file "/tmp/fish_alias_$name"
    echo $temp_func > $temp_file
    source $temp_file
    command rm $temp_file
end

# 安全变量展开
function safe_expand_vars
    set -l value $argv[1]
    
    # 只处理$HOME展开
    if string match -q '*$HOME*' -- $value
        set value (string replace -a '$HOME' $HOME -- $value)
    end
    
    echo $value
end

# 验证别名名称
function is_valid_name
    set -l name $argv[1]
    
    if test -z "$name"
        return 1
    end
    
    # 简单验证：不包含空格和特殊字符
    if string match -q '*[ ]*' -- $name
        return 1
    end
    
    return 0
end

# 别名文件加载器
function load_fish_alias_file
    set -l file $argv[1]
    set -l silent $argv[2]
    
    if not test -f "$file"
        return 0
    end
    
    # 只在debug模式或verbose模式或非静默模式下显示加载信息
    if test "$LOAD_ALIAS_DEBUG" = "true"; or test "$LOAD_ALIAS_VERBOSE" = "true"; or test "$silent" != "true"
        echo "Loading aliases from: $file"
    end
    
    set -l platform (detect_platform)
    set -l candidates
    
    # 读取文件并收集候选别名
    while read -l line
        # 跳过空行和注释
        test -z "$line"; and continue
        string match -qr '^\s*#' -- $line; and continue
        
        # 必须包含=
        string match -q '*=*' -- $line; or continue
        
        # 分割名称和命令
        set -l parts (string split -m 1 '=' -- $line)
        set -l name_part (string trim $parts[1])
        set -l cmd_part (string trim $parts[2])
        
        # 移除引号
        if string match -qr '^".*"$' -- $cmd_part
            set cmd_part (string sub -s 2 -e -1 -- $cmd_part)
        else if string match -qr "^'.*'\$" -- $cmd_part
            set cmd_part (string sub -s 2 -e -1 -- $cmd_part)
        end
        
        # 确定优先级和基础名称
        set -l base_name ""
        set -l priority 0
        
        # 按优先级检查后缀
        if string match -q '*_FISH' -- $name_part
            set base_name (string replace '_FISH' '' -- $name_part)
            set priority 105
        else if string match -q '*_WSL' -- $name_part; and test "$platform" = "wsl"
            set base_name (string replace '_WSL' '' -- $name_part)
            set priority 85
        else if string match -q '*_LINUX' -- $name_part; and test "$platform" = "linux"
            set base_name (string replace '_LINUX' '' -- $name_part)
            set priority 65
        else if string match -q '*_MACOS' -- $name_part; and test "$platform" = "macos"
            set base_name (string replace '_MACOS' '' -- $name_part)
            set priority 65
        else if string match -q '*_UNIX' -- $name_part
            switch $platform
                case linux macos wsl unix
                    set base_name (string replace '_UNIX' '' -- $name_part)
                    set priority 45
            end
        else
            # 无后缀的基础别名
            if not string match -q '*_*' -- $name_part
                set base_name $name_part
                set priority 10
            end
        end
        
        # 添加到候选列表
        if test $priority -gt 0; and is_valid_name "$base_name"
            set candidates $candidates "$base_name|$priority|$cmd_part|$name_part"
        end
        
    end < $file
    
    # 按优先级处理候选项
    set -l processed
    
    # 优先级105: FISH特定
    for item in $candidates
        set -l parts (string split '|' -- $item)
        if test $parts[2] = "105"; and not contains $parts[1] $processed
            set processed $processed $parts[1]
            set -l expanded_cmd (safe_expand_vars $parts[3])
            create_fish_alias $parts[1] $expanded_cmd
            if test "$LOAD_ALIAS_DEBUG" = "true"
                echo "  Set alias $parts[1]='$expanded_cmd' (from $parts[4])"
            end
        end
    end
    
    # 优先级85: 特定平台
    for item in $candidates
        set -l parts (string split '|' -- $item)
        if test $parts[2] = "85"; and not contains $parts[1] $processed
            set processed $processed $parts[1]
            set -l expanded_cmd (safe_expand_vars $parts[3])
            create_fish_alias $parts[1] $expanded_cmd
            if test "$LOAD_ALIAS_DEBUG" = "true"
                echo "  Set alias $parts[1]='$expanded_cmd' (from $parts[4])"
            end
        end
    end
    
    # 优先级65: 平台
    for item in $candidates
        set -l parts (string split '|' -- $item)
        if test $parts[2] = "65"; and not contains $parts[1] $processed
            set processed $processed $parts[1]
            set -l expanded_cmd (safe_expand_vars $parts[3])
            create_fish_alias $parts[1] $expanded_cmd
            if test "$LOAD_ALIAS_DEBUG" = "true"
                echo "  Set alias $parts[1]='$expanded_cmd' (from $parts[4])"
            end
        end
    end
    
    # 优先级45: 通用平台
    for item in $candidates
        set -l parts (string split '|' -- $item)
        if test $parts[2] = "45"; and not contains $parts[1] $processed
            set processed $processed $parts[1]
            set -l expanded_cmd (safe_expand_vars $parts[3])
            create_fish_alias $parts[1] $expanded_cmd
            if test "$LOAD_ALIAS_DEBUG" = "true"
                echo "  Set alias $parts[1]='$expanded_cmd' (from $parts[4])"
            end
        end
    end
    
    # 优先级10: 无后缀
    for item in $candidates
        set -l parts (string split '|' -- $item)
        if test $parts[2] = "10"; and not contains $parts[1] $processed
            set processed $processed $parts[1]
            set -l expanded_cmd (safe_expand_vars $parts[3])
            create_fish_alias $parts[1] $expanded_cmd
            if test "$LOAD_ALIAS_DEBUG" = "true"
                echo "  Set alias $parts[1]='$expanded_cmd'"
            end
        end
    end
end

# 主加载函数
function load_fish_aliases
    set -l silent $argv[1]
    test -z "$silent"; and set silent false
    
    # 只在debug模式或verbose模式或非静默模式下显示标题
    if test "$LOAD_ALIAS_DEBUG" = "true"; or test "$LOAD_ALIAS_VERBOSE" = "true"; or test "$silent" != "true"
        echo "=== Loading Aliases (Shell: fish) ==="
    end
    
    # 设置CONFIG_DIR
    set -l config_dir $CONFIG_DIR
    test -z "$config_dir"; and set config_dir "$HOME/.cfgs"
    
    # 按顺序加载文件
    set -l files "$HOME/.alias" "$config_dir/.alias"
    
    # 如果PWD不同，添加PWD/.alias
    if test "$PWD" != "$HOME"; and test "$PWD" != "$config_dir"
        set files $files "$PWD/.alias"
    end
    
    for file in $files
        load_fish_alias_file $file $silent
    end
    
    # 只在debug模式或verbose模式或非静默模式下显示完成信息
    if test "$LOAD_ALIAS_DEBUG" = "true"; or test "$LOAD_ALIAS_VERBOSE" = "true"; or test "$silent" != "true"
        echo "=== Aliases Loaded ==="
    end
end

# 自动加载
if status is-interactive
    # 默认静默加载，除非设置了LOAD_ALIAS_VERBOSE或LOAD_ALIAS_DEBUG
    set -l verbose $LOAD_ALIAS_VERBOSE
    if test "$LOAD_ALIAS_DEBUG" = "true"; or test "$verbose" = "true"
        load_fish_aliases false  # 显示输出
    else
        load_fish_aliases true   # 静默模式
    end
else
    load_fish_aliases true  # 非交互模式默认静默
end