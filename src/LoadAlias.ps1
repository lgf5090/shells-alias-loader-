# PowerShell Alias Loader - 100% 1:1 功能复刻，使用PowerShell函数
# 兼容PowerShell 3.0+，跨平台支持(Linux/macOS/Windows)
# 将别名转换为默认参数为空字符串的函数，避免PowerShell别名限制
#
# PowerShell -Command "& { . .\src\LoadAlias.ps1; Write-Host 'Loaded silently' }"
# PowerShell -Command "& { $env:LOAD_ALIAS_VERBOSE='true'; . .\src\LoadAlias.ps1; Write-Host 'Loaded with verbose info' }"
# PowerShell -Command "& { $env:LOAD_ALIAS_DEBUG='true'; . .\src\LoadAlias.ps1; Write-Host 'Loaded with debug info' }"
#
# # 静默加载（默认）
# . .\src\LoadAlias.ps1
#
# # 显示基本信息
# $env:LOAD_ALIAS_VERBOSE = 'true'
# . .\src\LoadAlias.ps1
#
# # 显示详细debug信息  
# $env:LOAD_ALIAS_DEBUG = 'true'
# . .\src\LoadAlias.ps1

# 兼容性检查 - 确保PowerShell 3.0+
if ($PSVersionTable.PSVersion.Major -lt 3) {
    Write-Error "This script requires PowerShell 3.0 or later. Current version: $($PSVersionTable.PSVersion)"
    return
}

# 全局缓存变量
if (-not (Get-Variable -Name '_PLATFORM_TYPE' -Scope Global -ErrorAction SilentlyContinue)) {
    $Global:_PLATFORM_TYPE = ""
}

# 平台检测函数
function Detect-Platform {
    if ([string]::IsNullOrEmpty($Global:_PLATFORM_TYPE)) {
        # 优先检查OSTYPE环境变量，与bash版本一致
        if (-not [string]::IsNullOrEmpty($env:OSTYPE)) {
            switch -Wildcard ($env:OSTYPE) {
                'linux-gnu*' {
                    if ($env:WSL_DISTRO_NAME -or $env:WSLENV) {
                        $Global:_PLATFORM_TYPE = "wsl"
                    } else {
                        $Global:_PLATFORM_TYPE = "linux"
                    }
                }
                'darwin*' { $Global:_PLATFORM_TYPE = "macos" }
                'cygwin' { $Global:_PLATFORM_TYPE = "cygwin" }
                'msys' { $Global:_PLATFORM_TYPE = "msys" }
                'win32' { $Global:_PLATFORM_TYPE = "win" }
                'freebsd*' { $Global:_PLATFORM_TYPE = "bsd" }
                'openbsd*' { $Global:_PLATFORM_TYPE = "bsd" }
                'netbsd*' { $Global:_PLATFORM_TYPE = "bsd" }
                default { $Global:_PLATFORM_TYPE = "unix" }
            }
        } else {
            # 备用：使用PowerShell内置变量或系统信息
            if ($IsWindows -or $env:OS -eq 'Windows_NT' -or [Environment]::OSVersion.Platform -eq 'Win32NT') {
                if ($env:WSL_DISTRO_NAME -or $env:WSLENV) {
                    $Global:_PLATFORM_TYPE = "wsl"
                } else {
                    $Global:_PLATFORM_TYPE = "windows"
                }
            } elseif ($IsLinux) {
                if ($env:WSL_DISTRO_NAME -or $env:WSLENV) {
                    $Global:_PLATFORM_TYPE = "wsl"
                } else {
                    $Global:_PLATFORM_TYPE = "linux"
                }
            } elseif ($IsMacOS) {
                $Global:_PLATFORM_TYPE = "macos"
            } else {
                $Global:_PLATFORM_TYPE = "unix"
            }
        }
        
        # 检查Git Bash，与bash版本一致
        if ($env:MSYSTEM -and $env:MSYSTEM.StartsWith('MINGW')) {
            $Global:_PLATFORM_TYPE = "gitbash"
        }
    }
    return $Global:_PLATFORM_TYPE
}

# 创建PowerShell函数（替代abbr/alias）
function New-PowerShellFunction {
    param(
        [string]$Name,
        [string]$Command
    )
    
    # 转义命令中的特殊字符
    $escapedCommand = $Command -replace '"', '""'
    
    # 创建函数定义，支持默认参数为空字符串
    $functionDef = @"
function global:$Name {
    param([string]`$Arguments = '')
    if ([string]::IsNullOrEmpty(`$Arguments)) {
        Invoke-Expression "$escapedCommand"
    } else {
        Invoke-Expression "$escapedCommand `$Arguments"
    }
}
"@
    
    # 在全局作用域中执行函数定义
    Invoke-Expression $functionDef
}

# 安全变量展开
function Expand-Variables {
    param([string]$Value)
    
    # 只处理$HOME展开，保持与Fish版本一致
    if ($Value -like '*$HOME*') {
        $Value = $Value -replace '\$HOME', $HOME
    }
    
    return $Value
}

# 验证别名名称
function Test-ValidName {
    param([string]$Name)
    
    if ([string]::IsNullOrWhiteSpace($Name)) {
        return $false
    }
    
    # 简单验证：不包含空格和特殊字符
    if ($Name -match '\s') {
        return $false
    }
    
    return $true
}

# 别名文件加载器
function Import-AliasFile {
    param(
        [string]$FilePath,
        [bool]$Silent = $false
    )
    
    if (-not (Test-Path $FilePath)) {
        return
    }
    
    # 只在debug模式或verbose模式或非静默模式下显示加载信息
    if ($env:LOAD_ALIAS_DEBUG -eq 'true' -or $env:LOAD_ALIAS_VERBOSE -eq 'true' -or -not $Silent) {
        Write-Host "Loading aliases from: $FilePath"
    }
    
    $platform = Detect-Platform
    $candidates = @()
    
    # 读取文件并收集候选别名
    $content = Get-Content $FilePath -ErrorAction SilentlyContinue
    foreach ($line in $content) {
        # 跳过空行和注释
        if ([string]::IsNullOrWhiteSpace($line) -or $line.TrimStart().StartsWith('#')) {
            continue
        }
        
        # 必须包含=
        if (-not ($line -like '*=*')) {
            continue
        }
        
        # 分割名称和命令
        $parts = $line.Split('=', 2)
        if ($parts.Count -ne 2) {
            continue
        }
        
        $namePart = $parts[0].Trim()
        $cmdPart = $parts[1].Trim()
        
        # 移除引号
        if (($cmdPart.StartsWith('"') -and $cmdPart.EndsWith('"')) -or 
            ($cmdPart.StartsWith("'") -and $cmdPart.EndsWith("'"))) {
            $cmdPart = $cmdPart.Substring(1, $cmdPart.Length - 2)
        }
        
        # 确定优先级和基础名称
        $baseName = ""
        $priority = 0
        
        # 按优先级检查后缀
        # 优先级105: PowerShell特定 (_PWSH, _POWERSHELL) - 无条件最高优先级
        if ($namePart -like '*_PWSH') {
            $baseName = $namePart -replace '_PWSH$', ''
            $priority = 105
        } elseif ($namePart -like '*_POWERSHELL') {
            $baseName = $namePart -replace '_POWERSHELL$', ''
            $priority = 105
        # 优先级104: 其他Shell特定 (_BASH, _ZSH, _FISH, _NU) - 但在PowerShell中不使用
        } elseif ($namePart -like '*_BASH') {
            # 在PowerShell中跳过其他shell特定后缀
            $priority = 0
        } elseif ($namePart -like '*_ZSH') {
            $priority = 0
        } elseif ($namePart -like '*_FISH') {
            $priority = 0
        } elseif ($namePart -like '*_NU') {
            $priority = 0
        } elseif ($namePart -like '*_SH') {
            $priority = 0
        } elseif ($namePart -like '*_KSH') {
            $priority = 0
        } elseif ($namePart -like '*_CSH') {
            $priority = 0
        } elseif ($namePart -like '*_TCSH') {
            $priority = 0
        # 优先级85: 特定平台 (_WSL, _CYGWIN, _MSYS, _MSYS2, _GITBASH, _GIT_BASH)
        } elseif ($namePart -like '*_WSL' -and $platform -eq 'wsl') {
            $baseName = $namePart -replace '_WSL$', ''
            $priority = 85
        } elseif ($namePart -like '*_CYGWIN' -and $platform -eq 'cygwin') {
            $baseName = $namePart -replace '_CYGWIN$', ''
            $priority = 85
        } elseif ($namePart -like '*_MSYS' -and $platform -eq 'msys') {
            $baseName = $namePart -replace '_MSYS$', ''
            $priority = 85
        } elseif ($namePart -like '*_MSYS2' -and $platform -eq 'msys2') {
            $baseName = $namePart -replace '_MSYS2$', ''
            $priority = 85
        } elseif ($namePart -like '*_GITBASH' -and $platform -eq 'gitbash') {
            $baseName = $namePart -replace '_GITBASH$', ''
            $priority = 85
        } elseif ($namePart -like '*_GIT_BASH' -and $platform -eq 'gitbash') {
            $baseName = $namePart -replace '_GIT_BASH$', ''
            $priority = 85
        # 优先级65: 平台 (_LINUX, _MACOS, _WIN, _WINDOWS, _BSD, _MAC)
        } elseif ($namePart -like '*_LINUX' -and $platform -eq 'linux') {
            $baseName = $namePart -replace '_LINUX$', ''
            $priority = 65
        } elseif ($namePart -like '*_MACOS' -and $platform -eq 'macos') {
            $baseName = $namePart -replace '_MACOS$', ''
            $priority = 65
        } elseif ($namePart -like '*_MAC' -and $platform -eq 'macos') {
            $baseName = $namePart -replace '_MAC$', ''
            $priority = 65
        } elseif ($namePart -like '*_WIN' -and $platform -eq 'windows') {
            $baseName = $namePart -replace '_WIN$', ''
            $priority = 65
        } elseif ($namePart -like '*_WINDOWS' -and $platform -eq 'windows') {
            $baseName = $namePart -replace '_WINDOWS$', ''
            $priority = 65
        } elseif ($namePart -like '*_BSD' -and $platform -eq 'bsd') {
            $baseName = $namePart -replace '_BSD$', ''
            $priority = 65
        # 优先级45: 通用平台 (_UNIX)
        } elseif ($namePart -like '*_UNIX') {
            if ($platform -in @('linux', 'macos', 'wsl', 'unix', 'bsd')) {
                $baseName = $namePart -replace '_UNIX$', ''
                $priority = 45
            }
        } else {
            # 优先级10: 无后缀的基础别名
            if (-not ($namePart -like '*_*')) {
                $baseName = $namePart
                $priority = 10
            }
        }
        
        # 添加到候选列表
        if ($priority -gt 0 -and (Test-ValidName $baseName)) {
            $candidates += @{
                BaseName = $baseName
                Priority = $priority
                Command = $cmdPart
                OriginalName = $namePart
            }
        }
    }
    
    # 按优先级处理候选项
    $processed = @()
    
    # 优先级105: PowerShell特定
    foreach ($item in ($candidates | Where-Object { $_.Priority -eq 105 })) {
        if ($item.BaseName -notin $processed) {
            $processed += $item.BaseName
            $expandedCmd = Expand-Variables $item.Command
            New-PowerShellFunction -Name $item.BaseName -Command $expandedCmd
            if ($env:LOAD_ALIAS_DEBUG -eq 'true') {
                Write-Host "  Set function $($item.BaseName)='$expandedCmd' (from $($item.OriginalName))"
            }
        }
    }
    
    # 优先级85: 特定平台
    foreach ($item in ($candidates | Where-Object { $_.Priority -eq 85 })) {
        if ($item.BaseName -notin $processed) {
            $processed += $item.BaseName
            $expandedCmd = Expand-Variables $item.Command
            New-PowerShellFunction -Name $item.BaseName -Command $expandedCmd
            if ($env:LOAD_ALIAS_DEBUG -eq 'true') {
                Write-Host "  Set function $($item.BaseName)='$expandedCmd' (from $($item.OriginalName))"
            }
        }
    }
    
    # 优先级65: 平台
    foreach ($item in ($candidates | Where-Object { $_.Priority -eq 65 })) {
        if ($item.BaseName -notin $processed) {
            $processed += $item.BaseName
            $expandedCmd = Expand-Variables $item.Command
            New-PowerShellFunction -Name $item.BaseName -Command $expandedCmd
            if ($env:LOAD_ALIAS_DEBUG -eq 'true') {
                Write-Host "  Set function $($item.BaseName)='$expandedCmd' (from $($item.OriginalName))"
            }
        }
    }
    
    # 优先级45: 通用平台
    foreach ($item in ($candidates | Where-Object { $_.Priority -eq 45 })) {
        if ($item.BaseName -notin $processed) {
            $processed += $item.BaseName
            $expandedCmd = Expand-Variables $item.Command
            New-PowerShellFunction -Name $item.BaseName -Command $expandedCmd
            if ($env:LOAD_ALIAS_DEBUG -eq 'true') {
                Write-Host "  Set function $($item.BaseName)='$expandedCmd' (from $($item.OriginalName))"
            }
        }
    }
    
    # 优先级10: 无后缀
    foreach ($item in ($candidates | Where-Object { $_.Priority -eq 10 })) {
        if ($item.BaseName -notin $processed) {
            $processed += $item.BaseName
            $expandedCmd = Expand-Variables $item.Command
            New-PowerShellFunction -Name $item.BaseName -Command $expandedCmd
            if ($env:LOAD_ALIAS_DEBUG -eq 'true') {
                Write-Host "  Set function $($item.BaseName)='$expandedCmd'"
            }
        }
    }
}

# 主加载函数
function Import-PowerShellAliases {
    param([bool]$Silent = $false)
    
    # 只在debug模式或verbose模式或非静默模式下显示标题
    if ($env:LOAD_ALIAS_DEBUG -eq 'true' -or $env:LOAD_ALIAS_VERBOSE -eq 'true' -or -not $Silent) {
        Write-Host "=== Loading Aliases (Shell: PowerShell) ==="
    }
    
    # 设置CONFIG_DIR
    $configDir = $env:CONFIG_DIR
    if ([string]::IsNullOrEmpty($configDir)) {
        $configDir = Join-Path $HOME '.cfgs'
    }
    
    # 按顺序加载文件
    $files = @(
        (Join-Path $HOME '.alias'),
        (Join-Path $configDir '.alias')
    )
    
    # 如果PWD不同，添加PWD/.alias
    $currentDir = Get-Location | Select-Object -ExpandProperty Path
    if ($currentDir -ne $HOME -and $currentDir -ne $configDir) {
        $files += Join-Path $currentDir '.alias'
    }
    
    foreach ($file in $files) {
        Import-AliasFile -FilePath $file -Silent $Silent
    }
    
    # 只在debug模式或verbose模式或非静默模式下显示完成信息
    if ($env:LOAD_ALIAS_DEBUG -eq 'true' -or $env:LOAD_ALIAS_VERBOSE -eq 'true' -or -not $Silent) {
        Write-Host "=== Aliases Loaded ==="
    }
}

# 自动加载

# 总是加载别名，交互模式决定是否显示信息
if ($env:LOAD_ALIAS_DEBUG -eq 'true' -or $env:LOAD_ALIAS_VERBOSE -eq 'true') {
    Import-PowerShellAliases -Silent $false  # 显示输出
} else {
    Import-PowerShellAliases -Silent $true   # 静默模式
}