# plans/digests/

Plan-scoped **research digests** written by the fleet loop. One file per plan:
`plans/digests/<slug>.json` (e.g. `strip-azure-powershell.json`).

The `<slug>` is the plan's `plan_id`, which equals its filename stem — so plan
`plans/strip-azure-powershell.md` pairs with digest `plans/digests/strip-azure-powershell.json`. One
human-readable key, no separate identifier to keep in sync. Digests for legacy `NNN-*` plans keep
their original key; don't rename them.

- **Producer**: the native `explore` agent gathers the context; the **primary** synthesizes the digest
  JSON from that report and writes it here. (`explore` returns prose, not schema-conformant JSON.)
- **Consumers**: `rubber-duck`, the implementer, and `@validator` read it first to avoid redundant
  discovery.
- **Multi-session plans only**: a digest exists to spare *future sessions* rediscovery. Within one
  session that context is already in hand, so single-session and trivial plans skip it entirely.
- **Advisory, not authoritative**: read first, but still search when confidence/trust is low, the plan
  changed, files are missing, or the digest is stale.
- **Canonical schema + lifecycle**: defined once in `.github/skills/fleet-loop/SKILL.md`. Digests are
  removed or archived when their plan is completed, abandoned, or superseded.

Do not hand-edit these files; regenerate via the fleet loop.
