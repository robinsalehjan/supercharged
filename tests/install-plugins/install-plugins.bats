#!/usr/bin/env bats

# Smoke tests for install-plugins.sh — exercises argument parsing,
# prerequisite handling, and dry-run output against the real repo configs.

load '../helpers/setup'
load '../helpers/mocks'

setup() {
  setup_test_env

  PROJECT_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  SCRIPT="$PROJECT_ROOT/scripts/install-plugins.sh"
}

teardown() {
  unmock_all
  teardown_test_env
}

@test "install-plugins.sh script is executable" {
  [ -x "$SCRIPT" ]
}

@test "install-plugins.sh previews without requiring the Claude CLI" {
  # Ensure no claude in PATH; mock jq so we get past the jq check
  _ensure_mock_bin_dir
  rm -f "$MOCK_BIN_DIR/claude"

  # Strip system claude from PATH for this test
  run env PATH="$MOCK_BIN_DIR:/usr/bin:/bin" "$SCRIPT" --dry-run

  [ "$status" -eq 0 ]
  [[ "$output" == *"Would add marketplace"* ]]
}

@test "install-plugins.sh --dry-run completes successfully" {
  mock_claude

  run "$SCRIPT" --dry-run

  [ "$status" -eq 0 ]
  [[ "$output" == *"[dry-run]"* ]]
  [[ "$output" == *"Plugin installation complete"* ]]
}

@test "install-plugins.sh documents its dry-run contract" {
  run "$SCRIPT" --help

  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage:"* ]]
  [[ "$output" == *"--dry-run"* ]]
}

@test "install-plugins.sh --dry-run does not call claude" {
  mock_claude

  run "$SCRIPT" --dry-run
  [ "$status" -eq 0 ]

  # claude.calls is created empty by mock_claude — dry-run must not append.
  # Use -s directly: returns false for both missing files AND empty files.
  [ ! -s "$MOCK_BIN_DIR/claude.calls" ]
}

@test "install-plugins.sh --dry-run lists known marketplaces" {
  mock_claude

  run "$SCRIPT" --dry-run
  [ "$status" -eq 0 ]

  # Should reference at least one marketplace from known_marketplaces.json
  [[ "$output" == *"Would add marketplace"* ]]
}

@test "install-plugins.sh accepts an empty plugin set on first install" {
  mock_claude

  run "$SCRIPT"
  [ "$status" -eq 0 ]
  [ ! -e "$TEMP_CLAUDE_PLUGINS/installed_plugins.json" ]
  ! grep -q '^plugin install ' "$MOCK_BIN_DIR/claude.calls"
}

@test "install-plugins.sh rejects an unknown flag" {
  mock_claude

  run "$SCRIPT" --bogus-flag --dry-run
  [ "$status" -eq 2 ]
  [[ "$output" == *"Unknown option"* ]]
  [[ "$output" == *"--bogus-flag"* ]]
}

@test "install-plugins.sh rejects a live Claude plugin version mismatch" {
  mock_claude
  mkdir -p "$TEST_TEMP_DIR/scripts"
  cp "$SCRIPT" "$PROJECT_ROOT/scripts/utils.sh" "$TEST_TEMP_DIR/scripts/"
  ln -s "$PROJECT_ROOT/scripts/utils" "$TEST_TEMP_DIR/scripts/utils"
  echo '{"version":2,"plugins":{"example@test":[{"version":"1.0"}]}}' > "$TEMP_REPO_CONFIG/installed_plugins.json"
  echo '{"version":2,"plugins":{"example@test":[{"version":"2.0"}]}}' > "$TEMP_CLAUDE_PLUGINS/installed_plugins.json"

  run "$TEST_TEMP_DIR/scripts/install-plugins.sh" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"Would install plugin: example@test"* ]]

  run "$TEST_TEMP_DIR/scripts/install-plugins.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Claude plugin version mismatch for example@test (expected 1.0, found 2.0)"* ]]
}

@test "Firebase skills are excluded from native Claude reconciliation" {
  run "$SCRIPT" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" != *"Would install plugin: firebase@firebase"* ]]
  [[ "$output" != *"Would add marketplace: firebase/agent-skills"* ]]
}
