# alias function refer to fish version(/usr/share/fish/functions/alias.fish)
# 使用方法
# $aliasContent = Get-Content .alias.xsh -Raw
# Invoke-Expression "$aliasContent"
function alias {
    <#
    .SYNOPSIS
        Creates a function wrapping a command (Fish-style alias implementation)
    .DESCRIPTION
        Fish-compatible alias function that creates wrapper functions instead of simple aliases
    .PARAMETER Help
        Show help information
    .PARAMETER Save
        Save the alias function to profile (equivalent to Fish's funcsave)
    .PARAMETER Name
        The alias name
    .PARAMETER Body
        The command to wrap
    #>
    
    [CmdletBinding()]
    param(
        [Alias('h')]
        [switch]$Help,
        
        [Alias('s')]
        [switch]$Save,
        
        [Parameter(ValueFromRemainingArguments=$true)]
        [string[]]$Arguments
    )
    
    # Show help
    if ($Help) {
        Write-Host @"
alias - Creates a function wrapping a command

Usage:
    alias [NAME=BODY | NAME BODY]
    alias -h/--help
    alias -s/--save NAME=BODY

Options:
    -h, --help    Show this help
    -s, --save    Save the alias function to profile

Examples:
    alias ll='ls -la'        # Create alias ll
    alias ll 'ls -la'        # Alternative syntax
    alias                    # List all aliases
    alias -s ll='ls -la'     # Create and save alias
"@
        return
    }
    
    # If no arguments, list all aliases
    if (-not $Arguments) {
        Get-ChildItem Function:\ | Where-Object {
            $_.Definition -match "^# alias " -or 
            ($_.Definition -match "^\s*#.*alias" -and $_.Definition -match "\`$args")
        } | ForEach-Object {
            # Extract original alias command from function definition
            $definition = $_.Definition
            if ($definition -match "^# alias (.+)") {
                $originalCmd = $matches[1]
                Write-Host "alias $($_.Name) $(ConvertTo-EscapedString $originalCmd)"
            }
        }
        return
    }
    
    # Parse arguments - max 2 args
    if ($Arguments.Count -gt 2) {
        Write-Error "alias: too many arguments"
        return
    }
    
    $name = ""
    $body = ""
    
    if ($Arguments.Count -eq 1) {
        # Format: "name=value"
        if ($Arguments[0] -match '^([^=]+)=(.*)$') {
            $name = $matches[1]
            $body = $matches[2]
        } else {
            Write-Error "alias: invalid format. Use 'name=value' or 'name value'"
            return
        }
    } elseif ($Arguments.Count -eq 2) {
        # Format: "name value"
        $name = $Arguments[0]
        $body = $Arguments[1]
    }
    
    # Sanity checks
    if ([string]::IsNullOrEmpty($name)) {
        Write-Error "alias: name cannot be empty"
        return
    }
    
    if ([string]::IsNullOrEmpty($body)) {
        Write-Error "alias: body cannot be empty"
        return
    }
    
    # Parse first and last word from body
    $words = $body -split '\s+' | Where-Object { $_ -ne '' }
    $firstWord = $words[0]
    # $lastWord = $words[-1]
    
    # Prevent infinite recursion
    $prefix = ""
    if ($firstWord -eq $name) {
        # Check if it's a builtin command
        $builtins = @('Get-ChildItem', 'Set-Location', 'Get-Content', 'Copy-Item', 'Move-Item', 'Remove-Item', 'New-Item', 'Get-Process', 'Stop-Process', 'Start-Process')
        if ($name -in $builtins -or (Get-Command $name -CommandType Cmdlet -ErrorAction SilentlyContinue)) {
            # For PowerShell cmdlets, we don't need special prefix
            $prefix = ""
        } else {
            # Use full path or command to avoid recursion
            try {
                $cmd = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue
                if ($cmd) {
                    $prefix = "& '$($cmd.Source)'"
                } else {
                    $prefix = "& (Get-Command '$name' -CommandType Application)"
                }
            } catch {
                $prefix = "cmd /c"
            }
        }
    }
    
    # Create the function definition
    $originalCommand = if ($Arguments.Count -eq 1) { $Arguments[0] } else { "$($Arguments[0]) $($Arguments[1])" }
    $functionDef = @"
function global:$name {
    # alias $originalCommand
    if (`$args.Count -eq 0) {
        $prefix $body
    } else {
        $prefix $body @args
    }
}
"@
    
    # Execute the function definition
    try {
        Invoke-Expression $functionDef
        
        # Save to profile if requested
        if ($Save) {
            if (-not $PROFILE) {
                Write-Error "alias: no profile path defined"
                return
            }
            
            # Ensure profile directory exists
            $profileDir = Split-Path $PROFILE -Parent
            if (-not (Test-Path $profileDir)) {
                New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
            }
            
            # Append to profile
            Add-Content -Path $PROFILE -Value "`n$functionDef" -Encoding UTF8
            Write-Host "alias: saved function '$name' to profile"
        }
        
    } catch {
        Write-Error "alias: failed to create function '$name': $($_.Exception.Message)"
    }
}

# Helper function to escape strings for display (similar to Fish's string escape)
function ConvertTo-EscapedString {
    param([string]$String)
    
    return "'$($String -replace "'", "\'")'"
}