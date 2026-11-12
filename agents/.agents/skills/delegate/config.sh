# Shared settings for delegate.sh, synced between machines.
# This file is sourced by bash, so keep bash syntax.
#
# Anything that differs per machine goes in config.local.sh next to this file
# (see config.local.sh.example). It is loaded after this file, is not synced,
# and can override any setting here.

# Providers allowed to run with a working directory inside PROTECTED_PATHS.
# For pi, use the provider name exactly as `pi --list-models` prints it.
# The names "codex" and "copilot" stand for those two CLIs.
# Anything not listed here must work in a staging directory outside the
# protected paths, unless a run is given --allow-protected.
TRUSTED_PROVIDERS="ollama genai4science GenAI4SciencePerf"

# Folders whose contents should not reach untrusted providers.
# Paths differ per machine, so set this in config.local.sh, not here.
PROTECTED_PATHS=()

# Mode used when a run does not say read or write. Values: read, write.
# pi has no sandbox: in write mode it has an unconfined shell and can change
# anything your user account can, not only files in the working directory.
PI_DEFAULT_MODE="write"
CODEX_DEFAULT_MODE="read"
COPILOT_DEFAULT_MODE="read"

# Seconds before a delegated run is killed.
DEFAULT_TIMEOUT=1800

# Extra arguments added to every run of each CLI.
# --no-lens keeps pi-lens from analysing (and writing its cache into) the folder.
# On a machine without the pi-lens extension, set PI_EXTRA_ARGS=() in config.local.sh.
PI_EXTRA_ARGS=(--no-lens)
CODEX_EXTRA_ARGS=()
COPILOT_EXTRA_ARGS=()
