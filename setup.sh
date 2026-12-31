#!/usr/bin/env bash

set -e # Terminate script if anything exits with a non-zero value

################################################################################
# setup.sh
#
# This script uses GNU Stow to symlink files and directories into place.
# It can be run safely multiple times on the same machine. (idempotency)
#
# Usage: ./setup.sh [OPTIONS]
#
# Options:
#   --dry-run    Show what would be done without making any changes
#   --help       Show this help message
################################################################################

# Global variables
DRY_RUN=false

show_help() {
  cat <<EOF
Usage: $0 [OPTIONS]

This script sets up dotfiles using GNU Stow for symlink management.
It can be run safely multiple times on the same machine.

Options:
  --dry-run    Show what would be done without making any changes
  --help       Show this help message

Examples:
  $0                # Normal setup
  $0 --dry-run      # Preview changes without applying them
EOF
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --help)
      show_help
      exit 0
      ;;
    *)
      echo "Unknown option: $1"
      show_help
      exit 1
      ;;
  esac
done

dotfiles_echo() {
  local fmt="$1"
  shift

  # shellcheck disable=SC2059
  printf "\\n[DOTFILES] ${fmt}\\n" "$@"
}

dotfiles_info() {
  local fmt="$1"
  shift

  # shellcheck disable=SC2059
  printf "[INFO] ${fmt}\\n" "$@"
}

dotfiles_warn() {
  local fmt="$1"
  shift

  # shellcheck disable=SC2059
  printf "[WARN] ${fmt}\\n" "$@" >&2
}

dotfiles_error() {
  local fmt="$1"
  shift

  # shellcheck disable=SC2059
  printf "[ERROR] ${fmt}\\n" "$@" >&2
}

run_command() {
  local cmd="$1"
  local description="$2"

  if [[ "${DRY_RUN}" == "true" ]]; then
    dotfiles_info "[DRY RUN] Would run: %s" "${cmd}"
    if [[ -n "${description}" ]]; then
      dotfiles_info "  Purpose: %s" "${description}"
    fi
  else
    dotfiles_info "Running: %s" "${cmd}"
    if ! eval "${cmd}"; then
      dotfiles_error "Failed to execute: %s" "${cmd}"
      return 1
    fi
  fi
}

backup_stow_conflict() {
  dotfiles_warn "Conflict detected: ${1}"
  local BACKUP_SUFFIX
  BACKUP_SUFFIX="$(date +%Y-%m-%d)_$(date +%s)"
  local backup_path="${1}_${BACKUP_SUFFIX}"

  if [[ "${DRY_RUN}" == "true" ]]; then
    dotfiles_info "[DRY RUN] Would backup %s to %s" "$1" "${backup_path}"
  else
    dotfiles_info "Backing up %s to %s" "$1" "${backup_path}"
    if ! mv -v "$1" "${backup_path}"; then
      dotfiles_error "Failed to backup %s" "$1"
      return 1
    fi
  fi
}

# Create a directory if it does not already exist, honoring DRY_RUN. Used for
# paths that must be REAL directories before stow runs: if the target dir is
# missing, GNU Stow folds the whole package into a single symlink into the repo.
ensure_dir() {
  local dir="$1"
  local description="$2"

  if [ -d "${dir}" ]; then
    return 0
  fi

  dotfiles_echo "Setting up ${dir} directory..."
  if [[ "${DRY_RUN}" == "true" ]]; then
    dotfiles_info "[DRY RUN] Would create directory: %s" "${dir}"
  else
    run_command "mkdir -pv '${dir}'" "${description}"
  fi
}

# Main script starts here
main() {
  if [[ "${DRY_RUN}" == "true" ]]; then
    dotfiles_echo "DRY RUN MODE - No changes will be made"
  fi

  dotfiles_echo "Initializing dotfiles setup..."

  # Check prerequisites
  check_prerequisites

  # Continue with existing setup logic but with improved error handling
  setup_hostname
  setup_directories
  handle_stow_conflicts
  setup_symlinks
  setup_tmux
  setup_tmuxinator

  dotfiles_echo "Dotfiles setup complete!"
  show_next_steps
}

check_prerequisites() {
  local osname
  osname=$(uname)

  if [ "${osname}" != "Darwin" ]; then
    dotfiles_error "This script only supports macOS. Current OS: %s" "${osname}"
    exit 1
  fi

  if ! command -v stow >/dev/null; then
    dotfiles_error "GNU Stow is required but was not found. Try: brew install stow"
    exit 1
  fi

  dotfiles_info "Prerequisites check passed"

  if [[ "${DRY_RUN}" == "false" ]]; then
    dotfiles_info "Requesting sudo access for hostname setup..."
    if ! sudo -v; then
      dotfiles_error "Failed to obtain sudo access"
      exit 1
    fi
  fi
}

setup_hostname() {
  dotfiles_echo "Setting HostName..."

  local computer_name local_host_name host_name
  computer_name=$(scutil --get ComputerName)
  local_host_name=$(scutil --get LocalHostName)

  if [[ "${DRY_RUN}" == "true" ]]; then
    dotfiles_info "[DRY RUN] Would set HostName to: %s" "${local_host_name}"
    dotfiles_info "[DRY RUN] Would update NetBIOSName in SMB server config"
  else
    run_command "sudo scutil --set HostName '${local_host_name}'" "Set system hostname"
    host_name=$(scutil --get HostName)
    run_command "sudo defaults write /Library/Preferences/SystemConfiguration/com.apple.smb.server.plist NetBIOSName -string '${host_name}'" "Update SMB server NetBIOS name"
  fi

  printf "ComputerName:  ==> [%s]\\n" "${computer_name}"
  printf "LocalHostName: ==> [%s]\\n" "${local_host_name}"
  if [[ "${DRY_RUN}" == "false" ]]; then
    printf "HostName:      ==> [%s]\\n" "$(scutil --get HostName)"
  fi
}

setup_directories() {
  if [ -z "${DOTFILES}" ]; then
    export DOTFILES="${HOME}/dotfiles"
  fi

  dotfiles_info "Using DOTFILES directory: %s" "${DOTFILES}"

  if [[ ! -d "${DOTFILES}" ]]; then
    dotfiles_error "DOTFILES directory not found: %s" "${DOTFILES}"
    exit 1
  fi

  if [ -z "${XDG_CONFIG_HOME}" ]; then
    ensure_dir "${HOME}/.config" "Create XDG config directory"
    export XDG_CONFIG_HOME="${HOME}/.config"
  fi

  ensure_dir "${HOME}/.local/bin" "Create local bin directory"

  # Pre-create ~/.claude as a real directory before stowing. Otherwise GNU Stow
  # folds the whole directory into a single symlink into the repo, and Claude Code
  # then writes its runtime state (sessions/, projects/, history.jsonl, …) into the
  # dotfiles working tree. See README "Troubleshooting: ~/.claude folding".
  ensure_dir "${HOME}/.claude" "Create Claude config directory (prevents stow folding)"

  # Same guard one level deeper. Claude Code >= 2.1.273 mirrors the skills enabled
  # on your claude.ai account into ~/.claude/skills/synced/, so this directory is a
  # write target too — if stow folds it, those ~200 files land in the working tree.
  ensure_dir "${HOME}/.claude/skills" "Create Claude skills directory (prevents stow folding)"
}

handle_stow_conflicts() {
  dotfiles_echo "Checking for potential stow conflicts..."

  if [[ "${DRY_RUN}" == "false" ]]; then
    if ! cd "${DOTFILES}/"; then
      dotfiles_error "Failed to change to DOTFILES directory: %s" "${DOTFILES}"
      exit 1
    fi
  else
    dotfiles_info "[DRY RUN] Would change to directory: %s" "${DOTFILES}"
  fi

  # Anything listed here is backed up unless it is already a symlink. Do NOT add
  # ~/.claude or ~/.claude/skills: setup_directories creates both as real
  # directories on purpose, so this loop would rename them away and let stow fold
  # them back into the repo — the exact breakage they exist to prevent.
  local stow_conflicts=(
    ".asdfrc"
    ".claude/CLAUDE.md"
    ".claude/cheatsheet.md"
    ".claude/presets"
    ".claude/settings.json"
    ".claude/starship.toml"
    ".config/ghostty"
    ".config/lazygit"
    ".config/nvim"
    ".config/starship.toml"
    ".config/tmux"
    ".config/yamllint"
    ".config/zsh"
    ".config/zsh-abbr"
    ".default-gems"
    ".default-npm-packages"
    ".gemrc"
    ".gitconfig"
    ".gitignore_global"
    ".gitmessage"
    ".hushlogin"
    ".irbrc"
    ".laptop.local"
    ".local/bin/bb"
    ".local/bin/bbc"
    ".local/bin/bbcf"
    ".local/bin/bubc"
    ".local/bin/bubo"
    ".local/bin/colortest"
    ".local/bin/copy"
    ".local/bin/g"
    ".local/bin/gbrm"
    ".local/bin/git-brst"
    ".local/bin/git-check-uncommitted"
    ".local/bin/git-cm"
    ".local/bin/git-publish"
    ".local/bin/git-uncommit"
    ".local/bin/gwip"
    ".local/bin/machealth"
    ".local/bin/merge-presets"
    ".local/bin/setup-repo"
    ".local/bin/sha256"
    ".local/bin/starship-claude"
    ".local/bin/ta"
    ".local/bin/tat"
    ".local/bin/tk"
    ".local/bin/tka"
    ".local/bin/tn"
    ".local/bin/tna"
    ".local/bin/update_jumpstart"
    ".npmrc"
    ".pryrc"
    ".ripgreprc"
    ".rubocop.yml"
    ".tool-versions"
    ".zshrc"
    "Brewfile"
  )

  local conflicts_found=0
  for item in "${stow_conflicts[@]}"; do
    if [ -e "${HOME}/${item}" ]; then
      # Potential conflict detected
      if [ -L "${HOME}/${item}" ]; then
        # This is a symlink and we can ignore it.
        dotfiles_info "Symlink already exists (OK): %s" "${HOME}/${item}"
        continue
      elif [ "${item}" == ".tool-versions" ]; then
        # This was likely generated by Laptop, and we actually want to adopt it for now.
        dotfiles_info "Found %s - will adopt existing file" "${HOME}/.tool-versions"
        if [[ "${DRY_RUN}" == "true" ]]; then
          dotfiles_info "[DRY RUN] Would run: stow --adopt asdf/"
        else
          run_command "stow --adopt asdf/" "Adopt existing .tool-versions file"
        fi
      else
        # This is a file or directory that will cause a conflict.
        conflicts_found=$((conflicts_found + 1))
        backup_stow_conflict "${HOME}/${item}"
      fi
    fi
  done

  if [[ ${conflicts_found} -gt 0 ]]; then
    dotfiles_info "Handled %d potential conflicts" "${conflicts_found}"
  else
    dotfiles_info "No conflicts detected"
  fi
}

setup_symlinks() {
  dotfiles_echo "Setting up symlinks with GNU Stow..."

  if [[ "${DRY_RUN}" == "false" ]] && [[ "${PWD}" != "${DOTFILES}" ]]; then
    if ! cd "${DOTFILES}/"; then
      dotfiles_error "Failed to change to DOTFILES directory: %s" "${DOTFILES}"
      exit 1
    fi
  fi

  local stow_packages=0
  for item in *; do
    if [ -d "${item}" ]; then
      stow_packages=$((stow_packages + 1))
      if [[ "${DRY_RUN}" == "true" ]]; then
        dotfiles_info "[DRY RUN] Would stow package: %s" "${item}"
      else
        # Finder leaves .DS_Store files in both the repo and the home directory.
        # Without --ignore they conflict, and stow aborts the whole script.
        run_command "stow --ignore='\.DS_Store' '${item}'/" "Stow package: ${item}"
      fi
    fi
  done

  dotfiles_info "Processed %d stow packages" "${stow_packages}"
}

setup_tmux() {
  if command -v tmux &>/dev/null; then
    if [ ! -d "${HOME}/.terminfo" ]; then
      dotfiles_echo "Installing custom terminfo entries..."
      if [[ "${DRY_RUN}" == "true" ]]; then
        dotfiles_info "[DRY RUN] Would install terminfo entries for tmux and xterm"
      else
        # These entries enable, among other things, italic text in the terminal.
        run_command "tic -x '${DOTFILES}/terminfo/tmux-256color.terminfo'" "Install tmux terminfo entry"
        run_command "tic -x '${DOTFILES}/terminfo/xterm-256color-italic.terminfo'" "Install xterm italic terminfo entry"
      fi
    else
      dotfiles_info "Custom terminfo entries already installed"
    fi

    if [ ! -d "${DOTFILES}/tmux/.config/tmux/plugins" ]; then
      dotfiles_echo "Installing Tmux Plugin Manager..."
      if [[ "${DRY_RUN}" == "true" ]]; then
        dotfiles_info "[DRY RUN] Would clone TPM to: %s" "${DOTFILES}/tmux/.config/tmux/plugins/tpm"
      else
        run_command "git clone https://github.com/tmux-plugins/tpm '${DOTFILES}/tmux/.config/tmux/plugins/tpm'" "Install Tmux Plugin Manager"
      fi
    else
      dotfiles_info "Tmux Plugin Manager already installed"
    fi
  else
    dotfiles_info "Tmux not found - skipping tmux setup"
  fi
}

# Copy the example tmuxinator projects into the user's config directory. They are
# copied, not stowed, because project files are personal and meant to be edited.
setup_tmuxinator() {
  dotfiles_echo "Setting up example tmuxinator projects..."

  # The directories tmuxinator searches, in its own order of precedence.
  local xdg_dir="${XDG_CONFIG_HOME:-${HOME}/.config}/tmuxinator"
  local home_dir="${HOME}/.tmuxinator"
  local target_dir="${xdg_dir}"
  if [[ -n "${TMUXINATOR_CONFIG:-}" ]]; then
    target_dir="${TMUXINATOR_CONFIG}"
  elif [[ ! -d "${xdg_dir}" && -d "${home_dir}" ]]; then
    target_dir="${home_dir}"
  fi

  local example name dir existing
  for example in "${DOTFILES}"/examples/tmuxinator/*.yml; do
    name="$(basename "${example}" .yml)"

    # Look in every directory, not just the target: a copy in one that takes
    # precedence would hide the user's own project of the same name.
    existing=""
    for dir in "${TMUXINATOR_CONFIG:-}" "${xdg_dir}" "${home_dir}"; do
      if [[ -z "${existing}" && -n "${dir}" && -d "${dir}" ]]; then
        existing="$(find "${dir}/" \( -name "${name}.yml" -o -name "${name}.yaml" \) -print -quit)"
      fi
    done

    if [[ -n "${existing}" ]]; then
      dotfiles_info "Tmuxinator project already exists (OK): %s" "${existing}"
    elif [[ "${DRY_RUN}" == "true" ]]; then
      dotfiles_info "[DRY RUN] Would copy %s to %s" "${example}" "${target_dir}/${name}.yml"
    else
      ensure_dir "${target_dir}" "Create tmuxinator config directory"
      run_command "cp '${example}' '${target_dir}/${name}.yml'" "Copy example tmuxinator project: ${name}"
    fi
  done
}

show_next_steps() {
  echo
  echo "Possible next steps:"
  echo "-> Install Zap (https://www.zapzsh.com)"
  echo "-> Install Homebrew packages (brew bundle install)"
  if command -v tmux &>/dev/null; then
    echo "-> Install Tmux plugins with <prefix> + I (https://github.com/tmux-plugins/tpm)"
  fi
  echo "-> Set up Claude Code (https://docs.anthropic.com/en/docs/claude-code)"
  echo "-> Set up 1Password CLI (https://developer.1password.com/docs/cli)"
  echo "-> Check out documentation for LazyVim (https://www.lazyvim.org/)"
  echo
}

# Run main only when executed directly, not when sourced (e.g. by the test suite).
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  # Error handling
  trap 'dotfiles_error "Script failed at line $LINENO"' ERR

  main "$@"
fi
