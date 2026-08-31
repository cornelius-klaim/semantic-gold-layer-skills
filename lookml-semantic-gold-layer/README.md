# lookml-semantic-gold-layer — skill README

A Claude skill that builds, models, and reviews **LookML / Looker semantic models** the way
*The Semantic Gold Layer* teaches — correct-by-construction, grain-correct, governed, AI-ready. It can
start from a business question **or** be pointed at a live warehouse: introspect it, identify the source
system + industry, ask the mandatory clarifying questions, then generate a layered mesh (thin conformed hub
+ per-domain spokes) with certified measures, explores, dashboards, and full documentation.

- **Entry point:** `SKILL.md` (loaded when the skill runs). Deep-dive material is in `references/`,
  starting templates in `templates/`.
- **What it produces:** layered LookML projects, an optional live build on a real Looker instance
  (validated → deployed → dashboards rendered), and three deliverables — `BUILD-LOG.md`,
  `ARCHITECTURE.md`, and a self-contained `architecture.html`.

---

## What the skill uses (prerequisites)

The skill itself holds **no credentials**. Everything sensitive lives *outside* the skill, in your own
environment. Here is the full list of what it touches and where the secret actually lives.

| Capability | Used for | Where the credential lives (NOT in this skill) |
|---|---|---|
| **Looker API3 credentials** (client_id + client_secret) | Everything live — introspect via SQL Runner, create/validate/deploy projects & models, build & render dashboards, via the Python `looker_sdk` | A `looker.ini` file **or** `LOOKERSDK_*` env vars, on your machine only |
| **A Looker → warehouse connection** (BigQuery / Snowflake / …) | The skill reads the warehouse **through** this connection (SQL Runner), so it needs no separate warehouse login for introspection/modeling | Configured once in **Looker Admin → Connections**; the warehouse **service-account key** is uploaded there by a Looker admin — never handled by the skill |
| **Git host account + `gh` CLI** | Each Looker project is git-backed; the skill provisions repos, adds a Looker **deploy key** (write access), pushes LookML | Your `gh auth` token / SSH keys, on your machine |
| **Python `looker_sdk`** | The SDK client used by all the live steps | `pip install looker_sdk` |
| **(Optional) Playwright MCP** | A few IDE-only actions the API can't do reliably (git "Pull from Production", deleting a project) | Your interactive Looker login in the browser |

> **The skill never needs, stores, or prints your BigQuery service-account key.** Warehouse access is
> brokered by the Looker connection. If you ever choose to introspect a warehouse *directly* (outside
> Looker), that would be your own SA key in your own env — still not part of this skill.

---

## Setup (one time)

1. **Looker API3 key.** In Looker: **Admin → Users → (your user) → Edit Keys → New API3 Key**. Copy the
   **Client ID** and **Client Secret**.

2. **Store them outside the skill.** Create `~/.looker.ini` (and `chmod 600` it):
   ```ini
   [Looker]
   base_url=https://YOUR-INSTANCE.cloud.looker.com:19999   ; API port (or 443 on some hosts)
   client_id=YOUR_CLIENT_ID
   client_secret=YOUR_CLIENT_SECRET
   verify_ssl=true
   ```
   Then point the SDK at it: `export LOOKERSDK_CONFIG_FILE=~/.looker.ini` (or set
   `LOOKERSDK_BASE_URL` / `LOOKERSDK_CLIENT_ID` / `LOOKERSDK_CLIENT_SECRET` as env vars instead).
   **Add `*.ini` to your `.gitignore` — never commit this file.**

3. **Warehouse connection in Looker.** Make sure a connection to your warehouse exists
   (**Admin → Connections**). For BigQuery this is where a Looker admin uploads the BQ **service-account
   JSON** and grants it `bigquery.jobs.create` (+ read on the datasets). The skill just references the
   **connection name** — it never sees the key. Public data (`bigquery-public-data.*`) is world-readable,
   so any BQ connection can introspect it.

4. **Git.** `gh auth login` (needs `repo` scope to create/push project repos). The skill adds a Looker
   deploy key to each repo with write access so `deploy_to_production` can push.

5. **Python + SDK.** `pip install looker_sdk`.

6. **(Optional) Playwright MCP** for the IDE-only steps — you'll be asked to log into Looker in the
   browser when one is needed.

### Smoke test
```python
import looker_sdk
sdk = looker_sdk.init40("~/.looker.ini")   # or init40() with env vars
print(sdk.me().display_name)               # auth OK
print([c.name for c in sdk.all_connections()])  # your warehouse connection name(s)
```

---

## Security & safety notes

- **No secrets in the skill.** This repo contains method, references, and templates only — grep it: there
  are no client ids/secrets, `.ini` files, SA keys, tokens, or instance-specific credentials.
- **Access is scaffolded, never invented.** The skill emits **fail-closed** `access_filter` / `access_grant`
  stubs with `# TODO(owner)` where security clearly *should* exist (PII, tenant/region keys, financials).
  Real policy is the data owner's to set.
- **Production deploys and repo creation are consequential** — the skill treats them as gated actions that
  need explicit human go-ahead.
- **Human review is mandatory.** The output is a correct-by-construction **skeleton** (grain, joins,
  sourced metric definitions, dashboards). A domain owner (business logic) and a LookML/security reviewer
  (governance) must review it before it is trusted or deployed. The skill accelerates the first draft; it
  does not replace the steward.

---

## Layout

```
lookml-semantic-gold-layer/
├── SKILL.md                       # entry point — method, workflow, rules
├── README.md                      # this file
├── references/                    # read-on-demand deep dives
│   ├── discovery-and-research.md  #   introspect a warehouse; identify source system + industry
│   ├── live-looker-checklist.md   #   operational preflight for driving Looker via the SDK/API
│   ├── eight-properties.md        #   the acceptance criteria
│   ├── review-checklist.md        #   Must/Should review gate
│   ├── anti-patterns.md           #   the traps + fixes
│   ├── view-best-practices.md     #   views, dimensions, measures, grouping
│   ├── model-best-practices.md    #   models, explores, joins/fan-out, layered includes
│   ├── dashboards.md              #   rich sectioned dashboards, tabs, viz types, theming
│   ├── period-over-period.md      #   time-comparison patterns
│   └── lookml-reference.md        #   condensed LookML syntax (Appendix A)
└── templates/                     # copy-and-adapt starting files
    ├── northwind.model.lkml
    └── order_items.view.lkml
```
