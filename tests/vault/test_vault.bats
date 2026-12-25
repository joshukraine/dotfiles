#!/usr/bin/env bats

# Tests for vault, the Obsidian-lane launcher.
#
# These cover lane discovery and resolution against a fixture vault. Every
# case either resolves or refuses before the fzf picker, so neither fzf nor
# tmuxinator is needed, and nothing touches the real vault or tmux.
#
# vault is sourced in a subshell rather than by bats directly, because it sets
# -euo pipefail for its own use and that should not leak into the test runner.

load '../helpers/common.bash'
load '../helpers/shell_helpers.bash'

setup() {
  VAULT_BIN="${DOTFILES}/bin/.local/bin/vault"
  require_file "${VAULT_BIN}"

  FIXTURE="$(mktemp -d)"
  mkdir -p \
    "${FIXTURE}/ETO Operations/UGO" \
    "${FIXTURE}/Developer/archive" \
    "${FIXTURE}/Developer/hermes/too-deep" \
    "${FIXTURE}/Health/archive" \
    "${FIXTURE}/.obsidian/plugins"
  export OBSIDIAN_VAULT="${FIXTURE}"
  # Keep prompt files out of the real ~/.cache.
  export XDG_CACHE_HOME="${FIXTURE}/.cache"

  EXPECTED_LANES="$(printf '%s\n' \
    "Developer" \
    "Developer/archive" \
    "Developer/hermes" \
    "ETO Operations" \
    "ETO Operations/UGO" \
    "Health" \
    "Health/archive")"
}

teardown() {
  if [ -n "${FIXTURE}" ] && [ -d "${FIXTURE}" ]; then
    rm -rf "${FIXTURE}"
  fi
}

# Run one of vault's functions in a subshell and capture its output.
run_vault() {
  run bash -c "source '${VAULT_BIN}' && $*"
}

@test "lanes lists folders up to two levels deep, sorted" {
  run_vault lanes
  [ "${status}" -eq 0 ]
  [ "${output}" = "${EXPECTED_LANES}" ]
}

@test "lanes skips dot-folders and anything deeper than two levels" {
  run_vault lanes
  [[ "${output}" != *".obsidian"* ]]
  [[ "${output}" != *"too-deep"* ]]
}

@test "--list prints the same lanes through the CLI entry point" {
  run "${VAULT_BIN}" --list
  [ "${status}" -eq 0 ]
  [ "${output}" = "${EXPECTED_LANES}" ]
}

@test "an exact relative path resolves as given" {
  run_vault resolve_lane "'ETO Operations/UGO'"
  [ "${status}" -eq 0 ]
  [ "${output}" = "ETO Operations/UGO" ]
}

@test "a trailing slash is tolerated" {
  run_vault resolve_lane "Developer/hermes/"
  [ "${status}" -eq 0 ]
  [ "${output}" = "Developer/hermes" ]
}

@test "a unique folder name resolves to its path, case-insensitively" {
  run_vault resolve_lane HERMES
  [ "${status}" -eq 0 ]
  [ "${output}" = "Developer/hermes" ]
}

@test "a folder that does not exist is refused, pointing at Obsidian" {
  run_vault resolve_lane nope
  [ "${status}" -eq 1 ]
  [[ "${output}" == *"no folder matching 'nope'"* ]]
  [[ "${output}" == *"Create the folder in Obsidian first"* ]]
}

@test "--help prints the header comment" {
  run "${VAULT_BIN}" --help
  [ "${status}" -eq 0 ]
  [[ "${lines[0]}" == "Open a tmux session for one lane of the Obsidian vault" ]]
  [[ "${output}" == *"OBSIDIAN_VAULT"* ]]
}

@test "--dry-run prints the tmuxinator command for the resolved lane" {
  run "${VAULT_BIN}" --dry-run hermes
  [ "${status}" -eq 0 ]
  [[ "${output}" == "tmuxinator start vault lane=Developer/hermes"* ]]
  [[ "${output}" != *"prompt="* ]]
}

@test "everything after -- is written to the lane's prompt file" {
  run "${VAULT_BIN}" --dry-run ETO Operations -- "Resume the UGO wrap-up. Read ugo-hub.md first."
  [ "${status}" -eq 0 ]
  [[ "${output}" == *"lane=ETO\ Operations"* ]]
  [[ "${output}" != *"prompt=Resume"* ]]
  local file="${XDG_CACHE_HOME}/vault/eto-operations.prompt"
  [[ "${output}" == *"prompt_file=${file}"* ]]
  [ "$(cat "${file}")" = "Resume the UGO wrap-up. Read ugo-hub.md first." ]
}

@test "a prompt longer than the 1024-byte tty line limit survives intact" {
  # tmuxinator types the pane command with tmux send-keys, and macOS truncates
  # a canonical tty input line at 1024 bytes. The file is what keeps the typed
  # command short, so the file must hold the whole prompt.
  local prompt
  prompt="$(printf 'word%04d ' $(seq 1 300))end"
  [ "${#prompt}" -gt 1024 ]
  run "${VAULT_BIN}" --dry-run Health -- "${prompt}"
  [ "${status}" -eq 0 ]
  [[ "${output}" == *"prompt_file=${XDG_CACHE_HOME}/vault/health.prompt"* ]]
  [[ "${output}" != *"word0001"* ]]
  [ "$(cat "${XDG_CACHE_HOME}/vault/health.prompt")" = "${prompt}" ]
}

@test "--bg prints a claude --bg command run from the lane folder" {
  run "${VAULT_BIN}" --dry-run --bg hermes -- "Tidy the hub."
  [ "${status}" -eq 0 ]
  [[ "${output}" == "cd ${FIXTURE}/Developer/hermes && claude --bg --name vault-hermes "* ]]
  [[ "${output}" == *"Tidy\ the\ hub."* ]]
  [[ "${output}" != *"tmuxinator"* ]]
}

@test "--bg passes the in-place worktree setting" {
  # A session started in a subfolder does not read the vault root's
  # .claude/settings.json, so without this it would isolate into a worktree.
  run "${VAULT_BIN}" --dry-run --bg Health -- "Check the plan."
  [ "${status}" -eq 0 ]
  [[ "${output}" == *'--settings \{\"worktree\":\{\"bgIsolation\":\"none\"\}\}'* ]]
}

@test "--bg names the session after the folder slug and writes no prompt file" {
  run "${VAULT_BIN}" --dry-run --bg ETO Operations -- "Resume UGO."
  [ "${status}" -eq 0 ]
  [[ "${output}" == *"--name vault-eto-operations"* ]]
  [ ! -e "${XDG_CACHE_HOME}/vault/eto-operations.prompt" ]
}

@test "--bg without a prompt is refused" {
  run "${VAULT_BIN}" --dry-run --bg hermes
  [ "${status}" -eq 1 ]
  [[ "${output}" == *"--bg needs a task"* ]]
}

# Run vault for real against a throwaway HOME, with stub tmuxinator and claude
# commands that only print their arguments.
run_vault_stubbed() {
  mkdir -p "${FIXTURE}/.stubs"
  printf '#!/bin/sh\necho "tmuxinator $*"\n' >"${FIXTURE}/.stubs/tmuxinator"
  printf '#!/bin/sh\necho "claude $*"\n' >"${FIXTURE}/.stubs/claude"
  chmod +x "${FIXTURE}/.stubs/"*
  run env -u XDG_CONFIG_HOME -u TMUXINATOR_CONFIG \
    HOME="${FIXTURE}/.home" PATH="${FIXTURE}/.stubs:${PATH}" "${VAULT_BIN}" "$@"
}

@test "a missing template is reported with a command that copies the example" {
  run_vault_stubbed hermes
  [ "${status}" -eq 1 ]
  [[ "${output}" == *"vault.yml is missing"* ]]
  [[ "${output}" == *"cp ${DOTFILES}/examples/tmuxinator/vault.yml ${FIXTURE}/.home/.config/tmuxinator/"* ]]
  [[ "${output}" != *"tmuxinator start"* ]]

  # The suggested command fixes it.
  bash -c "${lines[2]}"
  run_vault_stubbed hermes
  [ "${status}" -eq 0 ]
  [ "${output}" = "tmuxinator start vault lane=Developer/hermes" ]
}

@test "a template in ~/.tmuxinator is suggested and accepted when that is the directory in use" {
  mkdir -p "${FIXTURE}/.home/.tmuxinator"
  run_vault_stubbed hermes
  [ "${status}" -eq 1 ]
  [[ "${output}" == *"vault.yml ${FIXTURE}/.home/.tmuxinator/"* ]]

  touch "${FIXTURE}/.home/.tmuxinator/vault.yml"
  run_vault_stubbed hermes
  [ "${status}" -eq 0 ]
  [ "${output}" = "tmuxinator start vault lane=Developer/hermes" ]
}

@test "--bg does not need the template" {
  run_vault_stubbed --bg hermes -- "Tidy the hub."
  [ "${status}" -eq 0 ]
  [[ "${output}" == "claude --bg --name vault-hermes "* ]]
}
