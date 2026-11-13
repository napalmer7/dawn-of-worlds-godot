# Population growth and settlement expansion

The user approved continuing from race/city founding into growth and expansion. Use the TypeScript geopolitics implementation as the reference; integrate with the current Godot registry and saved-session invariants.

## Rules and implementation choices

- Simulate once at the end of a complete round in Age 2/3, before the next initiative roll/autosave. Opening/loading a world or ending an individual NPC turn must not simulate growth.
- Each active, inhabited city gains floor(population × growth rate). Rate = (5% base + fertility × 8% + terrain adjustment) × race procreation_rate × agriculture tier multiplier, bounded 0–50%. Plains/forest adjustment +3%; desert/tundra −4%. Agriculture multipliers follow the existing tree: 1/1.1/1.2/1.3/1.5. Ruined/empty cities do not grow or provide settlers. Cap populations at the save format's maximum integer.
- Explicit cell fertility takes precedence. For maps predating fertility, defaults are plains .7, forest .55, hills .35, swamp .4, mountains .15, desert .1, tundra .15, volcanic .05; water 0. This avoids changing old map records on load.
- Each realm claims one connected, unowned, dry neighboring cell per round. Eight-neighbor adjacency wraps east/west and clamps at the poles. No water crossings or rival land claims. Prefer fertile/resource-bearing sites, breaking ties by index. Rotate realm processing order each round so contested claims do not always favor the first-created realm.
- Once territory reaches four cells per existing active settlement, found at most one town per realm per round. Choose a reachable owned site, migrate 180 people from the largest active city with at least 500 people, and preserve total population through the transfer. New towns start growing next round. Keep the existing capital and use unique deterministic IDs/names. These deterministic thresholds replace the TypeScript version's settlement chance and are documented balance defaults for this milestone.
- Persist the last simulated round in registry metadata (optional in existing version-2 saves). Loading never catches up missed rounds. Require synchronized cell/city populations and valid ownership for all new towns.
- Display realm totals, territory size, all settlements, growth information and colony/history entries. Add a territory tint/border and owner survey for claimed cells. Shaping water clears uninhabited claims; inhabited cities remain protected until destruction/relocation exists.

## Scope

Keep race creation, saves and the current interface functional. NPC actions and research controls remain separate later milestones. Existing agriculture data can already affect growth; do not expose new research UI here. No diplomacy, trade, warfare, starvation or sea migration is added.

## Verification

Exact population increments and migration conservation, once-per-round timing across age changes and loading, dry/occupied/rival/isolated frontier handling, east/west wrap without polar wrap, zero/ruined populations, competing realms, save compatibility and corruption rejection, inspector/map updates, all previous regression suites, rendered review and independent code review.
