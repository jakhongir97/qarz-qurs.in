# Reusable prompt — "Project Map" artifact

Paste the block below into Claude Code inside **any** repository. It reproduces the
Qarz-Qurs Design Map (artifact `e7f7eade`) and fixes the four things that map got wrong:
light-theme-only, 5.4k inline styles that made re-editing a python-script job, no
machine-readable source, and unverified claims sitting next to verified ones.

---

Build me a **Project Map**: one self-contained HTML page that puts this entire product on a
single surface — every user-facing surface as it ships *today*, the routes between them, the
source file that defines each one, the endpoint or data it touches, and every state it can reach.

Read it out of this repository. Not from memory, not from the README, not from the design
files, not from what the product "probably" does. If a fact is not in the source, it does not
go on the map — it goes in the gap register, marked.

## Phase 0 — inventory first, drawing later

1. Work out what a "surface" is here before you count any: screens/sheets/alerts and deep-link
   landers (mobile), routes/layouts/modals/error boundaries (web), resources/jobs/webhooks/admin
   pages (backend), commands/subcommands/interactive prompts (CLI).
2. Enumerate **all** of them, including the ones nobody screenshots: permission primers, empty
   states, blocking gates, app-lock and privacy overlays, offline and error branches, the
   root-level sheet hosts, the states behind feature flags.
3. Give each a stable ID — zone letter + number (`A1`, `B2`, …). IDs are permanent: never
   renumber, never reuse. A deleted surface leaves a hole.
4. Group into 6–10 **zones** by the job the user is doing, not by folder layout.
5. Build the endpoint/data inventory: read the file that declares them, then cross-check each
   one against the actual server routes / schema / handler if that source is reachable. Label
   every entry `match` / `mismatch` / `missing`. Note which deploy or branch you checked against.
6. **Stop and show me the inventory** — zones, surface count, endpoint counts, what you could
   not resolve — before you draw a single pixel.

## Phase 1 — read the tree (parallelize: one reader per zone)

Each reader returns, per surface, only what it can cite:

- `id`, `name`, zone
- **Source** — `path/File.ext:line` for the definition, not the call site
- **Copy** — the literal user-visible strings, resolved from the localization/string files, in
  the app's real wording. Not paraphrase.
- **Calls** — method + path (or query/job/command), plus the qualifier that matters:
  auth tier, retry count, what happens on failure
- **Models / state owned**
- **Behaviour** — the one rule a newcomer would get wrong
- **Exits** — `→ ID` with the *condition* on each edge ("on 201", "cancel drops the parked action")
- **States** — every state the code can actually reach (default, loading, empty, error,
  keyboard, cooldown, expired, restricted, offline…)
- **Notes** — each tagged: `▲` design rationale · `!` blocker or risk · `◆` vendor/platform
  limitation · `Δ` changed since the last version of this map

Every factual claim carries a citation. A reader that cannot cite says "unresolved" — it does
not guess.

## Phase 2 — verify before you draw

Second pass, adversarial: a different reader per zone whose job is to *refute*. Does that exit
exist? Is that endpoint actually called from that surface? Is that copy string current, or was
it renamed? Claims that survive with a citation get drawn; the rest get marked or dropped.

Then run the graph checks and report them as findings, not as decoration:

- orphans (no inbound path), dead ends (no outbound path)
- states reachable in code that no surface renders
- endpoints called by no surface, and surfaces calling endpoints that do not exist
- surfaces whose drawn pixels predate their last code change

## Phase 3 — the page

One HTML file, self-contained (no CDN, no external fonts, no remote images), read top to bottom.

**Header** — product name, `Project map`, version + date, one lede paragraph saying what the
map is and that it was read from source, then a short paragraph on what changed since the last
version.

**Stat strip** — the numbers that make the map auditable at a glance: surfaces · drawn here
(`38 / 56`) · states captured · endpoints · endpoint delta (`+63 · −16`) · languages/locales ·
open gaps. Every number must be recomputable from the page itself.

**Legend** — the four evidence tiers, used consistently everywhere after this point:
rendered from source and matches the build · documented but not drawn · known gap or owner
decision · fixed since last version. Plus the convention for endpoint chips.

**Zones** — `ZONE 01 … 09`. Each opens with a title, a one-line subtitle that states the
zone's rule (`consent gate + 6 steps · skip exists once, at step 4`), and an intro paragraph
that makes an argument about the zone rather than describing it.

**Surface cards** — one per surface, in flow order. Each card carries:

- the ID badge, name, and an evidence badge when it is not plain "drawn from source"
- a hand-drawn mock of the surface using the **real copy strings**, real layout, real control
  order — CSS boxes and inline SVG icons, no screenshots, no images
- the annotation blocks: Source · Calls · Models · Behaviour · Exits · state chips
- the tagged notes (`▲ ! ◆ Δ`)

A surface you could not draw still gets a card, marked `documented · not drawn`, with every
annotation block filled. Undrawn is a known quantity; missing is a lie.

**Layer: state coverage** — a grid of surfaces × states showing which states have actually
been reviewed vs. which are merely reachable. If the coverage data is stale, say so in a banner
at the top of the grid with the date and what has changed since.

**Layer: gap register** — numbered, with receipts on both sides:
closed since last version · missing/mismatched backend contracts · fixed · open, with owner.
Every entry names the commit, endpoint, or file that proves it.

**Layer: roadmap** — phases, each with a title, a scope line, a time horizon, and the numbered
items inside it. Where a measurable outcome exists (rating, coverage %, latency), price each
phase with it. Close with what the roadmap *cannot* fix and why.

**Method footnote** — how the map was built, how many readers, what files were read, what was
verified against what, and the date. State plainly that nothing was drawn from memory.

## Build rules (these are the difference between a map and a poster)

- **Themed, not painted.** Define the whole palette as CSS custom properties on `:root`;
  redefine only the tokens under `@media (prefers-color-scheme: dark)` guarded as
  `:root:not([data-theme="light"])`, and again under `:root[data-theme="dark"]`. Give `body` an
  explicit token background. Never hard-code a background colour on the page.
- **Classes, not inline styles.** Every repeated element (card, chip, annotation row, phone
  frame, zone header) is a CSS class. A future edit must be a find-and-replace, not a parser.
  Each surface card is one block delimited by `<!-- ID:A1 -->` … `<!-- /ID:A1 -->` so it can be
  sliced out programmatically.
- **Ship the source with the page.** Embed the whole map as data in
  `<script type="application/json" id="map-data">` — `{surfaces:[{id,name,zone,files,calls,
  exits:[{to,condition}],states,notes,evidence}], endpoints:[…], gaps:[…], meta:{version,date}}`
  — and write the same JSON next to the HTML. The page renders *from* the prose, but the JSON
  is what the next version diffs against. Do not let the map exist only inside the artifact.
- **Small JS, only for navigation**: zone jump list, text search, and a "gaps only" filter.
  No framework, no build step, degrades to a readable page with JS off.
- **Wide content scrolls inside its own container**; the page body never scrolls sideways.
- **Evidence discipline**: no invented endpoints, no rounded-off counts, no "should be". Where
  two sources disagree, show both and name which one you trust.

Publish it as an artifact, print the stat line, and list anything you left unresolved.

---

## Update mode (run this instead, for v2, v3 …)

Same as above, with these changes: fetch the existing map and its JSON first, keep every ID
stable, and re-read the whole tree rather than patching what you remember. Every card gets a
`Δ Since v1:` line when it moved, and the header carries the endpoint delta. Surfaces that
disappeared move to the gap register with the commit that removed them — they do not silently
vanish.
