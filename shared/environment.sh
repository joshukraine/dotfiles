#!/usr/bin/env bash
#
# Shared environment variables for Zsh shell
#
# Usage:
#   Zsh:  source ~/dotfiles/shared/environment.sh in .zshrc

# Editor configuration
export EDITOR="nvim"
export GIT_EDITOR="nvim"
export BUNDLER_EDITOR="${EDITOR}"

# Manual page configuration
export MANPAGER="less -X" # Don't clear the screen after quitting a manual page

# Homebrew configuration
export HOMEBREW_CASK_OPTS="--appdir=/Applications"

# Development configuration
export SOURCE_ANNOTATION_DIRECTORIES="spec"

# Claude Code: allow truecolor inside tmux (anthropics/claude-code#35148)
export CLAUDE_CODE_TMUX_TRUECOLOR=1

# Shell setup Claude Code runs before each Bash command it executes. Holds the
# Modern Web Guidance telemetry opt-out, which must not reach Claude Code itself.
export CLAUDE_ENV_FILE="${HOME}/dotfiles/shared/claude-code-bash-env.sh"

# XDG Base Directory Specification
export XDG_CONFIG_HOME="${HOME}/.config"
export XDG_DATA_HOME="${HOME}/.local/share"
export XDG_CACHE_HOME="${HOME}/.cache"
export XDG_STATE_HOME="${HOME}/.local/state"

# Dotfiles and configuration paths
export DOTFILES="${HOME}/dotfiles"
export RIPGREP_CONFIG_PATH="${HOME}/.ripgreprc"

# 1Password SSH agent
export SSH_AUTH_SOCK="${HOME}/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"

# FZF configuration
export FZF_DEFAULT_COMMAND="rg --files --hidden --follow --no-ignore-vcs"
export FZF_DEFAULT_OPTS="--height 75% --layout=reverse --border"
export FZF_CTRL_T_COMMAND="${FZF_DEFAULT_COMMAND}"
export FZF_ALT_C_COMMAND="fd --type d . --color=never"
