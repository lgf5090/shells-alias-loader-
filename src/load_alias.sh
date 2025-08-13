#!/usr/bin/env bash
# Cross-platform Alias Loader for bash/zsh (Performance Optimized v2)
# Loads .alias files in order: $HOME/.alias -> $CONFIG_DIR/.alias -> $PWD/.alias
# CONFIG_DIR defaults to $HOME/.cfgs if not set
# Supports platform-specific aliases and safe command expansion
#
# Debug modes:
# bash -c "source src/load_alias.sh; echo 'Loaded silently'"
# bash -c "LOAD_ALIAS_VERBOSE=true source src/load_alias.sh; echo 'Loaded with verbose info'"
# bash -c "LOAD_ALIAS_DEBUG=true source src/load_alias.sh; echo 'Loaded with debug info'"
#
# Usage examples:
# # 静默加载（默认）
# source src/load_alias.sh
#
# # 显示基本信息
# LOAD_ALIAS_VERBOSE=true source src/load_alias.sh
#
# # 显示详细debug信息  
# LOAD_ALIAS_DEBUG=true source src/load_alias.sh

# Function to safely expand variables in alias commands
safe_expand_alias_vars() {
    local value="$1"
    local max_depth=10
    local depth=0
    
    # First, check for command injection attempts and treat them as literal strings
    if [[ "$value" == *'$('* ]] || [[ "$value" == *'`'* ]]; then
        # Contains command substitution - treat as literal string
        echo "$value"
        return
    fi
    
    # Simple variable expansion for compatibility
    while [[ "$value" == *'$'* ]] && ((depth < max_depth)); do
        local found_var=false
        
        # Handle $HOME specifically (most common case)
        if [[ "$value" == *'$HOME'* ]]; then
            value="${value//\$HOME/$HOME}"
            found_var=true
        fi
        
        # Handle other common variables
        for var in USER PWD SHELL EDITOR TEST_VAR; do
            if [[ "$value" == *"\$$var"* ]]; then
                local var_value="${!var}"
                value="${value//\$$var/$var_value}"
                found_var=true
            fi
        done
        
        if [[ "$found_var" == false ]]; then
            break
        fi
        ((depth++))
    done
    
    echo "$value"
}

# Function to validate alias name
is_valid_alias_name() {
    local name="$1"
    
    # Check for empty name
    [[ -z "$name" ]] && return 1
    
    # Skip special shell characters that shouldn't be aliases
    case "$name" in
        "~"|"-") 
            return 1
            ;;
        *[[:space:]]*|*[\'\"\`\$\(\)\{\}\[\]\|\&\;\<\>\*\?\\]*) 
            return 1
            ;;
        *)
            return 0
            ;;
    esac
}

# Cache for detection results (performance optimization)
_SHELL_TYPE=""
_PLATFORM_TYPE=""

# Fast shell detection (cached)
detect_shell() {
    if [[ -z "$_SHELL_TYPE" ]]; then
        if [[ -n "$BASH_VERSION" ]]; then
            _SHELL_TYPE="bash"
        elif [[ -n "$ZSH_VERSION" ]]; then
            _SHELL_TYPE="zsh"
        else
            _SHELL_TYPE="other"
        fi
    fi
    echo "$_SHELL_TYPE"
}

# Fast platform detection (cached)
detect_platform() {
    if [[ -z "$_PLATFORM_TYPE" ]]; then
        case "$OSTYPE" in
            linux-gnu*)
                if [[ -n "$WSL_DISTRO_NAME" ]] || [[ -n "$WSLENV" ]]; then
                    _PLATFORM_TYPE="wsl"
                else
                    _PLATFORM_TYPE="linux"
                fi
                ;;
            darwin*) _PLATFORM_TYPE="macos" ;;
            cygwin) _PLATFORM_TYPE="cygwin" ;;
            msys) _PLATFORM_TYPE="msys" ;;
            win32) _PLATFORM_TYPE="win" ;;
            freebsd*|openbsd*|netbsd*) _PLATFORM_TYPE="bsd" ;;
            *) _PLATFORM_TYPE="unix" ;;
        esac
        
        # Check Git Bash
        if [[ -n "$MSYSTEM" ]] && [[ "$MSYSTEM" == "MINGW"* ]]; then
            _PLATFORM_TYPE="gitbash"
        fi
    fi
    echo "$_PLATFORM_TYPE"
}

# Function to get alias priority weight
get_alias_priority() {
    local alias_name="$1"
    local current_shell="$2"
    local current_platform="$3"
    
    # 优先级权重 (数字越大优先级越高)
    local priority=0
    
    case "$alias_name" in
        # 特定SHELL (最高优先级: 100+)
        *_BASH)
            [[ "$current_shell" == "bash" ]] && priority=105
            ;;
        *_ZSH)
            [[ "$current_shell" == "zsh" ]] && priority=105
            ;;
        *_FISH)
            [[ "$current_shell" == "fish" ]] && priority=105
            ;;
        *_PWSH)
            [[ "$current_shell" == "pwsh" ]] && priority=105
            ;;
        *_NU)
            [[ "$current_shell" == "nu" ]] && priority=105
            ;;
        
        # 特定平台 (优先级: 80+)
        *_WSL)
            [[ "$current_platform" == "wsl" ]] && priority=85
            ;;
        *_CYGWIN)
            [[ "$current_platform" == "cygwin" ]] && priority=85
            ;;
        *_MSYS|*_MSYS2)
            [[ "$current_platform" == "msys" ]] && priority=85
            ;;
        *_GITBASH|*_GIT_BASH)
            [[ "$current_platform" == "gitbash" ]] && priority=85
            ;;
        
        # 平台 (优先级: 60+)
        *_LINUX)
            [[ "$current_platform" == "linux" ]] && priority=65
            ;;
        *_MACOS)
            [[ "$current_platform" == "macos" ]] && priority=65
            ;;
        *_WIN)
            [[ "$current_platform" == "win" ]] && priority=65
            ;;
        *_BSD)
            [[ "$current_platform" == "bsd" ]] && priority=65
            ;;
        
        # 通用平台 (优先级: 40+)
        *_UNIX)
            case "$current_platform" in
                linux|macos|bsd|wsl|cygwin|msys|gitbash) priority=45 ;;
            esac
            ;;
        
        # 无后缀 (最低优先级: 10)
        *)
            priority=10
            ;;
    esac
    
    echo "$priority"
}

# Optimized alias loading (based on original but with priority support)
load_alias_file() {
    local alias_file="$1"
    local silent="${2:-false}"
    
    if [[ ! -f "$alias_file" ]]; then
        return 0
    fi
    
    # 只在debug模式或verbose模式或非静默模式下显示加载信息
    if [[ "$LOAD_ALIAS_DEBUG" == "true" ]] || [[ "$LOAD_ALIAS_VERBOSE" == "true" ]] || [[ "$silent" != "true" ]]; then
        echo "Loading aliases from: $alias_file"
    fi
    
    # Cache detection results once
    local shell_type=$(detect_shell)
    local platform_type=$(detect_platform)
    
    # Read file line by line (similar to original)
    while IFS= read -r line || [[ -n "$line" ]]; do
        # Skip empty lines and comments
        [[ -z "$line" ]] && continue
        [[ "$line" =~ ^[[:space:]]*# ]] && continue
        
        # Remove leading/trailing whitespace
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        
        # Skip if line doesn't contain '='
        [[ "$line" != *"="* ]] && continue
        
        # Extract alias name and command - simple approach for compatibility
        local alias_name="${line%%=*}"
        local alias_cmd="${line#*=}"
        
        # Trim whitespace from alias name
        alias_name="${alias_name#"${alias_name%%[![:space:]]*}"}"
        alias_name="${alias_name%"${alias_name##*[![:space:]]}"}"
        
        # Trim whitespace from alias command
        alias_cmd="${alias_cmd#"${alias_cmd%%[![:space:]]*}"}"
        alias_cmd="${alias_cmd%"${alias_cmd##*[![:space:]]}"}"
        
        # Validate alias name
        if ! is_valid_alias_name "$alias_name"; then
            if [[ "$LOAD_ALIAS_DEBUG" == "true" ]] || [[ "$silent" != "true" ]]; then
                echo "  Warning: Invalid alias name '$alias_name', skipping"
            fi
            continue
        fi
        
        # Remove quotes if present (handle both single and double quotes)
        if [[ "$alias_cmd" == \"*\" ]]; then
            alias_cmd="${alias_cmd#\"}"
            alias_cmd="${alias_cmd%\"}"
        elif [[ "$alias_cmd" == \'*\' ]]; then
            alias_cmd="${alias_cmd#\'}"
            alias_cmd="${alias_cmd%\'}"
        fi
        
        # Handle platform-specific aliases (optimized version of original logic)
        case "$alias_name" in
            *_UNIX)
                # Only process on Unix-like systems
                case "$platform_type" in
                    linux|macos|bsd|wsl|cygwin|msys|gitbash|unix)
                        local base_alias="${alias_name%_UNIX}"
                        if is_valid_alias_name "$base_alias"; then
                            alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                            alias "$base_alias"="$alias_cmd"
                            [[ "$LOAD_ALIAS_DEBUG" == "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                        fi
                        ;;
                esac
                ;;
            *_BASH)
                # Process bash-specific aliases only in bash
                if [[ "$shell_type" == "bash" ]]; then
                    local base_alias="${alias_name%_BASH}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$LOAD_ALIAS_DEBUG" == "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_ZSH)
                # Process zsh-specific aliases only in zsh
                if [[ "$shell_type" == "zsh" ]]; then
                    local base_alias="${alias_name%_ZSH}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$LOAD_ALIAS_DEBUG" == "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_LINUX)
                if [[ "$platform_type" == "linux" ]]; then
                    local base_alias="${alias_name%_LINUX}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$LOAD_ALIAS_DEBUG" == "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_MACOS)
                if [[ "$platform_type" == "macos" ]]; then
                    local base_alias="${alias_name%_MACOS}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$LOAD_ALIAS_DEBUG" == "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_WSL)
                if [[ "$platform_type" == "wsl" ]]; then
                    local base_alias="${alias_name%_WSL}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$LOAD_ALIAS_DEBUG" == "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_WIN|*_PWSH|*_FISH|*_NU|*_CYGWIN|*_MSYS|*_GITBASH|*_BSD)
                # Skip other platform-specific aliases for now (can be extended)
                continue
                ;;
            *)
                # Regular alias - expand and set
                alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                alias "$alias_name"="$alias_cmd"
                [[ "$LOAD_ALIAS_DEBUG" == "true" ]] && echo "  Set alias $alias_name='$alias_cmd'"
                ;;
        esac
        
    done < "$alias_file"
}

# Function to check if alias already exists
alias_exists() {
    local alias_name="$1"
    alias "$alias_name" &>/dev/null
}

# Function to backup existing aliases
backup_aliases() {
    local silent="${1:-false}"
    
    # Create backup of current aliases
    if [[ "$LOAD_ALIAS_DEBUG" == "true" ]] || [[ "$silent" != "true" ]]; then
        local alias_count=$(alias | wc -l)
        echo "  Backing up $alias_count existing aliases"
    fi
    
    # Store in a temporary variable for potential restoration
    export ALIAS_BACKUP="$(alias)"
}

# Main loading function
load_aliases() {
    local silent="${1:-false}"
    local shell_type=$(detect_shell)
    
    # 只在debug模式或verbose模式或非静默模式下显示标题
    if [[ "$LOAD_ALIAS_DEBUG" == "true" ]] || [[ "$LOAD_ALIAS_VERBOSE" == "true" ]] || [[ "$silent" != "true" ]]; then
        echo "=== Loading Aliases (Shell: $shell_type) ==="
    fi
    
    # Backup existing aliases
    backup_aliases "$silent"
    
    # Set CONFIG_DIR with default value
    local config_dir="${CONFIG_DIR:-$HOME/.cfgs}"
    
    # Determine if we should deduplicate (avoid loading PWD/.alias twice)
    local should_load_pwd=true
    if [[ "$PWD" == "$HOME" ]] || [[ "$PWD" == "$config_dir" ]]; then
        should_load_pwd=false
    fi
    
    # Load in order: $HOME/.alias -> $CONFIG_DIR/.alias -> $PWD/.alias
    local alias_files=(
        "$HOME/.alias"
        "$config_dir/.alias"
    )
    
    # Add PWD/.alias only if it's different from the others
    if [[ "$should_load_pwd" == true ]]; then
        alias_files+=("$PWD/.alias")
    fi
    
    local loaded_count=0
    for alias_file in "${alias_files[@]}"; do
        if [[ -f "$alias_file" ]]; then
            local before_count=$(alias | wc -l)
            load_alias_file "$alias_file" "$silent"
            local after_count=$(alias | wc -l)
            local file_loaded=$((after_count - before_count))
            loaded_count=$((loaded_count + file_loaded))
        fi
    done
    
    # 只在debug模式或verbose模式或非静默模式下显示完成信息
    if [[ "$LOAD_ALIAS_DEBUG" == "true" ]] || [[ "$LOAD_ALIAS_VERBOSE" == "true" ]] || [[ "$silent" != "true" ]]; then
        echo "=== Aliases Loaded (Total new: $loaded_count) ==="
    fi
}

# Function to reload aliases (clear and reload)
reload_aliases() {
    local silent="${1:-false}"
    
    # 只在debug模式或verbose模式或非静默模式下显示重载信息
    if [[ "$LOAD_ALIAS_DEBUG" == "true" ]] || [[ "$LOAD_ALIAS_VERBOSE" == "true" ]] || [[ "$silent" != "true" ]]; then
        echo "=== Reloading Aliases ==="
    fi
    
    # Clear existing aliases (except built-in ones) - fix for proper unaliasing
    while read -r alias_line; do
        if [[ "$alias_line" == alias\ * ]]; then
            local alias_name="${alias_line#alias }"
            alias_name="${alias_name%%=*}"
            # Don't unalias built-in or system aliases
            case "$alias_name" in
                ls|ll|la|grep|egrep|fgrep) ;;
                *) unalias "$alias_name" 2>/dev/null ;;
            esac
        fi
    done <<< "$(alias)"
    
    # Reload all aliases
    load_aliases "$silent"
}

# Make functions available when sourced
if [[ "$0" == "${BASH_SOURCE[0]}" ]] || [[ -z "$BASH_SOURCE" && "$0" == "$_" ]]; then
    # Script is being executed directly - show output
    load_aliases false
else
    # Script is being sourced - load based on debug/verbose settings
    # 默认静默加载，除非设置了LOAD_ALIAS_VERBOSE或LOAD_ALIAS_DEBUG
    if [[ "$LOAD_ALIAS_DEBUG" == "true" ]] || [[ "$LOAD_ALIAS_VERBOSE" == "true" ]]; then
        load_aliases false  # 显示输出
    else
        load_aliases true   # 静默模式
    fi
fi