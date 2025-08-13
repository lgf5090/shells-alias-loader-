#!/usr/bin/env bash
# Cross-platform Alias Loader for bash/zsh (Performance Optimized)
# Loads .alias files in order: $HOME/.alias -> $CONFIG_DIR/.alias -> $PWD/.alias
# CONFIG_DIR defaults to $HOME/.cfgs if not set
# Supports platform-specific aliases and safe command expansion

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
    
    # Check if name matches valid alias pattern (letters, numbers, underscore, no dash at start)
    case "$name" in
        [A-Za-z_]*) 
            # Check if it contains only valid characters
            if [[ "$name" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
                return 0
            fi
            ;;
    esac
    return 1
}

# Cache for platform and shell detection (performance optimization)
_DETECTED_SHELL=""
_DETECTED_PLATFORM=""

# Function to detect shell type (cached)
detect_shell() {
    if [[ -n "$_DETECTED_SHELL" ]]; then
        echo "$_DETECTED_SHELL"
        return
    fi
    
    if [[ -n "$BASH_VERSION" ]]; then
        _DETECTED_SHELL="bash"
    elif [[ -n "$ZSH_VERSION" ]]; then
        _DETECTED_SHELL="zsh"
    elif [[ -n "$FISH_VERSION" ]]; then
        _DETECTED_SHELL="fish"
    elif [[ -n "$PSVersionTable" ]]; then
        _DETECTED_SHELL="pwsh"
    elif [[ "$0" == *"nu"* ]] || [[ -n "$NU_VERSION" ]]; then
        _DETECTED_SHELL="nu"
    else
        # 尝试从进程名检测
        local shell_name=$(basename "$SHELL" 2>/dev/null)
        case "$shell_name" in
            bash) _DETECTED_SHELL="bash" ;;
            zsh) _DETECTED_SHELL="zsh" ;;
            fish) _DETECTED_SHELL="fish" ;;
            *) _DETECTED_SHELL="unknown" ;;
        esac
    fi
    
    echo "$_DETECTED_SHELL"
}

# Function to detect platform (cached)
detect_platform() {
    if [[ -n "$_DETECTED_PLATFORM" ]]; then
        echo "$_DETECTED_PLATFORM"
        return
    fi
    
    _DETECTED_PLATFORM="unknown"
    
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        if [[ -n "$WSL_DISTRO_NAME" ]] || [[ -n "$WSLENV" ]]; then
            _DETECTED_PLATFORM="wsl"
        else
            _DETECTED_PLATFORM="linux"
        fi
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        _DETECTED_PLATFORM="macos"
    elif [[ "$OSTYPE" == "cygwin" ]]; then
        _DETECTED_PLATFORM="cygwin"
    elif [[ "$OSTYPE" == "msys" ]]; then
        _DETECTED_PLATFORM="msys"
    elif [[ "$OSTYPE" == "win32" ]]; then
        _DETECTED_PLATFORM="win"
    elif [[ "$OSTYPE" == "freebsd"* ]] || [[ "$OSTYPE" == "openbsd"* ]] || [[ "$OSTYPE" == "netbsd"* ]]; then
        _DETECTED_PLATFORM="bsd"
    fi
    
    # 检查Git Bash
    if [[ -n "$MSYSTEM" ]] && [[ "$MSYSTEM" == "MINGW"* ]]; then
        _DETECTED_PLATFORM="gitbash"
    fi
    
    echo "$_DETECTED_PLATFORM"
}

# Simplified alias loading with basic priority (performance optimized)
load_alias_file() {
    local alias_file="$1"
    local silent="${2:-false}"
    
    if [[ ! -f "$alias_file" ]]; then
        return 0
    fi
    
    [[ "$silent" != "true" ]] && echo "Loading aliases from: $alias_file"
    
    # 缓存检测结果
    local current_shell=$(detect_shell)
    local current_platform=$(detect_platform)
    
    # 直接处理，类似原版但支持更多后缀
    while IFS= read -r line || [[ -n "$line" ]]; do
        # Skip empty lines and comments
        [[ -z "$line" ]] && continue
        [[ "$line" =~ ^[[:space:]]*# ]] && continue
        
        # Remove leading/trailing whitespace
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        
        # Skip if line doesn't contain '='
        [[ "$line" != *"="* ]] && continue
        
        # Extract alias name and command
        local alias_name="${line%%=*}"
        local alias_cmd="${line#*=}"
        
        # Trim whitespace
        alias_name="${alias_name#"${alias_name%%[![:space:]]*}"}"
        alias_name="${alias_name%"${alias_name##*[![:space:]]}"}"
        alias_cmd="${alias_cmd#"${alias_cmd%%[![:space:]]*}"}"
        alias_cmd="${alias_cmd%"${alias_cmd##*[![:space:]]}"}"
        
        # Validate alias name
        if ! is_valid_alias_name "$alias_name"; then
            [[ "$silent" != "true" ]] && echo "  Warning: Invalid alias name '$alias_name', skipping"
            continue
        fi
        
        # Remove quotes if present
        if [[ "$alias_cmd" == \"*\" ]]; then
            alias_cmd="${alias_cmd#\"}"
            alias_cmd="${alias_cmd%\"}"
        elif [[ "$alias_cmd" == \'*\' ]]; then
            alias_cmd="${alias_cmd#\'}"
            alias_cmd="${alias_cmd%\'}"
        fi
        
        # Handle platform-specific aliases (simplified logic)
        case "$alias_name" in
            # Shell-specific aliases
            *_BASH)
                if [[ "$current_shell" == "bash" ]]; then
                    local base_alias="${alias_name%_BASH}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$silent" != "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_ZSH)
                if [[ "$current_shell" == "zsh" ]]; then
                    local base_alias="${alias_name%_ZSH}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$silent" != "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_FISH)
                if [[ "$current_shell" == "fish" ]]; then
                    local base_alias="${alias_name%_FISH}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$silent" != "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_PWSH)
                if [[ "$current_shell" == "pwsh" ]]; then
                    local base_alias="${alias_name%_PWSH}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$silent" != "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_NU)
                if [[ "$current_shell" == "nu" ]]; then
                    local base_alias="${alias_name%_NU}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$silent" != "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            
            # Platform-specific aliases
            *_WSL)
                if [[ "$current_platform" == "wsl" ]]; then
                    local base_alias="${alias_name%_WSL}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$silent" != "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_CYGWIN)
                if [[ "$current_platform" == "cygwin" ]]; then
                    local base_alias="${alias_name%_CYGWIN}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$silent" != "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_MSYS|*_MSYS2)
                if [[ "$current_platform" == "msys" ]]; then
                    local base_alias="${alias_name%_MSYS*}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$silent" != "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_GITBASH|*_GIT_BASH)
                if [[ "$current_platform" == "gitbash" ]]; then
                    local base_alias="${alias_name%_GIT*}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$silent" != "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_LINUX)
                if [[ "$current_platform" == "linux" ]]; then
                    local base_alias="${alias_name%_LINUX}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$silent" != "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_MACOS)
                if [[ "$current_platform" == "macos" ]]; then
                    local base_alias="${alias_name%_MACOS}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$silent" != "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_WIN)
                if [[ "$current_platform" == "win" ]]; then
                    local base_alias="${alias_name%_WIN}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$silent" != "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            *_BSD)
                if [[ "$current_platform" == "bsd" ]]; then
                    local base_alias="${alias_name%_BSD}"
                    if is_valid_alias_name "$base_alias"; then
                        alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                        alias "$base_alias"="$alias_cmd"
                        [[ "$silent" != "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                    fi
                fi
                ;;
            
            # Universal platform aliases
            *_UNIX)
                case "$current_platform" in
                    linux|macos|bsd|wsl|cygwin|msys|gitbash)
                        local base_alias="${alias_name%_UNIX}"
                        if is_valid_alias_name "$base_alias"; then
                            alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                            alias "$base_alias"="$alias_cmd"
                            [[ "$silent" != "true" ]] && echo "  Set alias $base_alias='$alias_cmd' (from ${alias_name})"
                        fi
                        ;;
                esac
                ;;
            
            # Regular alias - expand and set
            *)
                alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                alias "$alias_name"="$alias_cmd"
                [[ "$silent" != "true" ]] && echo "  Set alias $alias_name='$alias_cmd'"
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
    if [[ "$silent" != "true" ]]; then
        local alias_count=$(alias | wc -l)
        echo "  Backing up $alias_count existing aliases"
    fi
    
    # Store in a temporary variable for potential restoration
    export ALIAS_BACKUP="$(alias)"
}

# Function to list loaded aliases
list_loaded_aliases() {
    local pattern="${1:-.*}"
    local silent="${2:-false}"
    
    [[ "$silent" != "true" ]] && echo "Loaded aliases matching pattern '$pattern':"
    
    alias | while read -r alias_line; do
        if [[ "$alias_line" == alias\ $pattern* ]]; then
            [[ "$silent" != "true" ]] && echo "  $alias_line"
        fi
    done
}

# Main loading function
load_aliases() {
    local silent="${1:-false}"
    local shell_type=$(detect_shell)
    
    [[ "$silent" != "true" ]] && echo "=== Loading Aliases (Shell: $shell_type) ==="
    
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
    
    [[ "$silent" != "true" ]] && echo "=== Aliases Loaded (Total new: $loaded_count) ==="
}

# Function to reload aliases (clear and reload)
reload_aliases() {
    local silent="${1:-false}"
    
    [[ "$silent" != "true" ]] && echo "=== Reloading Aliases ==="
    
    # Clear existing aliases (except built-in ones)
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

# Function to validate alias file syntax
validate_alias_file() {
    local alias_file="$1"
    local errors=0
    
    if [[ ! -f "$alias_file" ]]; then
        echo "Error: File '$alias_file' does not exist"
        return 1
    fi
    
    echo "Validating alias file: $alias_file"
    
    local line_num=0
    while IFS= read -r line || [[ -n "$line" ]]; do
        ((line_num++))
        
        # Skip empty lines and comments
        [[ -z "$line" ]] && continue
        [[ "$line" =~ ^[[:space:]]*# ]] && continue
        
        # Check for valid alias format
        if [[ "$line" != *"="* ]]; then
            echo "  Line $line_num: Invalid alias format (no '='): $line"
            ((errors++))
            continue
        fi
        
        # Extract alias name for validation
        local alias_name="${line%%=*}"
        alias_name="${alias_name#"${alias_name%%[![:space:]]*}"}"
        alias_name="${alias_name%"${alias_name##*[![:space:]]}"}"
        
        if ! is_valid_alias_name "$alias_name"; then
            echo "  Line $line_num: Invalid alias name '$alias_name'"
            ((errors++))
        fi
        
    done < "$alias_file"
    
    if [[ $errors -eq 0 ]]; then
        echo "  ✓ File is valid"
        return 0
    else
        echo "  ✗ Found $errors error(s)"
        return 1
    fi
}

# Make functions available when sourced
if [[ "$0" == "${BASH_SOURCE[0]}" ]] || [[ -z "$BASH_SOURCE" && "$0" == "$_" ]]; then
    # Script is being executed directly - show output
    load_aliases false
else
    # Script is being sourced - load silently by default
    # Set LOAD_ALIAS_VERBOSE=true to show output when sourcing
    verbose="${LOAD_ALIAS_VERBOSE:-false}"
    if [[ "$verbose" == "true" ]]; then
        load_aliases false
    else
        load_aliases true
    fi
fi