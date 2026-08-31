# Semantic Gold Layer — Claude skills

Companion skills to the book **The Semantic Gold Layer**. Two agent skills:

- **[`lookml-semantic-gold-layer/`](lookml-semantic-gold-layer/)** — build, model, and review LookML /
  Looker semantic models the book's way: correct by construction, grain-correct, governed, AI-ready. Point
  it at a warehouse and it discovers the schema, identifies the source system + industry, asks the
  mandatory questions, then generates a layered mesh (thin conformed hub + per-domain spokes) with
  certified measures, explores, rich dashboards, and full documentation. See its
  [README](lookml-semantic-gold-layer/README.md) for prerequisites and setup.

- **[`gemini-antigravity-cli/`](gemini-antigravity-cli/)** — how to use Google's **Gemini CLI** and the
  **Antigravity** agentic IDE (install, auth, context files, custom commands, MCP), including
  ready-to-copy files to run the Semantic Gold Layer method inside them.

## Use with Claude Code
Copy a skill folder into `~/.claude/skills/` (or your project's `.claude/skills/`). Claude surfaces it by
its `SKILL.md` description; invoke by asking for the task (e.g. "build a LookML model for this BigQuery
dataset") or, if enabled, `/lookml-semantic-gold-layer`.

## Security
These skills contain **no credentials** — method, references, and templates only. Anything sensitive
(Looker API keys, warehouse service-account access) lives outside the skill in your own environment
(`~/.looker.ini` / env vars / the Looker connection). The skills scaffold **fail-closed** access stubs and
never invent security policy; every generated model is a **skeleton that must be reviewed by a human**
(a domain owner for business logic, a LookML/security reviewer for governance) before it is trusted or
deployed.

## License
Method and documentation accompanying *The Semantic Gold Layer*.
