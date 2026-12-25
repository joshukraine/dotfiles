#!/usr/bin/env bats

# Finder can leave a .DS_Store in a package and in the matching home directory.
# Stow treats that as a conflict and aborts, which used to stop setup.sh.

load '../helpers/common.bash'
load '../helpers/shell_helpers.bash'

setup() {
  TEST_HOME="$(mktemp -d)"
}

teardown() {
  if [ -n "${TEST_HOME}" ] && [ -d "${TEST_HOME}" ]; then
    rm -rf "${TEST_HOME}"
  fi
}

@test "setup_symlinks ignores .DS_Store files and links the rest of the package" {
  command -v stow >/dev/null 2>&1 || skip "stow not installed"
  mkdir -p "${TEST_HOME}/.config" "${TEST_HOME}/dotfiles/pkg/.config/app"
  touch "${TEST_HOME}/.config/.DS_Store" "${TEST_HOME}/dotfiles/pkg/.config/.DS_Store"
  touch "${TEST_HOME}/dotfiles/pkg/.config/app/config"

  # Single-quoted on purpose: the inner shell expands these.
  # shellcheck disable=SC2016
  run env HOME="${TEST_HOME}" SETUP="${DOTFILES}/setup.sh" DOTFILES="${TEST_HOME}/dotfiles" bash -c '
    source "${SETUP}"
    set -e
    setup_symlinks
  '
  [ "${status}" -eq 0 ]
  [ -f "${TEST_HOME}/.config/app/config" ]
  [ ! -L "${TEST_HOME}/.config/.DS_Store" ]
}
