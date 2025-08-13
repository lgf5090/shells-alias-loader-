#!/usr/bin/env bash
# Cross-platform Alias Loader for bash/zsh (Final Optimized Version)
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
        elif [[ -n "$FISH_VERSION" ]]; then
            _SHELL_TYPE="fish"
        elif [[ -n "$PSVersionTable" ]]; then
            _SHELL_TYPE="pwsh"
        elif [[ "$0" == *"nu"* ]] || [[ -n "$NU_VERSION" ]]; then
            _SHELL_TYPE="nu"
        else
            # 尝试从进程名检测
            local shell_name=$(basename "$SHELL" 2>/dev/null)
            case "$shell_name" in
                bash) _SHELL_TYPE="bash" ;;
                zsh) _SHELL_TYPE="zsh" ;;
                fish) _SHELL_TYPE="fish" ;;
                *) _SHELL_TYPE="unknown" ;;
            esac
        fi
    fi
    echo "$_SHELL_TYPE"
}

# Fast platform detection (cached)
detect_platform() {
    if [[ -z "$_PLATFORM_TYPE" ]]; then
        _PLATFORM_TYPE="unknown"
        
        if [[ "$OSTYPE" == "linux-gnu"* ]]; then
            if [[ -n "$WSL_DISTRO_NAME" ]] || [[ -n "$WSLENV" ]]; then
                _PLATFORM_TYPE="wsl"
            else
                _PLATFORM_TYPE="linux"
            fi
        elif [[ "$OSTYPE" == "darwin"* ]]; then
            _PLATFORM_TYPE="macos"
        elif [[ "$OSTYPE" == "cygwin" ]]; then
            _PLATFORM_TYPE="cygwin"
        elif [[ "$OSTYPE" == "msys" ]]; then
            _PLATFORM_TYPE="msys"
        elif [[ "$OSTYPE" == "win32" ]]; then
            _PLATFORM_TYPE="win"
        elif [[ "$OSTYPE" == "freebsd"* ]] || [[ "$OSTYPE" == "openbsd"* ]] || [[ "$OSTYPE" == "netbsd"* ]]; then
            _PLATFORM_TYPE="bsd"
        fi
        
        # Check Git Bash
        if [[ -n "$MSYSTEM" ]] && [[ "$MSYSTEM" == "MINGW"* ]]; then
            _PLATFORM_TYPE="gitbash"
        fi
    fi
    echo "$_PLATFORM_TYPE"
}

# Fast priority check for aliases (performance optimized)
get_alias_priority() {
    local alias_name="$1"
    local current_shell="$2"
    local current_platform="$3"
    
    case "$alias_name" in
        # Shell-specific aliases (highest priority: 100+)
        *_BASH) [[ "$current_shell" == "bash" ]] && echo 105 || echo 0 ;;
        *_ZSH) [[ "$current_shell" == "zsh" ]] && echo 105 || echo 0 ;;
        *_FISH) [[ "$current_shell" == "fish" ]] && echo 105 || echo 0 ;;
        *_PWSH) [[ "$current_shell" == "pwsh" ]] && echo 105 || echo 0 ;;
        *_NU) [[ "$current_shell" == "nu" ]] && echo 105 || echo 0 ;;
        
        # Platform-specific aliases (priority: 80+)
        *_WSL) [[ "$current_platform" == "wsl" ]] && echo 85 || echo 0 ;;
        *_CYGWIN) [[ "$current_platform" == "cygwin" ]] && echo 85 || echo 0 ;;
        *_MSYS|*_MSYS2) [[ "$current_platform" == "msys" ]] && echo 85 || echo 0 ;;
        *_GITBASH|*_GIT_BASH) [[ "$current_platform" == "gitbash" ]] && echo 85 || echo 0 ;;
        
        # OS-specific aliases (priority: 60+)
        *_LINUX) [[ "$current_platform" == "linux" ]] && echo 65 || echo 0 ;;
        *_MACOS) [[ "$current_platform" == "macos" ]] && echo 65 || echo 0 ;;
        *_WIN) [[ "$current_platform" == "win" ]] && echo 65 || echo 0 ;;
        *_BSD) [[ "$current_platform" == "bsd" ]] && echo 65 || echo 0 ;;
        
        # Universal platform aliases (priority: 40+)
        *_UNIX)
            case "$current_platform" in
                linux|macos|bsd|wsl|cygwin|msys|gitbash) echo 45 ;;
                *) echo 0 ;;
            esac
            ;;
        
        # Base aliases (lowest priority: 10)
        *) echo 10 ;;
    esac
}

# Optimized alias loading with priority support
load_alias_file() {
    local alias_file="$1"
    local silent="${2:-false}"
    
    if [[ ! -f "$alias_file" ]]; then
        return 0
    fi
    
    [[ "$silent" != "true" ]] && echo "Loading aliases from: $alias_file"
    
    # Cache detection results once per file
    local current_shell=$(detect_shell)
    local current_platform=$(detect_platform)
    
    # Simple associative array for tracking best aliases (bash 4+ compatible)
    local -A best_aliases 2>/dev/null || {
        # Fallback for older bash versions - use simple processing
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
            
            # Check priority and process
            local priority=$(get_alias_priority "$alias_name" "$current_shell" "$current_platform")
            if [[ $priority -gt 0 ]]; then
                # Determine base name
                local base_name="$alias_name"
                case "$alias_name" in
                    *_BASH|*_ZSH|*_FISH|*_PWSH|*_NU|*_WSL|*_CYGWIN|*_MSYS|*_MSYS2|*_GITBASH|*_GIT_BASH|*_LINUX|*_MACOS|*_WIN|*_BSD|*_UNIX)
                        base_name="${alias_name%_*}"
                        ;;
                esac
                
                # Set alias directly (later ones with higher priority will override)
                if is_valid_alias_name "$base_name"; then
                    alias_cmd=$(safe_expand_alias_vars "$alias_cmd")
                    alias "$base_name"="$alias_cmd"
                    [[ "$silent" != "true" ]] && echo "  Set alias $base_name='$alias_cmd'"
                fi
            fi
        done < "$alias_file"
        return 0
    }
    
    # For bash 4+ with associative arrays
    local -A alias_priorities
    
    # First pass: collect all aliases with priorities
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
        
        # Check priority
        local priority=$(get_alias_priority "$alias_name" "$current_shell" "$current_platform")
        if [[ $priority -gt 0 ]]; then
            # Determine base name
            local base_name="$alias_name"
            case "$alias_name" in
                *_BASH|*_ZSH|*_FISH|*_PWSH|*_NU|*_WSL|*_CYGWIN|*_MSYS|*_MSYS2|*_GITBASH|*_GIT_BASH|*_LINUX|*_MACOS|*_WIN|*_BSD|*_UNIX)
                    base_name="${alias_name%_*}"
                    ;;
            esac
            
            # Store if this is the best priority so far
            if [[ -z "${alias_priorities[$base_name]}" ]] || [[ $priority -gt ${alias_priorities[$base_name]} ]]; then
                alias_priorities[$base_name]=$priority
                best_aliases[$base_name]="$alias_cmd"
            fi
        fi
    done < "$alias_file"
    
    # Second pass: set the best aliases
    for base_name in "${!best_aliases[@]}"; do
        if is_valid_alias_name "$base_name"; then
            local best_command="${best_aliases[$base_name]}"
            best_command=$(safe_expand_alias_vars "$best_command")
            alias "$base_name"="$best_command"
            [[ "$silent" != "true" ]] && echo "  Set alias $base_name='$best_command'"
        fi
    done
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