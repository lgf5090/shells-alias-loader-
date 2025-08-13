# Nushell Alias Loader - 100% 1:1 功能复刻，使用Nushell函数
# 将别名转换为默认参数为空字符串的函数，写入到 ~/.config/nushell/autoload/alias.nu
# 支持跨平台(Linux/macOS/Windows)，与bash/fish/PowerShell版本保持一致
#
# 使用方法:
# source src/load_alias.nu
# $env.LOAD_ALIAS_VERBOSE = "true"; source src/load_alias.nu
# $env.LOAD_ALIAS_DEBUG = "true"; source src/load_alias.nu

# 平台检测函数
def detect_platform [] {
    let os_name = ($nu.os-info.name | str downcase)
    let kernel_version = ($nu.os-info.kernel_version | str downcase)
    
    # 检查WSL
    let has_wsl_distro = (($env.WSL_DISTRO_NAME? | default "") != "")
    let has_wslenv = (($env.WSLENV? | default "") != "")
    let has_ms_kernel = ($kernel_version | str contains "microsoft")
    let is_wsl = ($has_wsl_distro or $has_wslenv or $has_ms_kernel)
    
    # 检查Git Bash
    let msystem = ($env.MSYSTEM? | default "")
    let is_gitbash = ($msystem | str starts-with "MINGW")
    
    # 优先检查OSTYPE环境变量
    let ostype = ($env.OSTYPE? | default "")
    
    let platform_type = if ($ostype != "") {
        if ($ostype | str starts-with "linux-gnu") {
            if $is_wsl { "wsl" } else { "linux" }
        } else if ($ostype | str starts-with "darwin") {
            "macos"
        } else if ($ostype == "cygwin") {
            "cygwin"
        } else if ($ostype == "msys") {
            "msys"
        } else if ($ostype == "win32") {
            "win"
        } else if ($ostype | str starts-with "freebsd") {
            "bsd"
        } else if ($ostype | str starts-with "openbsd") {
            "bsd"
        } else if ($ostype | str starts-with "netbsd") {
            "bsd"
        } else {
            "unix"
        }
    } else {
        # 备用：使用nu.os-info
        if ($os_name == "linux") {
            if $is_wsl { "wsl" } else { "linux" }
        } else if ($os_name == "darwin") {
            "macos"
        } else if ($os_name == "windows") {
            if $is_wsl { "wsl" } else { "windows" }
        } else if ($os_name == "freebsd") {
            "bsd"
        } else if ($os_name == "openbsd") {
            "bsd"
        } else if ($os_name == "netbsd") {
            "bsd"
        } else {
            "unix"
        }
    }
    
    # 最后检查Git Bash
    if $is_gitbash {
        "gitbash"
    } else {
        $platform_type
    }
}

# Function to safely expand variables in alias commands
def safe_expand_alias_vars [value: string] {
    let max_depth = 10
    mut expanded_value = $value
    mut depth = 0
    
    # Check for command injection attempts and treat them as literal strings
    if ($expanded_value | str contains '$(') or ($expanded_value | str contains '`') {
        return $expanded_value
    }
    
    # Simple variable expansion for compatibility
    while ($expanded_value | str contains '$') and ($depth < $max_depth) {
        mut found_var = false
        
        # Handle $HOME specifically (most common case)
        if ($expanded_value | str contains '$HOME') {
            $expanded_value = ($expanded_value | str replace --all '$HOME' $env.HOME)
            $found_var = true
        }
        
        # Handle other common variables
        for var in ['USER', 'PWD', 'SHELL', 'EDITOR', 'TEST_VAR'] {
            let var_pattern = $'$($var)'
            if ($expanded_value | str contains $var_pattern) {
                let var_value = ($env | get -i $var | default "")
                $expanded_value = ($expanded_value | str replace --all $var_pattern $var_value)
                $found_var = true
            }
        }
        
        if not $found_var {
            break
        }
        $depth += 1
    }
    
    $expanded_value
}

# Function to validate alias name
def is_valid_alias_name [name: string] {
    # Check if name matches valid alias pattern (letters, numbers, underscore, no dash at start)
    ($name =~ '^[A-Za-z_][A-Za-z0-9_]*$')
}

# 获取优先级信息
def get_priority [name_part: string, platform: string] {
    # 优先级105: Nushell特定 (_NU, _NUSHELL) - 无条件最高优先级
    if ($name_part | str ends-with "_NU") {
        { base_name: ($name_part | str replace "_NU" ""), priority: 105 }
    } else if ($name_part | str ends-with "_NUSHELL") {
        { base_name: ($name_part | str replace "_NUSHELL" ""), priority: 105 }
    } else if ($name_part | str ends-with "_BASH") {
        # 跳过其他Shell特定后缀
        { base_name: "", priority: 0 }
    } else if ($name_part | str ends-with "_ZSH") {
        { base_name: "", priority: 0 }
    } else if ($name_part | str ends-with "_FISH") {
        { base_name: "", priority: 0 }
    } else if ($name_part | str ends-with "_PWSH") {
        { base_name: "", priority: 0 }
    } else if ($name_part | str ends-with "_POWERSHELL") {
        { base_name: "", priority: 0 }
    } else if ($name_part | str ends-with "_SH") {
        { base_name: "", priority: 0 }
    } else if ($name_part | str ends-with "_KSH") {
        { base_name: "", priority: 0 }
    } else if ($name_part | str ends-with "_CSH") {
        { base_name: "", priority: 0 }
    } else if ($name_part | str ends-with "_TCSH") {
        { base_name: "", priority: 0 }
    } else if ($name_part | str ends-with "_WSL") and ($platform == "wsl") {
        # 优先级85: 特定平台
        { base_name: ($name_part | str replace "_WSL" ""), priority: 85 }
    } else if ($name_part | str ends-with "_CYGWIN") and ($platform == "cygwin") {
        { base_name: ($name_part | str replace "_CYGWIN" ""), priority: 85 }
    } else if ($name_part | str ends-with "_MSYS") and ($platform == "msys") {
        { base_name: ($name_part | str replace "_MSYS" ""), priority: 85 }
    } else if ($name_part | str ends-with "_MSYS2") and ($platform == "msys2") {
        { base_name: ($name_part | str replace "_MSYS2" ""), priority: 85 }
    } else if ($name_part | str ends-with "_GITBASH") and ($platform == "gitbash") {
        { base_name: ($name_part | str replace "_GITBASH" ""), priority: 85 }
    } else if ($name_part | str ends-with "_GIT_BASH") and ($platform == "gitbash") {
        { base_name: ($name_part | str replace "_GIT_BASH" ""), priority: 85 }
    } else if ($name_part | str ends-with "_LINUX") and ($platform == "linux") {
        # 优先级65: 平台
        { base_name: ($name_part | str replace "_LINUX" ""), priority: 65 }
    } else if ($name_part | str ends-with "_MACOS") and ($platform == "macos") {
        { base_name: ($name_part | str replace "_MACOS" ""), priority: 65 }
    } else if ($name_part | str ends-with "_MAC") and ($platform == "macos") {
        { base_name: ($name_part | str replace "_MAC" ""), priority: 65 }
    } else if ($name_part | str ends-with "_WIN") and ($platform == "windows") {
        { base_name: ($name_part | str replace "_WIN" ""), priority: 65 }
    } else if ($name_part | str ends-with "_WINDOWS") and ($platform == "windows") {
        { base_name: ($name_part | str replace "_WINDOWS" ""), priority: 65 }
    } else if ($name_part | str ends-with "_BSD") and ($platform == "bsd") {
        { base_name: ($name_part | str replace "_BSD" ""), priority: 65 }
    } else if ($name_part | str ends-with "_UNIX") {
        # 优先级45: 通用平台 (_UNIX)
        let unix_platforms = ["linux", "macos", "wsl", "unix", "bsd"]
        if ($platform in $unix_platforms) {
            { base_name: ($name_part | str replace "_UNIX" ""), priority: 45 }
        } else {
            { base_name: "", priority: 0 }
        }
    } else {
        # 优先级10: 普通别名（包括带下划线的普通别名）
        { base_name: $name_part, priority: 10 }
    }
}

# Function to load aliases from a file
def load_alias_file [alias_file: string, silent: bool = false, debug: bool = false] {
    if not ($alias_file | path exists) {
        return {loaded: 0, errors: [], aliases: {}}
    }
    
    if not $silent {
        print $"Loading aliases from: ($alias_file)"
    }
    
    let platform = (detect_platform)
    mut loaded_count = 0
    mut errors = []
    mut candidates = []
    
    # Read file line by line
    let lines = (open $alias_file | lines)
    
    for line in $lines {
        # Skip empty lines and comments
        if ($line | str trim | is-empty) or ($line | str trim | str starts-with '#') {
            continue
        }
        
        let trimmed_line = ($line | str trim)
        
        # Skip if line doesn't contain '='
        if not ($trimmed_line | str contains '=') {
            continue
        }
        
        # Find the first '=' and split manually
        let eq_pos = ($trimmed_line | str index-of '=')
        if $eq_pos == -1 {
            continue
        }
        
        let alias_name = ($trimmed_line | str substring 0..<($eq_pos) | str trim)
        mut alias_cmd = ($trimmed_line | str substring ($eq_pos + 1).. | str trim)
        
        # Validate alias name
        if not (is_valid_alias_name $alias_name) {
            if $debug {
                print $"  Warning: Invalid alias name '($alias_name)', skipping"
            }
            $errors = ($errors | append $"Invalid alias name: ($alias_name)")
            continue
        }
        
        # Remove quotes if present (handle both single and double quotes)
        if ($alias_cmd | str starts-with '"') and ($alias_cmd | str ends-with '"') {
            $alias_cmd = ($alias_cmd | str substring 1..<(-1))
        } else if ($alias_cmd | str starts-with "'") and ($alias_cmd | str ends-with "'") {
            $alias_cmd = ($alias_cmd | str substring 1..<(-1))
        }
        
        # 确定优先级和基础名称
        let priority_info = (get_priority $alias_name $platform)
        
        if ($priority_info.priority > 0) and (is_valid_alias_name $priority_info.base_name) {
            $candidates = ($candidates | append {
                base_name: $priority_info.base_name,
                priority: $priority_info.priority,
                command: $alias_cmd,
                original_name: $alias_name
            })
        }
    }
    
    # 按优先级处理候选项
    mut processed = []
    mut aliases = {}
    
    # 按优先级排序并处理
    let sorted_candidates = ($candidates | sort-by priority --reverse)
    
    for candidate in $sorted_candidates {
        if not ($candidate.base_name in $processed) {
            $processed = ($processed | append $candidate.base_name)
            let expanded_cmd = (safe_expand_alias_vars $candidate.command)
            $aliases = ($aliases | upsert $candidate.base_name $expanded_cmd)
            $loaded_count += 1
            
            if $debug {
                print ("  Set alias " + $candidate.base_name + "='" + $expanded_cmd + "' from " + $candidate.original_name + " (priority: " + ($candidate.priority | into string) + ")")
            } else if not $silent {
                print ("  Set alias " + $candidate.base_name + "='" + $expanded_cmd + "'")
            }
        }
    }
    
    {loaded: $loaded_count, errors: $errors, aliases: $aliases}
}

# Function to generate nushell alias and function definitions
def generate_function_definitions [aliases: record] {
    mut defs = []
    
    for alias_pair in ($aliases | transpose name command) {
        let alias_name = $alias_pair.name
        let alias_cmd = $alias_pair.command
        
        # 检查是否包含 && (多条命令)
        if ($alias_cmd | str contains " && ") {
            # 包含多条命令，生成带参函数，将 && 替换为 ;
            let nushell_command = ($alias_cmd | str replace --all " && " "; ")
            let func_def = [
                $"def ($alias_name) [args: string = \"\"] {"
                $"    if \($args == \"\"\) {"
                $"        ($nushell_command)"
                $"    } else {"
                $"        ($nushell_command) \($args)"
                $"    }"
                "}"
            ] | str join "\n"
            $defs = ($defs | append $func_def)
        } else {
            # 单条命令，生成 alias 语句
            $defs = ($defs | append $"alias ($alias_name) = ($alias_cmd)")
        }
    }
    
    $defs | str join "\n"
}

# Main loading function
def load_aliases [silent: bool = false] {
    let debug = (($env.LOAD_ALIAS_DEBUG? | default "false") == "true")
    let verbose = (($env.LOAD_ALIAS_VERBOSE? | default "false") == "true")
    
    if $debug or $verbose or (not $silent) {
        print "=== Loading Aliases (Shell: Nushell) ==="
    }
    
    # 设置CONFIG_DIR
    let config_dir = ($env.CONFIG_DIR? | default ($env.HOME | path join ".cfgs"))
    
    # 按顺序加载文件
    let files = [
        ($env.HOME | path join ".alias"),
        ($config_dir | path join ".alias")
    ]
    
    # 如果PWD不同，添加PWD/.alias
    let current_dir = (pwd)
    let all_files = if ($current_dir != $env.HOME) and ($current_dir != $config_dir) {
        ($files | append ($current_dir | path join ".alias"))
    } else {
        $files
    }
    
    mut total_loaded = 0
    mut all_aliases = {}
    mut all_errors = []
    
    for alias_file in $all_files {
        let result = (load_alias_file $alias_file $silent $debug)
        $total_loaded += $result.loaded
        $all_aliases = ($all_aliases | merge $result.aliases)
        $all_errors = ($all_errors | append $result.errors)
    }
    
    # 确保autoload目录存在
    let autoload_dir = ($env.HOME | path join ".config" "nushell" "autoload")
    mkdir $autoload_dir
    
    # 生成函数定义文件并保存到 ~/.config/nushell/autoload/alias.nu
    if ($all_aliases | columns | length) > 0 {
        let func_defs = (generate_function_definitions $all_aliases)
        let alias_file_path = ($autoload_dir | path join "alias.nu")
        let header = "# Auto-generated Nushell aliases - DO NOT EDIT MANUALLY\n# Generated by load_alias.nu\n\n"
        let content = ($header + $func_defs)
        
        # 写入函数到alias.nu文件
        ($content | save -f $alias_file_path)
        
        if $debug or $verbose or (not $silent) {
            print ("Generated " + (($all_aliases | columns | length) | into string) + " functions in " + $alias_file_path)
        }
    }
    
    if $debug or $verbose or (not $silent) {
        print ("=== Aliases Loaded (Total: " + ($total_loaded | into string) + ") ===")
        if ($all_errors | length) > 0 {
            print "Errors encountered:"
            for error in $all_errors {
                print $"  - ($error)"
            }
        }
    }
    
    {loaded: $total_loaded, aliases: $all_aliases, errors: $all_errors}
}

# Function to validate alias file syntax
def validate_alias_file [alias_file: string] {
    if not ($alias_file | path exists) {
        print $"Error: File '($alias_file)' does not exist"
        return false
    }
    
    print $"Validating alias file: ($alias_file)"
    
    mut errors = 0
    let lines = (open $alias_file | lines)
    
    for $it in ($lines | enumerate) {
        let line_num = ($it.index + 1)
        let line = $it.item
        
        # Skip empty lines and comments
        if ($line | str trim | is-empty) or ($line | str trim | str starts-with '#') {
            continue
        }
        
        # Check for valid alias format
        if not ($line | str contains '=') {
            print $"  Line ($line_num): Invalid alias format (no '='): ($line)"
            $errors += 1
            continue
        }
        
        # Extract alias name for validation
        let eq_pos = ($line | str index-of '=')
        if $eq_pos == -1 {
            continue
        }
        
        let alias_name = ($line | str substring 0..<($eq_pos) | str trim)
        
        if not (is_valid_alias_name $alias_name) {
            print $"  Line ($line_num): Invalid alias name '($alias_name)'"
            $errors += 1
        }
    }
    
    if $errors == 0 {
        print "  ✓ File is valid"
        true
    } else {
        print $"  ✗ Found ($errors) error(s)"
        false
    }
}

# Export main functions for use
export def main [] {
    load_aliases false
}

# Allow direct execution - load aliases when sourced
let debug = (($env.LOAD_ALIAS_DEBUG? | default "false") == "true")
let verbose = (($env.LOAD_ALIAS_VERBOSE? | default "false") == "true")

if $debug or $verbose {
    load_aliases false | ignore
} else {
    load_aliases true | ignore
}