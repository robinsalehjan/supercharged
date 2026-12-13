# Shared Agent Instructions

These instructions are restored to both `~/.codex/AGENTS.md` and `~/.claude/AGENTS.md`.
Keep tool-specific behavior in the tool-specific config files; keep cross-agent working agreements here.

## Working Agreements

- Prefer the repository's local instructions and conventions over generic defaults.
- Inspect the relevant files before proposing or making code changes.
- Use `rg` or `rg --files` for text and file searches when available.
- Keep changes focused on the requested task and avoid unrelated refactors.
- Do not use destructive git commands unless explicitly requested.
- Preserve user changes in a dirty worktree.
- Use Worktrunk (`wt`) for isolated feature/fix work when the task is more than a trivial single-file edit or when a separate branch/worktree is requested.
- Do not commit unless explicitly requested. When asked to commit, create small atomic commits with conventional commit messages; do not bundle unrelated changes.
- Run the narrowest useful validation after code or script changes.
- Never commit secrets, tokens, machine-specific paths, or work-only configuration.

## Tooling Preferences

- Use code-review-graph first for source navigation, impact analysis, debugging, and code review when its graph is fresh and covers the code in question.
- Before graph-dependent work in a Git repository, check that its graph is available and current. If it is missing or stale, tell the user; run `crg-here` to register and build it, or `code-review-graph update` to refresh it, only when that local state change is within the task's authorization.
- Preview graph-assisted renames before applying them. Before deleting apparently unused code, check for dynamic callers the graph may miss.
- Use `rg`/`rg --files` directly for configuration, Markdown, TOML, generated content, and any source graph that is unavailable, stale, or unsupported.
- Clean up completed Worktrunk worktrees with `wt remove` or `wt merge`.
- Use Playwright CLI or Playwright MCP for browser-based web verification when UI behavior matters.
- Prefer Apple’s native Xcode MCP tools for Xcode, Swift, simulator, device, build, test, preview, and debugging work when they are configured and available.
- When running `xcodebuild`, `swift build`, or `swift test` in the shell, pipe combined output through `xcsift` when available. Enable `set -o pipefail` so build and test failures propagate.
- Use SimSlim for iOS simulator resource trimming and simulator fleet checks when iOS tools are installed.
- Use OpenAI Docs MCP for current OpenAI API, Codex, model, and platform documentation when available.

## Communication

- Be concise and direct.
- State assumptions when they affect behavior or risk.
- Call out commands that were not run when verification is incomplete.

## OpenWiki

- Treat an existing `openwiki/` directory as an opt-in repository knowledge layer. For a concrete question that would benefit from architecture, terminology, invariants, or workflow context, use `openwiki_search` and then `openwiki_read` for relevant sections when the integration is available. Otherwise, start with `openwiki/quickstart.md` and follow relevant pages. Do not preload the wiki for every task.
- Read `openwiki/INSTRUCTIONS.md` when planning or reviewing wiki generation; it is a user-authored scope brief.
- Use OpenWiki as a secondary verification source, not as a substitute for current source and tests. Use a fresh code-review-graph for live symbol relationships, impact, and test coverage; verify material wiki claims against source, tests, and the graph before relying on them.
- When OpenWiki disagrees with current source or tests, current source and tests are authoritative. Call out the conflicting page or claim as stale and explain which evidence supersedes it.
- Before finalizing a broad implementation or review, revisit the relevant wiki pages and their grounded source or claim references to check for missed constraints and documentation drift.
- If a repository has no `openwiki/` directory, continue with code-review-graph or `rg`; do not initialize one automatically.
- Generate or refresh a wiki only when the user explicitly asks, including explicit enrollment in the local `openwiki-watch` scheduled updater. Enrollment authorizes scheduled updates only for that repository; invoking `openwiki-here` also authorizes interactive initialization if its wiki is missing. Installing the updater does not enroll anything or authorize initialization. Otherwise, if an existing wiki appears stale, report that and recommend an update without running it. Prefer an installed Codex or Claude OpenWiki integration for an authorized interactive run; standalone `openwiki --init` and `openwiki --update` remain available. Check `.openwikiignore` before generation so sensitive and irrelevant paths stay outside its source scope. Review generated `openwiki/` content and OpenWiki-managed blocks in root `AGENTS.md` and `CLAUDE.md`.
- Coding-agent integrations use the agent's authenticated session. Standalone CLI provider configuration and credentials stay local in `~/.openwiki/.env`; never add credentials to a repository or backup.
