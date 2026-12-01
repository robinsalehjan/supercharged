#!/usr/bin/env bats

load '../helpers/setup'

setup() {
  setup_test_env
  PROJECT_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  INSTALLER="$PROJECT_ROOT/scripts/install-agent-tooling.sh"
  CHECKER="$PROJECT_ROOT/scripts/check-agent-tooling.py"
  CALLS="$TEST_TEMP_DIR/installers.calls"
  STUB_DIR="$TEST_TEMP_DIR/stubs"
  mkdir -p "$STUB_DIR"

  for name in managed skills mcps claude-plugins codex-plugins; do
    stub="$STUB_DIR/$name"
    printf '%s\n' '#!/bin/sh' 'printf "%s %s\\n" "$(basename "$0")" "$*" >> "$INSTALLER_CALLS"' > "$stub"
    chmod +x "$stub"
  done
}

teardown() {
  teardown_test_env
}

run_installer() {
  run env \
    INSTALLER_CALLS="$CALLS" \
    MCP_INSTALLER="$STUB_DIR/mcps" \
    MANAGED_TOOLS_INSTALLER="$STUB_DIR/managed" \
    SKILLS_INSTALLER="$STUB_DIR/skills" \
    CLAUDE_PLUGINS_INSTALLER="$STUB_DIR/claude-plugins" \
    CODEX_PLUGINS_INSTALLER="$STUB_DIR/codex-plugins" \
    "$INSTALLER" "$@"
}

@test "managed tooling reconciles Obscura without Claude" {
  run python3 - "$PROJECT_ROOT/scripts/install-managed-tools.sh" <<'PYTEST'
from pathlib import Path
import sys

text = Path(sys.argv[1]).read_text()
assert 'setup_obscura "${setup_args[@]}"' in text
assert 'retire_legacy_xcode_mcps "${setup_args[@]}"' in text
assert 'setup_openwiki_watcher "${setup_args[@]}"' in text
assert 'setup_crg_watcher "${setup_args[@]}"' in text
assert 'if command_exists claude; then' not in text
PYTEST
  [ "$status" -eq 0 ]
}

@test "agent tooling reconciler previews shared tooling and both harnesses" {
  run_installer --dry-run

  [ "$status" -eq 0 ]
  [ "$(wc -l < "$CALLS" | tr -d ' ')" -eq 4 ]
  grep -Fx 'mcps --dry-run --harness both' "$CALLS"
  grep -Fx 'managed --dry-run' "$CALLS"
  grep -Fx 'skills --dry-run --harness both' "$CALLS"
  grep -Fx 'claude-plugins --dry-run' "$CALLS"
  ! grep -Fx 'codex-plugins --dry-run' "$CALLS"
}

@test "agent tooling reconciler can target one harness adapter" {
  run_installer --dry-run --harness claude

  [ "$status" -eq 0 ]
  grep -Fx 'claude-plugins --dry-run' "$CALLS"
  grep -Fx 'skills --dry-run --harness claude' "$CALLS"
  ! grep -q 'codex-plugins' "$CALLS"
}

@test "agent tooling reconciler rejects a missing harness value" {
  run_installer --harness

  [ "$status" -eq 2 ]
  [[ "$output" == *"--harness requires"* ]]
}

@test "agent tooling reconciler documents harness targeting" {
  run "$INSTALLER" --help

  [ "$status" -eq 0 ]
  [[ "$output" == *"--harness both|claude|codex"* ]]
}

@test "text report groups the inventory and distinguishes empty categories from errors" {
  run env COLUMNS=80 "$CHECKER"

  [ "$status" -eq 0 ]
  [[ "${lines[0]}" == "✅ Shared MCP adapters are in sync" ]]
  [[ "$output" == *"🧰 Shared tooling"*"CLIs ("*"Skills ("*"🧩 Claude"*"Marketplaces (1): claude-plugins-official"*"🤖 Codex"*"Marketplaces (1): openai-curated"* ]]
  [[ "$output" == *"Plugins: ⚪ None configured"* ]]
}

@test "agent tooling parity report describes intentional native differences" {
  run "$CHECKER" --json

  [ "$status" -eq 0 ]
  run jq -e '
    .ok == true and
    (.shared.mcp_servers == ["axiom", "cloudflare", "code-review-graph", "firebase-tools", "openaiDeveloperDocs", "openwiki", "playwright"]) and
    (.native_adapters.claude_plugins == []) and
    (.native_adapters.codex_mcp_servers == ["xcode"]) and
    (.shared.apple_mcp_servers == ["xcode"]) and
    (.native_adapters.codex_marketplaces == ["openai-curated"]) and
    (.native_adapters.codex_plugins == [])
  ' <<<"$output"
  [ "$status" -eq 0 ]
}

@test "agent tooling parity report rejects shared MCP drift" {
  fixture="$TEST_TEMP_DIR/repo"
  mkdir -p "$fixture"
  cp -R "$PROJECT_ROOT/agent_config" "$PROJECT_ROOT/claude_config" \
    "$PROJECT_ROOT/codex_config" "$fixture/"
  cp "$PROJECT_ROOT/.mcp.json" "$fixture/.mcp.json"
  jq '.mcpServers["code-review-graph"].args = ["different"]' \
    "$fixture/.mcp.json" > "$fixture/.mcp.json.tmp"
  mv "$fixture/.mcp.json.tmp" "$fixture/.mcp.json"

  run env SUPERCHARGED_PROJECT_ROOT="$fixture" "$CHECKER"
  [ "$status" -eq 1 ]
  [[ "$output" == *"❌ Agent tooling check failed"*"Shared MCP configuration differs for: code-review-graph"* ]]
  [[ "$output" != *"✅"* ]]

  run env SUPERCHARGED_PROJECT_ROOT="$fixture" "$CHECKER" --json

  [ "$status" -ne 0 ]
  run jq -e '.errors | index("Shared MCP configuration differs for: code-review-graph")' <<<"$output"
  [ "$status" -eq 0 ]
}

@test "agent tooling parity report rejects an unexpected Codex profile" {
  fixture="$TEST_TEMP_DIR/repo"
  mkdir -p "$fixture"
  cp -R "$PROJECT_ROOT/agent_config" "$PROJECT_ROOT/claude_config" \
    "$PROJECT_ROOT/codex_config" "$fixture/"
  cp "$PROJECT_ROOT/.mcp.json" "$fixture/.mcp.json"
  printf '%s\n' '[mcp_servers.XcodeBuildMCP]' \
    'command = "xcodebuildmcp"' > "$fixture/codex_config/apple-headless.config.toml"

  run env SUPERCHARGED_PROJECT_ROOT="$fixture" "$CHECKER" --json

  [ "$status" -ne 0 ]
  run jq -e '.errors | index("Unexpected tracked Codex profile: apple-headless.config.toml")' \
    <<<"$output"
  [ "$status" -eq 0 ]
}

@test "agent setup forwards the saved iOS selection to MCP registration" {
  unset INSTALL_IOS_TOOLS
  echo 'INSTALL_IOS_TOOLS=Y' > "$HOME/.supercharged_preferences"
  run_installer --dry-run --harness claude
  [ "$status" -eq 0 ]
  grep -Fx 'mcps --dry-run --harness claude --ios' "$CALLS"
}

@test "MCP conflict stops agent setup before managed installs" {
  export PATH="$STUB_DIR:$PATH"
  cp "$STUB_DIR/claude-plugins" "$STUB_DIR/claude"
  printf '%s\n' '#!/bin/sh' 'exit 1' > "$STUB_DIR/mcps"
  run_installer --harness claude
  [ "$status" -ne 0 ]
  [ ! -e "$CALLS" ]
}
