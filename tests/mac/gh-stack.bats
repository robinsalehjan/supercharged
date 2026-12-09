#!/usr/bin/env bats

load '../helpers/setup'
load '../helpers/mocks'

setup() {
  setup_test_env
  PROJECT_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  _ensure_mock_bin_dir
  cat > "$MOCK_BIN_DIR/gh" <<'EOF'
#!/bin/sh
printf '%s %s\n' "$GH_HOST" "$*" >> "$HOME/gh-calls"
case "$*" in
  'extension list')
    [ "${GH_LIST_FAIL:-0}" = 0 ] || exit 1
    if [ -f "$HOME/gh-stack-installed" ]; then
      printf 'gh stack github/gh-stack v1.0.0\n'
    elif [ -n "${GH_STACK_REPOSITORY:-}" ]; then
      printf 'gh stack %s v1.0.0\n' "$GH_STACK_REPOSITORY"
    else
      printf 'gh dashboard example/gh-dashboard v1.0.0\n'
    fi
    ;;
  'auth status --hostname github.com') exit "${GH_AUTH_STATUS:-0}" ;;
  'extension install github/gh-stack')
    [ "${GH_INSTALL_FAIL:-0}" = 0 ] || exit 1
    touch "$HOME/gh-stack-installed"
    ;;
  *) exit 1 ;;
esac
EOF
  chmod +x "$MOCK_BIN_DIR/gh"
}

teardown() {
  unmock_all
  teardown_test_env
}

run_gh_stack_setup() {
  run zsh -c '
    set -e
    source "$1/scripts/utils.sh"
    setup_gh_stack
  ' zsh "$PROJECT_ROOT"
}

@test "gh-stack installs from GitHub even with an enterprise host default" {
  export GH_HOST=github.example.com

  run_gh_stack_setup

  [ "$status" -eq 0 ]
  [ -f "$HOME/gh-stack-installed" ]
  grep -Fx 'github.com extension install github/gh-stack' "$HOME/gh-calls"
  [[ "$output" == *"gh-stack installed"* ]]
}

@test "gh-stack setup is idempotent without needing authentication again" {
  run_gh_stack_setup
  [ "$status" -eq 0 ]
  export GH_AUTH_STATUS=1

  run_gh_stack_setup

  [ "$status" -eq 0 ]
  [ "$(grep -c 'extension install' "$HOME/gh-calls")" -eq 1 ]
  [ "$(grep -c 'auth status' "$HOME/gh-calls")" -eq 1 ]
  [[ "$output" == *"gh-stack already installed"* ]]
}

@test "gh-stack setup preserves another extension using the stack command" {
  export GH_STACK_REPOSITORY=example/gh-stack

  run_gh_stack_setup

  [ "$status" -eq 0 ]
  [ ! -e "$HOME/gh-stack-installed" ]
  ! grep -F 'extension install' "$HOME/gh-calls"
  [[ "$output" == *"belongs to example/gh-stack"* ]]
}

@test "gh-stack setup gives retry instructions when authentication is missing" {
  export GH_AUTH_STATUS=1

  run_gh_stack_setup

  [ "$status" -eq 0 ]
  [ ! -e "$HOME/gh-stack-installed" ]
  ! grep -F 'extension install' "$HOME/gh-calls"
  [[ "$output" == *"gh auth login --hostname github.com"* ]]
  [[ "$output" == *"gh extension install github/gh-stack"* ]]
}

@test "gh-stack setup reports installation failures" {
  export GH_INSTALL_FAIL=1

  run_gh_stack_setup

  [ "$status" -ne 0 ]
  [[ "$output" == *"Failed to install gh-stack"* ]]
  [ ! -e "$HOME/gh-stack-installed" ]
}

@test "gh-stack setup stops when installed extensions cannot be inspected" {
  export GH_LIST_FAIL=1

  run_gh_stack_setup

  [ "$status" -ne 0 ]
  ! grep -F 'extension install' "$HOME/gh-calls"
  [[ "$output" == *"Could not list GitHub CLI extensions"* ]]
}

@test "gh-stack setup reports a missing GitHub CLI" {
  run zsh -c '
    set -e
    source "$1/scripts/utils.sh"
    command_exists() { [[ "$1" != gh ]]; }
    setup_gh_stack
  ' zsh "$PROJECT_ROOT"

  [ "$status" -ne 0 ]
  [[ "$output" == *"GitHub CLI (gh) is required"* ]]
  [ ! -e "$HOME/gh-calls" ]
}
