# 同时兼容BASH,ZSH,FISH,PWSH(参考fish版本的alias函数实现)等shell
# BASH/ZSH/FISH:  source .alias.xsh
# PWSH: 
# $aliasContent = Get-Content .alias.xsh -Raw
# Invoke-Expression "$aliasContent"
#------------------------------ git aliases--------------------------------------
alias g='git'
alias gcl='git clone'
alias gst='git status'
alias ga='git add'
alias gad='git add .'
alias gaa='git add --all'
alias gac='git add . && git commit -m'
alias gb='git branch'
alias gba='git branch -a'
alias gcm='git commit -m'
alias gcma='git commit --amend -m'
alias gco='git checkout'
alias gcob='git checkout -b'
alias gcom='git checkout main'
alias gcp='git cherry-pick'
alias gd='git diff'
alias gdc='git diff --cached'
alias gds='git diff --staged'
alias gdt='git difftool'
alias gfa='git fetch --all'
alias gfo='git fetch origin'
alias gl='git log'
alias glg='git log --graph --oneline --decorate --all'
alias gls='git log --stat'

# -----------------------------navigation aliases---------------------------------
# alias -='cd -'
# alias ~='cd ~'
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias .....='cd ../../../..'
alias ......='cd ../../../../..'
alias home='cd ~'
alias prev='cd -'
alias back='cd ..'
alias back2='cd ../..'
alias back3='cd ../../..'
alias back4='cd ../../../..'
alias back5='cd ../../../../..'
alias cdl='cd ~/Downloads'
alias cdt='cd ~/Desktop'
alias cdm='cd ~/Documents'

# -----------------------------------ls aliases------------------------------------
alias ll='ls -la'


# -----------------------------------filter test-----------------------------------
# alias tst='echo no suffix alias'
# alias tst_UNIX='echo UNIX suffix alias'
# alias tst_WIN='echo Windows suffix alias'
# alias tst_MAC='echo Mac suffix alias'
# alias tst_LINUX='echo Linux suffix alias'
# alias tst_DARWIN='echo Darwin suffix alias'
# alias tst_CYGWIN='echo Cygwin suffix alias'
# alias tst_MSYS='echo MSYS suffix alias'
# alias tst_GITBASH='echo GITBASH suffix alias'
# alias tst_MINGW='echo MinGW suffix alias'
# alias tst_BSD='echo BSD suffix alias'
# alias tst_BASH='echo BASH suffix alias'
# alias tst_ZSH='echo ZSH suffix alias'
# alias tst_FISH='echo FISH suffix alias'
# alias tst_SH='echo SH suffix alias'
# alias tst_TCSH='echo TCSH suffix alias'
# alias tst_CSH='echo CSH suffix alias'
# alias tst_KSH='echo KSH suffix alias'
# alias tst_PWSH='echo PowerShell suffix alias'
# alias tst_NUX='echo NuShell suffix alias'


