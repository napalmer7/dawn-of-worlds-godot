# Race and civilization foundation

The user approved the next roadmap deliverable: create a race on suitable land in Age 2, establish its civilization and founding city, inspect the result, and save/reload it.

## Behavior

- Races unlock in Age 2. Create Race costs the existing specification value: 6 power in Age 2, 8 in Age 3. Exactly one empty, unsubmerged land cell must be selected on the active player's turn.
- A themed, scrollable creation dialog names the race, civilization and capital, and configures demonym, traits, alignment and the existing race anatomy fields (skin, stature, limbs, lifespan, metabolism). Empty names, invalid profiles, occupied/water targets and insufficient power are rejected without charging or creating partial entities. Cancel is free.
- Commit creates linked race/civilization/city records, ownership on the selected cell, heraldry data, a visible city marker and a dated chronicle entry. Initial population is 500, neutral alignment by default, and all five technology branches start at tier 1. These initial defaults are implementation choices because the specification does not fix them.
- The powers panel has a real Races tab with live cost and availability. A Civilizations inspector lists each realm's species, founder, capital, population, profile, alignment and heraldic blazon. Selected city survey shows its name and ownership.
- New-game resets entities. Save schema version 2 persists entities and all relationships; version-1 empty-world saves migrate without losing terrain, power or history. Damaged relationships are rejected before changing live state. Existing saved worlds remain usable.

## Architecture and constraints

Scene-local CivilizationRegistry owns dictionary records and creation validation; existing scene paths remain stable. Race creation is one validated transaction, then signals notify map/HUD/history. Shared UI theme and a reusable form dialog provide the interface. Do not couple spending to merely opening a dialog.

Only this founding/inspection/persistence deliverable is implemented here. Growth, colony expansion, NPC civilization actions, tech research and the later visual redesign stay in their roadmap steps. Terrain shaping must refuse to submerge an occupied city until city destruction/relocation rules exist; do not permit orphaned city records.

## Acceptance

Reject Age 1, water, multiselection, occupied land, invalid names/profiles, wrong turn and insufficient power without mutations. Create in Age 2/3 with exact costs and linked records. Exercise actual form submission and inspector. Round-trip populated worlds through save/load/Continue, reset with New Game, load old saves, and reject broken references without changing live entities. Keep all 92 existing checks green and inspect rendered forms at compact/default sizes.
