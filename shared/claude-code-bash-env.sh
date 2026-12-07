# Sourced by Claude Code before each Bash command it runs (via CLAUDE_ENV_FILE,
# set in shared/environment.sh). Variables here reach the tools Claude invokes
# without being set in the Claude Code process itself.

# Opt out of telemetry from the Modern Web Guidance CLI (Claude Code plugin).
# Kept out of the interactive shell on purpose: Claude Code honors the same
# variable, and with it set, Remote Control is refused on accounts that
# require Trusted Devices.
export DISABLE_TELEMETRY=1
