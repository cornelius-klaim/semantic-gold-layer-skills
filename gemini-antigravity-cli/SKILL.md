---
name: gemini-antigravity-cli
description: >
  Use Google's Gemini CLI and the Antigravity agentic IDE — install, authenticate, give them project
  context and custom commands, wire MCP servers, and run agentic coding tasks. ALSO covers porting a
  Claude skill (e.g. lookml-semantic-gold-layer) into Gemini CLI / Antigravity so the same method runs
  there. Triggers: "gemini cli", "@google/gemini-cli", "GEMINI.md", "gemini custom command", "antigravity",
  "google antigravity", "run this in gemini", "port this skill to gemini/antigravity", "gemini mcp".
---

# Google Gemini CLI & Antigravity

Two Google agentic tools, and how to drive them — plus how to run the **Semantic Gold Layer** LookML method
inside them. Details evolve fast (both are young); verify against the current docs
(`github.com/google-gemini/gemini-cli`, `antigravity.google`) when a flag or path doesn't match.

Note precedence: the user's own words > the tool's current docs > this skill.

---

## Gemini CLI — the open-source terminal agent

An open-source AI agent that runs in your terminal (Apache-2.0), backed by Gemini models, with a large
context window, built-in tools (file read/write, shell, web fetch/search), and MCP support.

### Install & run
```bash
npm install -g @google/gemini-cli      # or: npx https://github.com/google-gemini/gemini-cli
gemini                                  # start the interactive TUI in your project dir
gemini -p "summarize this repo"         # one-shot, non-interactive
```

### Authenticate (pick one)
- **Sign in with Google** — launches a browser OAuth; free tier includes generous Gemini access. Best for
  individuals.
- **API key** — get one from Google AI Studio, then `export GEMINI_API_KEY=...` (good for scripts/CI).
- **Vertex AI** — `export GOOGLE_API_KEY=...` + `export GOOGLE_GENAI_USE_VERTEXAI=true` (or app-default
  credentials) for GCP/enterprise, quotas and billing on your project.

### Give it context — `GEMINI.md`
Gemini CLI reads **`GEMINI.md`** instruction files hierarchically and concatenates them into the system
context (like `CLAUDE.md` for Claude Code):
- **Global:** `~/.gemini/GEMINI.md` — applies everywhere.
- **Project:** `./GEMINI.md` at the repo root — project rules.
- **Scoped:** `GEMINI.md` in a subdirectory — applies within that tree.

Put durable instructions there (conventions, do/don'ts, how to run tests). In-session, `/memory show`
prints what's loaded and `/memory refresh` reloads it.

### Custom commands (the `/name` shortcuts)
TOML files define reusable prompts, discovered from:
- **Global:** `~/.gemini/commands/`  ·  **Project:** `<project>/.gemini/commands/`
- Subdirectories namespace the command (`.gemini/commands/sgl/build.toml` → `/sgl:build`).

```toml
# ~/.gemini/commands/sgl.toml   →  invoked as  /sgl
description = "Build a Semantic Gold Layer LookML model from a warehouse or business question"
prompt = """
Follow the Semantic Gold Layer method: model the Refined zone at its lowest grain; one view per table with
a primary_key; certified measures defined once (>=10 per fact) composed by reference; verified join
relationships; fail-closed security stubs; layered files with the Appendix A cross-file include rule.
Ask >=5 clarifying questions before designing. {{args}}
"""
```
Invoke with `/sgl <your ask>`; `{{args}}` interpolates what follows. (Shell substitution `!{...}` and file
injection `@{path}` are also supported in prompts.)

### MCP servers (tools, incl. Looker)
Configure in `~/.gemini/settings.json` (global) or `<project>/.gemini/settings.json`:
```json
{
  "mcpServers": {
    "looker": { "command": "npx", "args": ["-y", "looker-mcp"], "env": { "LOOKERSDK_CONFIG_FILE": "~/.looker.ini" } }
  }
}
```
Then `/mcp` lists connected servers/tools. (Use the official Looker MCP if available; otherwise a local
`looker_sdk` script exposed over MCP.) **Keep credentials in env / `~/.looker.ini`, never in the committed
settings or `GEMINI.md`.**

### Handy in-session
`/tools` (list tools) · `/mcp` · `/memory` · `/stats` · `/chat save|resume` · `/compress` · YOLO/auto-accept
toggles for tool approval. Non-interactive mode + a `GEMINI.md` + a custom command is the way to script it
in CI.

---

## Antigravity — the agentic IDE (Gemini-powered)

Google **Antigravity** is an agent-first development platform (public preview) built around Gemini 3 (and
other models). It pairs an editor (VS Code-style) with an **Agent Manager** that runs agents across the
editor, terminal, and a browser, and emits **Artifacts** (task lists, implementation plans, walkthroughs,
screenshots) you review rather than watching every step.

### Getting started
- Download from `antigravity.google`, sign in with a Google account (free during preview, rate-limited).
- Work in **two surfaces:** the **Editor** (inline, IDE-native agent) and the **Agent Manager** (spawn and
  supervise multiple longer-running agents in parallel).
- Agents can drive a **browser** (via the bundled extension) for verification/screenshots.

### Steering it — rules, workflows, context, MCP
- **Rules / context:** give agents durable guidance the way you would with `GEMINI.md`/`CLAUDE.md` — a
  project rules/context file the agent reads. Put method + conventions there.
- **Workflows:** save a repeatable multi-step task the Agent Manager can re-run.
- **MCP:** connect external tools (e.g. a Looker MCP server) so agents can introspect/build against your
  systems; configure per the app's MCP settings and keep secrets in env, not in the workspace.
- **Artifacts** are the review surface — read the agent's plan/walkthrough before accepting changes; treat
  a production deploy or repo mutation as a gated step you approve.

---

## Porting the Semantic Gold Layer skill into either tool

The method is portable; only the delivery mechanism differs.

1. **Context file.** Copy the condensed brief in `assets/GEMINI.md` to the repo root as `GEMINI.md` (Gemini
   CLI) or paste it into Antigravity's rules/context. For the full method, also bring across the Claude
   skill's `references/` as plain docs the agent can open.
2. **Command.** Copy `assets/commands/sgl.toml` to `~/.gemini/commands/` (or `<project>/.gemini/commands/`)
   for a `/sgl` command in Gemini CLI. In Antigravity, save it as a **workflow**.
3. **Looker access.** Wire a Looker MCP server (above) so the agent can introspect via SQL Runner and
   build/validate/deploy — exactly the live path the Claude skill uses. Credentials stay in
   `~/.looker.ini` / env; **never** commit them or place them in `GEMINI.md`.
4. **Same guardrails.** Keep the non-negotiables: ask ≥5 questions before designing; ≥10 measures **and**
   ≥10 derived dimensions per fact, grouped with `group_label`; fail-closed security stubs (never invent
   policy); rich ≥20-tile sectioned dashboards; and the mandatory human-review disclaimer.

Ready-to-copy files: `assets/GEMINI.md`, `assets/commands/sgl.toml`.

## Security
Neither tool should ever carry your secrets in a committed file. Looker API keys and warehouse
service-account access live in `~/.looker.ini` / env / the Looker connection — the context files and
commands reference them by env var only. Add `*.ini` and `.gemini/` secrets to `.gitignore`.
