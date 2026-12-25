#!/usr/bin/env bats

# Tests for the example tmuxinator projects and the setup.sh step that copies
# them. setup_tmuxinator runs against a throwaway HOME, and the templates are
# rendered with plain Ruby, so tmuxinator itself is not needed.

load '../helpers/common.bash'
load '../helpers/shell_helpers.bash'

setup() {
  TEST_HOME="$(mktemp -d)"
  XDG_DIR="${TEST_HOME}/.config/tmuxinator"
  HOME_DIR="${TEST_HOME}/.tmuxinator"
}

teardown() {
  if [ -n "${TEST_HOME}" ] && [ -d "${TEST_HOME}" ]; then
    rm -rf "${TEST_HOME}"
  fi
}

# Usage: run_setup [dry_run] [VAR=value...]
run_setup() {
  local dry_run="${1:-false}"
  shift || true
  # Single-quoted on purpose: the inner shell expands these.
  # shellcheck disable=SC2016
  run env -u XDG_CONFIG_HOME -u TMUXINATOR_CONFIG \
    HOME="${TEST_HOME}" DOTFILES="${DOTFILES}" TEST_DRY_RUN="${dry_run}" "$@" bash -c '
      source "${DOTFILES}/setup.sh"
      DRY_RUN="${TEST_DRY_RUN}"
      setup_tmuxinator
    '
}

# Render vault.yml the way tmuxinator does (ERB, then YAML) and print a field.
render_vault() {
  ruby -rerb -ryaml -e '
    @settings = { "lane" => ARGV[1], "prompt_file" => ARGV[2] }
    puts YAML.safe_load(ERB.new(File.read(ARGV[0])).result(binding)).to_json
  ' -rjson "${DOTFILES}/examples/tmuxinator/vault.yml" "$@"
}

@test "a fresh setup copies both examples into ~/.config/tmuxinator" {
  run_setup
  [ "${status}" -eq 0 ]
  cmp "${DOTFILES}/examples/tmuxinator/vault.yml" "${XDG_DIR}/vault.yml"
  cmp "${DOTFILES}/examples/tmuxinator/example.yml" "${XDG_DIR}/example.yml"
  [ ! -L "${XDG_DIR}/vault.yml" ]
}

@test "a second run changes nothing" {
  run_setup
  echo "# edited" >>"${XDG_DIR}/example.yml"
  local before
  before="$(cat "${XDG_DIR}"/*.yml)"
  run_setup
  [ "${status}" -eq 0 ]
  [[ "${output}" != *"Running: cp"* ]]
  [ "$(cat "${XDG_DIR}"/*.yml)" = "${before}" ]
}

@test "an existing project is never overwritten, whatever its extension" {
  mkdir -p "${XDG_DIR}"
  echo "mine" >"${XDG_DIR}/vault.yaml"
  run_setup
  [ "${status}" -eq 0 ]
  [ "$(cat "${XDG_DIR}/vault.yaml")" = "mine" ]
  [ ! -e "${XDG_DIR}/vault.yml" ]
  [ -f "${XDG_DIR}/example.yml" ]
}

@test "~/.tmuxinator is used when it is the only existing directory" {
  mkdir -p "${HOME_DIR}"
  run_setup
  [ "${status}" -eq 0 ]
  [ -f "${HOME_DIR}/vault.yml" ]
  [ ! -e "${XDG_DIR}" ]
}

@test "a project in ~/.tmuxinator is not hidden by a copy in ~/.config" {
  mkdir -p "${HOME_DIR}" "${XDG_DIR}"
  echo "mine" >"${HOME_DIR}/vault.yml"
  run_setup
  [ "${status}" -eq 0 ]
  [ ! -e "${XDG_DIR}/vault.yml" ]
  [ -f "${XDG_DIR}/example.yml" ]
}

@test "TMUXINATOR_CONFIG takes precedence" {
  run_setup false TMUXINATOR_CONFIG="${TEST_HOME}/custom"
  [ "${status}" -eq 0 ]
  [ -f "${TEST_HOME}/custom/vault.yml" ]
  [ ! -e "${XDG_DIR}" ]
}

@test "--dry-run reports the copies and writes nothing" {
  run_setup true
  [ "${status}" -eq 0 ]
  [[ "${output}" == *"[DRY RUN] Would copy"*"to ${XDG_DIR}/example.yml"* ]]
  [[ "${output}" == *"[DRY RUN] Would copy"*"to ${XDG_DIR}/vault.yml"* ]]
  [ -z "$(ls -A "${TEST_HOME}")" ]
}

@test "stow links nothing from examples/" {
  command -v stow >/dev/null 2>&1 || skip "stow not installed"
  run stow --dir="${DOTFILES}" --target="${TEST_HOME}" examples
  [ "${status}" -eq 0 ]
  [ -z "$(ls -A "${TEST_HOME}")" ]
}

@test "the vault template defaults to ~/obsidian-vault" {
  command -v ruby >/dev/null 2>&1 || skip "ruby not installed"
  unset OBSIDIAN_VAULT
  run render_vault "Projects/My Site"
  [ "${status}" -eq 0 ]
  [[ "${output}" == *'"name":"vault-my-site"'* ]]
  [[ "${output}" == *'"root":"~/obsidian-vault/Projects/My Site"'* ]]
}

@test "the vault template honors OBSIDIAN_VAULT" {
  command -v ruby >/dev/null 2>&1 || skip "ruby not installed"
  export OBSIDIAN_VAULT="/tmp/other vault"
  run render_vault Health
  [ "${status}" -eq 0 ]
  [[ "${output}" == *'"root":"/tmp/other vault/Health"'* ]]
}

@test "the vault template reads the first prompt from prompt_file" {
  command -v ruby >/dev/null 2>&1 || skip "ruby not installed"
  run render_vault Health "/tmp/health.prompt"
  [ "${status}" -eq 0 ]
  # shellcheck disable=SC2016
  [[ "${output}" == *'claude \"$(cat /tmp/health.prompt)\"'* ]]
}
