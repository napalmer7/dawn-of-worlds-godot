# 🪐 Dawn of Worlds: Genesis of Deities (Godot 4 Edition)

[![Godot Engine](https://img.shields.io/badge/Godot-4.3%2B-blue.svg?logo=godot-engine)](https://godotengine.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-emerald.svg)](LICENSE)
[![Genre](https://img.shields.io/badge/Genre-Single--Player%20God%20Simulation-purple.svg)]()
[![Specification](https://img.shields.io/badge/Spec-v2.4%20Master-amber.svg)](GAME_SPECIFICATION.md)

> A faithful, single-player digital god-game simulation directly inspired by John Bobek’s acclaimed 2005 tabletop world-building game *Dawn of Worlds*. Built from the ground up for **Godot 4.3+** using modular GDScript architecture.

---

## 📖 Table of Contents
- [Executive Overview](#-executive-overview)
- [Core Game Loop](#-core-game-loop)
- [The Three Mythological Ages](#-the-three-mythological-ages)
- [Divine Economy & Thrift Bonus](#-divine-economy--thrift-bonus)
- [Canonical Table of Powers](#-canonical-table-of-powers)
- [Spherical Fibonacci Lattice & Biomes](#-spherical-fibonacci-lattice--biomes)
- [Cascading Ripple Rules](#-cascading-ripple-rules)
- [Combat Resolution & Siege Engine](#-combat-resolution--siege-engine)
- [5-Tier Technology Tree](#-5-tier-technology-tree)
- [Apocalyptic Catastrophes & Extinction Rules](#-apocalyptic-catastrophes--extinction-rules)
- [Autonomous NPC Pantheon](#-autonomous-npc-pantheon)
- [Project Architecture & Directory Layout](#-project-architecture--directory-layout)
- [Getting Started & Opening in Godot](#-getting-started--opening-in-godot)
- [Autoload Singletons](#-autoload-singletons)
- [License](#-license)

---

## 🌟 Executive Overview
In **Dawn of Worlds: Genesis of Deities**, the player takes the mantle of a Creator Deity, seated in a celestial council alongside autonomous rival deities. Across three distinct mythological epochs, deities roll $2d6$ power points to sculpt physical topography, weave climate currents, breathe life into sentient races, establish holy and arcane orders, guide civilization breakthroughs across a 5-tier technology tree, wage wars, unleash apocalyptic catastrophes, and transcribe their world's epic history through a historical chronicler.

---

## 🔄 Core Game Loop
1. **Roll Power Points**: At the start of each round, every deity rolls $2d6$ plus their accumulated **Thrift Bonus**.
2. **Determine Turn Order**: Deities act in descending order of their initiative roll for that round.
3. **Execute Divine Powers**: On their turn, deities invoke actions from the canonical **Table of Powers**, spending power points to shape geography, birth races, found orders, research tech, command armies, or weave miracles.
4. **End Turn & Simulate Demographics**: Once the player ends their turn, rival AI deities execute autonomous turns. At the round's conclusion, the world simulates demographic expansion, trade arteries, spontaneous monster emergence (10% default), and army battles.
5. **Epochal Progression**: After 5 rounds of Age 1, the world ascends into the 2nd Age. After 5 rounds of Age 2, it ascends into the 3rd Age (infinite sandbox).

---

## ⏳ The Three Mythological Ages

| Epoch | Epoch Name | Rounds | Scale / Round | Core Focus |
|---|---|---|---|---|
| **Age 1** | First Dawn — Age of Order & Shaping | 5 Rounds | 500 Years | Continental uplift, sea sinking, mountains, biomes, miracles. Early race creation costs double; growth begins in Age 2. |
| **Age 2** | The Second Age — Awakening of Mortals | 5 Rounds | 100 Years | Synthesize races, cradle cities, subrace adaptations, monster emergence, divine curses. |
| **Age 3** | The Third Age — Era of Empires & Orders | Infinite | 10 Years | Holy/arcane orders, 5-tier tech tree, army clashes, siege warfare, catastrophes, avatars. |

---

## ⚡ Divine Economy & Thrift Bonus
$$\text{Power Gained} = \text{Roll}(2d6) + \text{Thrift Bonus}$$

- **Thrift Rule (Official Dawn of Worlds Rulebook)**: Deities who end their turn with **$5$ or fewer unspent power points** receive a $+1$ Thrift bonus for the following round (capped at $+3$). If a deity ends their turn with $>5$ points, their Thrift bonus resets to $0$.
- **Power Carry-Over**: Unused power points never decay; they accumulate indefinitely to allow saving for major Tier-5 tech or apocalyptic catastrophes.

---

## 📜 Table of Powers and Age Modifiers

| Action Key | Action Name | Age 1 Cost | Age 2 Cost | Age 3 Cost | Mechanical Description |
|---|---|---|---|---|---|
| `shape_land` | Shape Climate / Land | **5** | **8** | **10** | Raise mountains, sink oceans, shape plains, forests, volcanic crags, or tundra. |
| `create_race` | Create Sentient Race | **12** | **6** | **9** | Synthesize a new intelligent species with cradle sanctuary city & coat of arms. |
| `create_subrace` | Create Subrace / Evolve | *Locked* | **6** | **6** | Adapt an existing species in-place or birth a divergent splinter realm. |
| `curse_race` | Curse / Corrupt Race | *Locked* | **6** | **6** | Malevolent divine curse corrupting an entire race or splintering an evil cult realm. |
| `command_race` | Command Race | *Locked* | **4** | **6** | Direct a race to build a new colony settlement, expanding realm boundaries. |
| `advance_race` | Advance Race / City | *Locked* | **8** | **8** | Impart unique cultural crafts, architectural mastery, or fertility. |
| `advance_civ` | Advance Civ (Tech) | *Locked* | **6** | **4** | Research connected discoveries across Warfare, Agriculture, Knowledge, Arcane and Naval. |
| `command_city` | Command City (Army) | *Locked* | **4** | **3** | Mobilize a grand army host from a city garrison to march or defend. |
| `create_order` | Create Holy / Arcane Order | *Locked* | **6** | **4** | Establish a chivalric chapter, mage cabal, druid circle, or syndicate. |
| `command_order`| Command Order | *Locked* | **3** | **2** | Dispatch orders on sanctified crusades or intelligence maneuvers. |
| `purify_civ` | Purify Civ (+1 Align) | **4** | **3** | **3** | Shift an empire's alignment toward Sacred Virtue (+1 Good). |
| `corrupt_civ` | Corrupt Civ (-1 Align) | **3** | **2** | **2** | Lure an empire toward Abyssal Ambition (-1 Evil). |
| `catastrophe` | Apocalyptic Catastrophe| **10** | **10** | **10** | Unleash Meteor, Supervolcano, Deluge, or Wildfire across 3.8 radial zone. |
| `custom_miracle`| Weave Custom Miracle | **5** | **5** | **5** | Player-engineered divine miracle altering climate, fertility, aura, or boons. |
| `create_avatar`| Create Divine Avatar | **10** | **7** | **8** | Manifest a towering demigod, celestial archon, or high wyrm on the map. |
| `command_avatar`| Command Avatar | **2** | **1** | **1** | Direct avatar to lead hosts in battle or execute divine miracles at zero cost. |

---

## 🌐 Spherical Fibonacci Lattice & Biomes
Rather than a distorted square grid, the world map is modeled as a spherical Fibonacci lattice on an oblate spheroid with 11 distinct terrain types:
- **Submerged**: `deep_ocean` (elevation $\le -0.5$), `ocean` ($-0.5 \dots -0.2$), `shallow_water` ($-0.2 \dots 0.0$).
- **Dry Land**: `plains`, `forest`, `hills`, `mountains`, `swamp`, `desert`, `tundra`, `volcanic`.

---

## 🌊 Cascading Ripple Rules
- **Sink Ocean (2 Stages)**:
  - *Stage 1*: Lowers elevation by $0.28$, creating inland freshwater lakes (`shallow_water`).
  - *Stage 2*: Drops ground zero to $-0.85$ (`deep_ocean`), ring 1 to $-0.55$, ring 2 to coastal shallows.
- **Arid Desert Cascade**: Desiccating winds turn Ring 0-1 to desert, Ring 2 to plains, Ring 3 to forest.
- **Frozen Tundra Cascade**: Freezes plains and forests into tundra while **preserving mountain and hill peaks**.

---

## ⚔️ Combat Resolution & Siege Engine
$$\text{Attacker Score} = \text{Roll}(2d6) + \text{Weapon Tech Bonus} + \text{Racial Bonus} - \text{Fatigue}$$
$$\text{Defender Score} = \text{Roll}(2d6) + \text{Armor Tech Bonus} + \text{Terrain Bonus} + \text{City Walls} + \text{Racial Bonus} - \text{Fatigue}$$

- **Tech Bonuses**: Mithril Warblades ($+5$), Adamantine Armor ($+4$), Tempered Steel ($+3$), Bronze ($+1$), High Wizardry ($+2$).
- **Outcome**:
  - Win by $\ge 5$: Defender army annihilated; city walls demolished, population decimated by $70\%$, city marked `ruined`.
  - Win by $1-4$: Defender army routed; city walls damaged.
  - Defender holds: Attacker repelled with heavy casualties.

---

## 🔬 5-Tier Technology Tree
1. **Martial & Warfare**: T1 Stone Weapons $\to$ T2 Bronze Armaments $\to$ T3 Iron Forging $\to$ T4 Tempered Steel $\to$ T5 Mithril Warblades & Adamantine Armor.
2. **Agriculture & Foodways**: Foodways → Seed Keeping → Crop Rotation → Selective Breeding → Living Granaries, plus Irrigation, Pastoralism and Foraging policies.
3. **Philosophy & Knowledge**: Writing backbone: Oral Traditions → Clay Tablets → Written Word → Libraries → Great Archives, with Infrastructure and Scholarship alternatives below.
4. **Arcane & Sacred Arts**: T1 Animist Totems $\to$ T2 Runecraft $\to$ T3 Leyline Tapping $\to$ T4 High Wizardry $\to$ T5 Divine Ascension & Astral Conduits.
5. **Naval & Logistics**: Watercraft → Coastal Sailing → Navigation → Ocean Voyaging → Celestial Navigation, plus Trade, Naval Warfare and Shipbuilding policies.

---

## ☄️ Apocalyptic Catastrophes & Extinction Rules
Disasters impact a **3.8 radial shockwave**:
- **Ring 0–1**: Settlements instantly ruined, population dropped to $\le 15\%$, fortifications wiped out.
- **Ring 2**: Outer cities suffer $70\%$ casualties and wall breaches.
- **Civilization Extinction Check**:
  - If a civilization has **zero active cities outside the disaster zone**, it is **wiped out into extinction**.
  - If it possesses surviving settlements outside the zone, the civilization endures, and its capital automatically relocates to the strongest surviving city.

---

## 👑 Autonomous NPC Pantheon
- **Solaria, Lady of the Dawning Sun**: Benevolent builder, plains, agriculture, sacred virtue.
- **Ignis-Khan, The Pyre Sovereign**: Volcanic warmonger, magma spires, martial races, iron forging.
- **Zephyros, Lord of Roaring Winds**: Tempest shaper, archipelago explorer, naval caravels.
- **Gorgoroth, The World-Breaker**: Destructive titan, earthquakes, mountain crags, goblin raids.
- **Elysia, The Verdant Mother**: Nature weaver, dense forests, druid circles, fertility miracles.
- **Nyxathor, The Void Gazer**: Shadow schemer, corrupts mortal kings, eldritch curses.

---

## 📁 Complete Project Architecture (25 Files)
```
res://
├── project.godot                     # Engine configuration & Autoload registrations
├── icon.svg                          # Game icon asset
├── LICENSE                           # MIT License
├── GAME_SPECIFICATION.md             # Complete v2.4 Master Specification Document
├── scenes/
│   ├── main.tscn                     # Master scene linking Camera, WorldMap, and UI
│   ├── world_map.tscn                # Visual 2D/3D Fibonacci grid renderer
│   └── ui/
│       ├── hud.tscn                  # Top status bar, power counter, turn tracker
│       ├── powers_dock.tscn          # Table of Powers drawer with age gating
│       ├── tech_tree_modal.tscn      # 5-tier breakthrough tree modal
│       └── battle_modal.tscn         # 2d6 battle clash resolution dialog
├── scripts/
│   ├── core/
│   │   ├── game_manager.gd           # Epoch machine, turn flow, power economy, thrift rule
│   │   ├── rules_engine.gd           # Table of Powers costs, 2d6 rolls, action validators
│   │   └── event_bus.gd              # Decoupled signal bus for game events
│   ├── simulation/
│   │   ├── world_grid.gd             # Fibonacci lattice, 11 terrains, cascading ripples
│   │   ├── race.gd                   # Sentient species, traits, physiology, dual-mode evolution
│   │   ├── monstrous_races.gd        # Spontaneous monster emergence (10% roll)
│   │   ├── tech_tree.gd              # 5 categories x 5 tiers with combat & wealth modifiers
│   │   ├── combat_engine.gd          # Battle formula, siege fallout, city ruination
│   │   ├── catastrophe_system.gd     # 3.8 radial shockwave & civilization extinction
│   │   ├── orders.gd                 # Holy/Arcane orders, settlement binding, realm buffs
│   │   ├── heraldry.gd               # Dynamic Coat-of-Arms procedural generator
│   │   ├── geopolitics.gd            # Demographics, trade routes, border expansion
│   │   ├── miracles.gd               # Custom miracle enchantment engine
│   │   └── save_manager.gd           # Auto-save & state serialization
│   ├── ai/
│   │   └── npc_deity_ai.gd           # Autonomous pantheon AI strategic priority trees
│   ├── chronicle/
│   │   └── chronicler.gd             # Multi-age historical event logging & saga formatting
│   └── ui/
│       ├── main_hud.gd               # HUD event binding and feedback animations
│       ├── powers_dock.gd            # Collapsible powers dock UI controller
│       ├── tech_tree_modal.gd        # Interactive tech tree controller
│       └── battle_modal.gd           # Battle clash cinematic modal controller
└── .github/
    └── workflows/
        └── godot-ci.yml              # Headless validation, GDScript linting, export tests
```

---

## 🚀 Getting Started & Opening in Godot

### Prerequisites
- **Godot Engine 4.3 or newer** (Standard version or .NET version). [Download from godotengine.org](https://godotengine.org/download)

### Steps to Open
1. **Clone the Repository**:
   ```bash
   git clone https://github.com/<YOUR_USERNAME>/<YOUR_REPOSITORY_NAME>.git
   cd <YOUR_REPOSITORY_NAME>
   ```
2. **Launch Godot Engine**.
3. In the Project Manager, click **Import**.
4. Browse to the cloned directory and select the `project.godot` file.
5. Click **Import & Edit**.
6. Press **F5** (or click the Play icon in the top right) to open the start menu.

### Start Menu & Saved Worlds

- **New Game** opens pantheon setup. Choose0–10 NPCs, use the six presets or generate/edit profiles, then Begin New World to create an independent round1 world.
- **Load Game** lists worlds with their age, round, year, and last-played time.
- **Continue** resumes the most recently played usable save. It is disabled before the first save exists.
- **Settings** is reserved for a future update.
- In the game, use **Save World** or **Save & Return to Menu**. The game also saves at the start of each player turn and when closing the game window normally. A failed save keeps the world open and displays an error.

Saves live in Godot's `user://saves/` folder as versioned JSON records, one per world, with a previous-file backup. Version 2 includes races, civilizations, cities and ownership relationships; earlier terrain-only Godot saves migrate automatically when loaded. On Windows, the default location is `%APPDATA%/Godot/app_userdata/Dawn of Worlds: Genesis of Deities/saves/`. These are Godot saves; importing the TypeScript version's saves is not supported yet.

### Gameplay Interface

The gameplay screen uses the same dark/gold theme as the start and load menus. The atlas and powers dock have separate layout areas. **Hide Powers** expands the atlas area; **Show Powers** restores the dock. Compact windows scroll to keep lower controls reachable.

The atlas supports click/drag and Shift-click selection, a resource toggle, a terrain legend, and survey details. Terrain cards show the actual RulesEngine price (5/8/10 power by age: base 5 × 1/1.5/2, rounded up); scope changes the affected area, with the same price for every scope in this version. Unaffordable actions are disabled and explain why in their tooltips. Unimplemented climate tools and the 3D globe are marked unavailable. Cities now opens military commands.

**Pantheon**, **Chronicle**, and **Guide** open themed informational dialogs using the current game data.

### Creating Your First Civilization

1. Choose a suitable empty land cell in any age. Early creation is more expensive; population growth begins in Age 2.
2. Select exactly one empty land cell and open **Races → Create Race**. Creation costs 12/6/9 power in Ages 1/2/3 (base 6 × 2/1/1.5).
3. Name your people and optionally their civilization/capital; choose their traits, alignment and anatomy. Blank realm/capital names receive defaults. Cancel spends nothing.
4. Confirm to found a capital with 500 inhabitants. **Civilizations** shows its race profile, founder, city, population, alignment and heraldry. The selected-cell survey and Chronicle also reflect the founding.

Founding records survive Save, Load and Continue. Water shaping protects settlements, ruins and armies; use the reviewed Catastrophes controls for destructive changes. Other deities now found their own realms. Use **Research** to guide technology in realms you founded.

### Race Synthesis and Fantasy Archetypes

**Races → Create Race** now opens a larger three-view creator:

- **Synthesizer:** create a profile manually or generate one; roll species/demonym and realm names; edit skin, anatomy, senses, cognition, society, lifespan, metabolism, alignment, banner color, habitats and traits. Military (0–6) and growth (0.4–3) values affect combat and demographics. Research affinity and inhabited favored habitats affect natural learning from Age 2.
- **Fantasy Archetypes:** filter Civilized, Monstrous or Aberration peoples. Humans, Elves, Dwarves, Halflings, Orcs, Goblins, Kobolds, Lizardmen, Troglodytes, Revenants and Demonic Chitin all have complete editable profiles. **Customize / Synthesize** loads a copy into the form; **Adapt to Cradle** regenerates the card's myth and culture for its location.
- **Current Races:** inspect founded peoples, their profiles, lore and stats without altering them.

**Adapt Myth and Culture to Cradle** uses the selected terrain, latitude/longitude, nearby coast, resources and culture. Prose is editable; regeneration is explicit. The context label identifies its original cradle and warns after retargeting. Local generation works without a network service and does not change simulation randomness. Browsing, loading, name rolls and generation spend no power; **Awaken Species** uses current 12/6/9 costs. Save/Load/Continue preserve the profile and selected civilization banner; earlier saves receive safe defaults. Descriptive traits and anatomy do not grant unimplemented immunities or water movement.

### Growth and Frontier Settlements

After every complete round in Age 2/3, active cities grow from a 5% base rate modified by terrain, fertility, the race's procreation rate and agriculture. Each realm may claim one adjacent unowned land cell; it cannot overwrite a rival's land or cross water.

A realm with at least four territory cells per active settlement can found one new town that round. It moves 180 colonists from a city with at least 500 inhabitants along a connected land route. The transfer conserves population, preserves the capital, and the new town starts growing the following round. Fertile/resource-bearing sites are preferred; contested frontier priority rotates between realms.

The atlas outlines owned land. **Civilizations** shows realm population, territory size and every settlement's population/growth; **Chronicle** records expansion and new towns. Loading or reopening a world never advances its simulation. Earlier populated saves without the new metadata remain compatible.

### Civilization and Pantheon Browsers

**Civilizations** starts with a gallery of all created kingdoms' coats of arms and banners, including fallen realms. Select one to show its nameplate, race, founder, capital, population and alignment bar at the top; the other banners remain below. **Details** opens only that kingdom's founding myth, culture, physical profile, adaptations, settlements and a stylized race portrait. The capital link highlights its real atlas cell; the founder link opens that deity's summary.

Your own **Research & strategy** section is collapsed by default and can be expanded for natural learning, discoveries, skills, focus, doctrine/tradition and settlement wealth. Foreign private information is omitted. Foreign research names are also hidden in the visible Chronicle; complete history stays saved. Earning access through completed espionage/intelligence reports is roadmap work.

**Pantheon** follows the same flow: deity sigil gallery → selected summary → expanded lore, public traits and personality. Created-realm links lead to their civilization summary. Internal NPC action weights, research priorities and reserve goals are not shown here. Opening either browser returns to its gallery; Back and Close remain accessible while long content scrolls.

Banners use saved heraldic fields/charges; deity sigils use identity and color; race portraits use saved physical traits. Illustrations are generated locally and remain consistent across Save/Load/Continue without spending power or changing simulation randomness. Compact layouts support keyboard navigation and scrolling.

### Other Deities

NPCs repeatedly choose useful legal actions until none fit their available budget. They shape unclaimed land, found a living realm, research technologies, advance their people, found orders, weave blessings and manifest/command avatars according to their current age weights. Each successful action pays the same cost as the player; priorities of zero are disabled. Ownership, suitability, duplicate prevention and cooldowns remain enforced by the shared services. Player selection and shaping scope stay intact.

**New Game → Assemble the Pantheon** supports solo worlds and up to ten NPCs. Use the existing six presets, generate a council from a seed, add a preset or new deity, and edit identity, color, portfolio, ethos, myth, traits, aggression/patience/curiosity, favored habitats/coasts, racial archetype, alignment, first research branch and eight action weights for each age. Generation works locally and does not consume simulation randomness. Cancel leaves saved worlds intact.

Spending behavior is explicit: **Spend on useful actions** uses available points; **Frugal** retains the selected reserve; **Patient** saves for an avatar when that action is enabled and the deity has no living avatar, then manifests it when funded. Personality values influence relative action scores without enabling disabled actions. A deity with no legal useful option conserves its points. Chronicle stores actual paid effects and turn summaries; its visible view omits foreign research names. Pantheon opens a sigil gallery with public identity, lore and personality details; action weights, research priorities and reserve goals remain in New Game setup.

NPC-created races use the preferred archetype's real military/growth values, plus profile alignment and deity-colored banners. All five disciplines have connected specialization paths with shared costs, saved progress and real effects. Each confirmed discovery pays the shared advancement cost; agriculture and knowledge effects apply normally. Save/Load/Continue preserve profiles, identities, world changes and turn order without rerolling or repeating turns; older saved councils receive stable fallback profiles. Autonomous military campaigns, diplomacy, deeper relationship traits and further research balance remain later milestones.

### Player Research

Open **Research** in the top navigation, or **Races → Research Civilizations** in the powers dock. Choose one of your realms and a discipline, then select a discovery in its connected tree. Browse freely; only a successful purchase spends power: 6 in Age 2 or 4 in Age 3. Prerequisites must be learned first. Warfare, Arcane and Knowledge offer three paths each; Agriculture and Naval each offer four.

The screen shows known, available and locked nodes, named prerequisites, benefits, racial fit, study forecasts, affordability and turn restrictions. Purchases preserve the selected realm, discipline and node. Free controls choose a study path, active doctrine/tradition/policy and natural-learning focus. Compact windows scroll the graph and node details while keeping actions and Close accessible. The old tier-card screen and separate Warfare/Arcane popups have been replaced.

Agriculture multiplies population growth by 1/1.1/1.2/1.3/1.5. Knowledge adds 0/5/15/30/60 wealth to each existing inhabited city per completed round. New towns earn from their following round. **Civilizations → select your banner → Details → Research & strategy** shows city wealth and node details show the income unlocked. Older saves start with zero wealth; loading never awards another round's income. Coastal Trade policy adds income as described below; wealth spending and negotiated trade networks remain future work.

Martial and arcane bonuses now contribute to army battles. Naval technology determines movement speed and water transit. Mana spending remains future work.

### Natural Learning

Living player and NPC civilizations gain progress in all five disciplines after completed rounds from Age 2, without spending divine power. Age, population, settlements, cognition, culture, supported trait tags, inhabited favored habitats, resources, coasts, active orders and blessings influence the gains. Research affinity scales their learning pace. Nearby living cultures share knowledge; advanced neighbors help their weaker disciplines. Conflict provides martial experience, while sacking and disasters halve that round's learning for surviving realms.

**Research** shows progress, thresholds, current-condition forecasts, latest actual gains and their causes. Choose a free study focus in an owned inhabited realm for +3 base points in that discipline, or clear it. NPCs with enabled research priorities use their first preferred branch when no explicit focus is set. All realms use the same learning rules.

Thresholds are 100/160/240/340 points for tiers 2–5, with at most 80 points and one natural tier per discipline per round. Paid advancement preserves partial progress; reaching tier 5 clears it. New discoveries affect subsequent rounds, after current combat, income and growth have resolved. Ruined or extinct realms retain discoveries and partial progress while their study pauses. Save/Load/Continue preserve progress without replay; older worlds begin with zero accumulated study. **Civilizations → Details → Research & strategy** shows owned progress; the visible **Chronicle** shows your research discoveries. All five research trees are implemented. Diplomacy, negotiated trade networks, rebuilding and further balance remain later milestones.

### Branching Warfare Research

Open **Research → Warfare** to inspect three connected paths from Stone:

- **Metallurgy:** Bronze → Iron → Steel → Mithril. Existing martial equipment tiers and their bonuses remain intact.
- **Ranged:** Archery → Ironwood → Composite Bows → Runic Bows. Composite Bows requires Knowledge2; Runic Bows requires Arcane3.
- **Mounted:** Husbandry → Scouting → Cavalry → War Beasts. Cavalry requires Agriculture2; War Beasts requires Agriculture3.

Select a node to see its prerequisites, benefits, real cost and partial study. Confirm research for 6 power in Age2 or 4 in Age3. Choose **Study this path** to direct natural martial progress; switching retains partial work. Each side node has separate progress, using thresholds100/160/240/340. Natural discoveries can carry remaining points into the next node, bounded below its threshold; cross-discipline prerequisites learned this round become usable next round. All five disciplines now open directly as connected trees in the shared Research window.

**Use doctrine** chooses one free realm-wide fighting style. Equipment bonuses remain shared. Metallurgy keeps standard tactics; Archery unlocks Ranged and Cavalry unlocks Mounted. Ranged attack gains +1/+1/+2/+3 against unwalled targets along its path, but suffers -1 attacking walls; forest defense gains +1. Mounted gains +2 attack (+3 with War Beasts) and +1 defense on plains/desert; attack suffers -2 in hills/forest/swamp or -3 in mountains, and defense suffers -1 on those rough terrains. Other terrain is neutral. Learning every path does not stack doctrines.

Racial features affect the actual choices: keen/low-light senses add +1 Ranged attack against unwalled targets; agile/quadrupedal locomotion adds +1 Mounted open-ground attack, while slithering/scuttling subtracts1. Cunning cognition adds2 base natural Ranged study; Instinctual adds2 Mounted study. Node details explain the current race's fit. NPC research uses these features to choose legal paths and pays the same costs. **Armies**, **Civilizations**, and saved battle reports expose doctrines and separate tactics/fit modifiers. Older worlds retain their equipment and default to Metallurgy; discoveries, study progress and doctrine survive Save/Load/Continue.

### Branching Arcane Research

Open **Research → Arcane**. Spiritualism leads to three paths: **Mage** (Arcane Weaving → Leyline Mastery → High Wizardry → Astral Ascension), **Druid** (Naturalism → Druidcraft → Wild Magic → Worldsong), and **Divine/Pacts** (Apostate → Cleric → Covenant Wards → Eternal Pact). Mage nodes preserve the existing Arcane tiers and effects. Druidcraft requires Agriculture2, Wild Magic Agriculture3, and Worldsong Agriculture3 plus Knowledge3. Cleric/Covenant Wards/Eternal Pact require Knowledge2/3/4. Apostate represents choosing a new covenant; it forces no alignment or patron change.

Research costs6/4 in Ages2/3. Natural Arcane study follows the chosen path, preserving each partial study when you switch. Side-node thresholds are100/160/240/340; bounded carry and frozen round prerequisites prevent skipped discoveries or same-round cross unlocks. Paid research clears only the purchased side node's progress. Save/Load/Continue preserve paths, traditions and progress; older worlds start with Mage and retain their discoveries.

**Use tradition** selects one free realm tradition independently of Warfare doctrine. Druid tradition improves growth by ×1.03/1.06/1.09/1.12 along its path on plains/forest/swamp; photosynthetic skin adds0.02 on plains/forest, amphibious skin0.02 in swamp. Wild Magic/Worldsong give1/2 defense in forest/swamp. Divine/Pact tradition unlocks at Cleric: field defense1, inhabited-city defense1/2/3 along Cleric/Wards/Pact. Life-aura senses add1 Divine defense. Mage tier technology stays shared; inactive side traditions grant none of these extra effects. Reports show tradition defense and racial fit separately. Natural study also reflects supported cognition, society and existing research affinity; NPCs choose legal paths from those features and pay the same costs. Warfare Runic Bows specifically requires Mage tier3, Leyline Mastery.

### Armies and Battles

Open **Armies**, or **Cities → Armies & Battle Reports**. Choose an inhabited city you own and mobilize for 4 power in Age 2 or 3 in Age 3. Each city supports one army, and armies cannot stack on a cell. Mobilization does not deduct population. Other realms founded by the same deity are friendly.

Select a destination on the atlas before opening Armies, or enter its cell number in the panel. **Issue March Order** is free; **Hold Position** cancels it. Armies march once after a complete round, before settlement growth. Routes wrap east/west. Naval tiers move 1/2/3/4 cells per round; tier 5 completes any legal route in one round. Tier 1 crosses land/shallow water, tier 2 adds ocean, tier 3 adds deep ocean. Friendly forces are avoided when a detour exists; otherwise the army waits. A terrain change that removes all routes cancels the order.

A hostile army or inhabited rival city along the route triggers a battle and stops the march. Both sides roll 2d6 with live technology, racial and fatigue modifiers. Defenders add high ground and up to 3 wall defense. Positive margins destroy a defending army; negative margins destroy the attacker; a draw preserves both. Surviving forces recover fatigue after an idle round.

Margins 1–4 damage walls but leave the city active. A margin of at least 5 ruins the city, levels its walls and removes 70% of its population. A surviving city becomes the capital if needed; losing every active city marks the realm extinct, removes its remaining armies and releases non-city territory. Ruins remain historical records. Sacking does not transfer sovereignty.

Army banners and ruined-city crosses appear on the atlas; survey and Civilizations show the current records. **Last Battle Report** shows the actual rolls, modifiers, losses and capital/extinction consequences and remains available after loading. Saving or continuing never repeats a march or battle. NPC realms defend with their researched garrisons; autonomous military campaigns and diplomacy are later milestones.

### Catastrophes and Survival

Select exactly one atlas cell and open **Catastrophes**, or **Miracles → Catastrophes**. Meteor, Supervolcano, Deluge and Wildfire each cost **10 power in every age**. The popup sits beside the atlas: red cells mark the core, amber cells the fringe, within a wrapped 3.8-cell radius. Browse freely, then press **Review Impact** before **Unleash**. The impact summary predicts the actual population/army losses, ruins, capital relocation and extinction. Cancel spends nothing; changing target, type or world invalidates review.

Meteor leaves a flooded crater; Supervolcano raises volcanic land; Deluge submerges the blast region; Wildfire burns dry land/forests and lowers fertility while sparing water. Core cities retain 10% of their population as ruins; fringe cities retain 30% and survive if dry. Deluge ruins every flooded city. Forces in the effective blast are lost.

A damaged realm needs an active city **outside** the blast to survive. Otherwise its remaining fringe settlements collapse into ruins, remote armies disband and non-city claims are released. Surviving realms move affected capitals to their largest outside city. Sunken ruins remain linked historical records; they do not grow, earn income or mobilize.

The aftermath opens after casting. **Last Report** reopens it after saving/loading, including exact losses and surviving capitals. No disaster replays on Load or Continue. No-effect targets and stale reviews cannot spend power. Catastrophes remain player-directed; automatic NPC disasters and rebuilding ruins are future work.

### Holy and Arcane Orders

Open **Orders**, or **Miracles → Orders & Chapters**, in Age 2/3. Choose an inhabited city in a realm you founded, a role, a unique title and an optional creed. Founding costs **6 power in Age 2 or 4 in Age 3** and grants 15 city wealth (35 for syndicates). There is one order of each role per realm, including dormant historical chapters.

| Role | Active benefit | Command |
|---|---|---|
| Knightly Chapter | +1 realm attack; +2 host defense | Rally one same-realm army to clear fatigue |
| Holy Monastic Order | +1 realm defense | Raise alignment by 1, capped at +1 |
| Arcane College | +1 realm defense | Repair host base walls by 1, up to 3 |
| Druidic Circle | Host fertility ×1.3, capped at 1 | Restore host base fertility by 0.1, up to 1 |
| Shadow Syndicate | +5 host wealth each completed round | Trade mission grants up to 15 host wealth |

Commands cost **3/2 power in Ages 2/3**, with one successful command per order per round. Capped/no-effect commands spend nothing. Rally preserves army movement/battle timing. The screen shows current host wealth, walls, fertility, alignment and selected-army fatigue; the Chronicle records the actual result. Battle reports show order modifiers separately from technology and walls.

A ruined or empty chapter becomes **dormant**: its benefits and commands stop immediately. Orders remain historical records when a realm survives or becomes extinct. Their records, cooldowns and host relationships survive Save, Load and Continue without repeating founding wealth or commands. Older saves begin with no orders. NPC automatic founding and chapter relocation/rebuilding remain future work.

### Custom Miracle Weaving

Select one atlas cell and open **Miracles**, or **Miracles → Weave a Miracle**. Give the blessing a name, choose an effect and a duration of 1–3 completed rounds, then **Review** and **Weave**. Each gift costs **5 power in every age**, including the current round in its duration. Browsing and cancelling are free. Changing the form, target or world invalidates the review.

- **Blessing of Abundance** makes effective fertility 1.0 on dry land, including unoccupied land that may later be settled.
- **Leyline Conflux** grants an inhabited city up to 10 additional wealth per completed round, subject to its wealth cap.
- **Holy Sanctuary** adds 2 local city defense, shown separately in battle reports.

Positive gifts may bless rival cities. Only one miracle can occupy a cell, and capped effects cannot spend power. Base fertility and walls remain unchanged. Gifts expire after that round's combat, growth and income. Flooding, ruins or extinction end gifts whose targets become unsuitable; disasters preserve gifts on suitable surviving targets. The active roster, map rings, survey, civilization inspector and Chronicle show their status. Save, Load and Continue preserve remaining duration without replaying effects; older saves begin with no active miracles.

### Divine Avatars

Open **Avatars**, or **Miracles → Divine Avatars**. Select one dry-land cell, name your champion, optionally give it a title, and choose Demigod, Celestial Archon or High Wyrm. All forms share the same rules and can fly. Manifesting costs **10/7/8 power in Ages 1/2/3**. Each patron supports one living avatar; fallen records remain and allow a replacement.

Choose a command, select its target on the atlas, then **Review** and **Command**. Commands cost **2/1/1 power by age**, with one successful command per avatar per round:

- **Move:** fly to one neighboring cell, including water and the east/west map seam.
- **Lead Host:** join a same-patron army at your location, adding 2 attack and defense through this round's combat. The avatar follows its host's march and detaches after the completed round. A destroyed or disbanded host takes its attached leader with it.
- **Weave a blessing:** apply Abundance, Leyline or Sanctuary at the avatar's location for one completed round. Pay only the command cost; ordinary miracle suitability, capacity and one-miracle-per-cell limits still apply.

Invalid, capped and stale commands spend nothing. The roster shows living/fallen manifestations, current locations and command availability; stars and survey details mark living avatars on the atlas. Catastrophe previews and saved aftermath reports name avatar casualties, including leaders attached to remote hosts lost through extinction. Unattached avatars survive ordinary settlement ruin and can fly above newly submerged terrain. Save/Load/Continue preserve manifestations and cooldowns without repeating actions. Automatic NPC avatar policy and standalone avatar duels remain future work.

### In-Place Race Advancement

Open **Evolve Race**, or **Races → Advance a People**, from Age 2. Choose a race you created with a surviving inhabited settlement, an adaptation, and optional new names. **Review** shows the permanent profile changes, every affected settlement's current growth rate, and population totals. **Advance costs 8 power in both Ages 2 and 3**. Each preset is available once per race, with one successful advancement per race per round.

| Adaptation | Racial military change | Procreation change |
|---|---|---|
| Verdant | +1 | +0.2 |
| Desert | +1 | +0.1 |
| Magma and Ash | +2 | -0.1 |
| Frost | +1 | +0.1 |
| Deep Delver | +1 | None |
| Tidal | None | +0.3 |

Military is capped at 100 and procreation at 0.4–5. Existing traits are preserved; a new adaptation needs space under the eight-trait limit and a useful uncapped benefit. Preset names, skin and descriptive traits do not add hidden immunities, terrain powers or naval travel.

All realms of the same race share its growth and racial combat values immediately; population changes at the next round completion. Race/realm/city IDs, sovereignty, alignments, research and population remain intact. Civilizations and Chronicle show adaptations; Save/Load/Continue preserve their history and cooldowns without repeating upgrades. Creating a divergent subrace remains a separate planned feature, using Create Subrace pricing.

### Branching Knowledge Research

**Research → Knowledge** starts at Oral Traditions:

- **Writing:** Clay Tablets → Written Word → Libraries → Great Archives; existing city income remains shared.
- **Infrastructure:** Community → Roads → Logistics → Imperial Networks. Roads needs Agriculture2, Logistics Agriculture3, and Imperial Networks Naval3.
- **Scholarship:** Inquiry → Academies → Natural Philosophy → Universal Scholarship. The final three require Writing2/3/4 respectively; Universal Scholarship also needs Mage3.

Choose one free active Knowledge policy. Infrastructure multiplies settlement growth by 1.02/1.04/1.06/1.08 and Roads/Logistics/Imperial Networks add 1/2/3 march steps on entirely dry-land routes. Communal Democracy/Hive Collective adds 0.02 growth and 2 base Infrastructure study. Water eligibility and water-route speed remain naval rules. Scholarship grants 2/3/4/6 base natural-study points to the other four disciplines, never itself; Scholastic/Arcane Network adds 1 policy point and 2 Scholarship study points. Existing affinity, disruptions and the 80-point cap still apply.

Research uses the same 6/4 costs, bounded node progress, frozen prerequisites and once-per-round limits as Warfare and Arcane. NPCs choose legal cultural paths and fall back when blocked. Older worlds keep their Writing discoveries and income, default to Writing policy, and receive no free side-path effects. Save/Load/Continue preserve discoveries, policies and partial study without replay.

### Branching Agriculture and Naval Research

Open **Research → Agriculture** for four paths from Foodways:

- **Cultivation:** Seed Keeping → Crop Rotation → Selective Breeding → Living Granaries. Existing shared growth multipliers remain 1.1/1.2/1.3/1.5.
- **Irrigation:** Irrigation → Canals → Reservoirs → Watershed Stewardship. The later nodes require Clay Tablets, Written Word and Libraries respectively. Active policy adds 0.03/0.06/0.09/0.12 fertility, capped at1, at owned inhabited cities beside shallow water; desert/tundra also regain 0.01/0.02/0.03/0.04 base growth. Ocean/deep-ocean access alone does not qualify. Shallow water is the current freshwater abstraction.
- **Pastoralism:** Pastoralism → Animal Husbandry → Managed Pastures → Great Herds. The last two require Bronze/Iron. Active growth is ×1.02/1.04/1.06/1.08 on plains/hills and ×0.98 in forest/swamp/mountains.
- **Foraging:** Foraging → Herbalism → Agroforestry → Sacred Groves. The last two need Arcane Weaving/Leyline Mastery. Active growth is ×1.02/1.04/1.06/1.08 in forest/swamp and ×0.98 in desert/volcanic terrain.

Tribal society or Quadrupedal Gait gives +2 Pastoralism study and +0.02 positive growth multiplier. Forest-favored or Photosynthetic profiles get the same bounded Foraging fit; Scholastic cognition gives +2 Irrigation study. Multiple qualifying traits do not stack, and fit does not remove poor-terrain penalties. Cultivation growth stays shared; one Agriculture policy is active. Food inventories, famine, medical immunity and resource consumption are future work.

Open **Research → Naval** for four paths from Watercraft:

- **Navigation:** Coastal Sailing → Navigation → Ocean Voyaging → Celestial Navigation. Existing travel capabilities, 1/2/3/4/any-legal-route movement and historical global attack bonuses are preserved.
- **Trade:** Fishing Boats → Trade Galleys → Merchant Fleets → Maritime Networks. The last three require Clay Tablets/Written Word/Libraries, with Navigation also needed for Maritime Networks. Active policy adds 2/4/6/8 wealth per pre-existing inhabited coastal city each completed round; no landlocked income.
- **Naval Warfare:** Boarding Tactics → War Galleys → Heavy Warships → Mithrilclads. The last three require Bronze/Iron/Mithril. Active water attack is +1/1/2/3 and defense +0/1/1/2; Heavy Warships/Mithrilclads lose1 from each in shallow water, minimum0.
- **Shipbuilding:** Boatbuilding → Drydocks → Reinforced Hulls → Sky-Skiffs. Later nodes need Clay Tablets, Iron, then High Wizardry plus Navigation. Active water defense is +0/1/2/3; the last two add1/2 march steps on routes containing water.

Mercantile culture adds2 Trade study; Militaristic culture adds2 Naval Warfare study; Amphibious Skin adds2 Shipbuilding study and1 defending water-battle fit under active Warfare/Shipbuilding. These side bonuses do not affect inland combat or unlock deeper water. Knowledge's march bonus remains exclusive to entirely dry routes; historical global navigation remains the movement cap. Armies shows the actual selected-route budget; saved battle reports separate Naval policy and racial fit. Flying units, distinct ship classes, hull capacity, upkeep and negotiated trade networks remain later work.

Both trees use the same paid6/4 costs, optional validated saves, free policy/path/focus choices, capped natural study and NPC cultural selection/fallback as the other disciplines. Old worlds infer equivalent Cultivation/Navigation discoveries, retain all primary effects, and receive no free side discoveries. Existing Arcane/Warfare/Knowledge prerequisites still resolve to equivalent primary discoveries. Save/Load/Continue preserve state without replay.

### CI verification

GitHub Actions pins the official Godot 4.7.2 Windows archive and verifies its SHA256, imports the project, runs all regression suites and uploads logs even on failure. Run the same strict checks locally:

```powershell
.\tests\test_ci_runner.ps1
.\scripts\ci\verify_project.ps1 -GodotExecutable 'C:\Users\napal\Downloads\Godot_v4.7.2\Godot_v4.7.2-stable_win64_console.exe'
```

The runner rejects the wrong engine, nonzero exits, Godot errors even with exit zero, and missing suite-completion output. Eight fake-engine cases exercise these failure paths. Remote execution will be verified after this branch is submitted.

### Regression Checks

From the project folder on Windows:

```powershell
.\tests\run_tests.ps1 -GodotExecutable 'C:\Users\napal\Downloads\Godot_v4.7.2\Godot_v4.7.2-stable_win64_console.exe'
```

The runner isolates save data under the ignored `.godot/` folder and fails on script errors as well as failed assertions. Its twenty suites cover saved sessions, interface/input, founding/persistence, demographics/expansion, NPC world actions, player research, armies/conflict, catastrophes/survival, orders, miracles, avatars and race advancement/age-based costs and synthesis/archetype profiles and configurable NPC councils/spending, organic learning, all five research trees and graphical browsers. Checks include migration conservation, water-separated settlements, contested claims, legacy saves, once-per-round timing, research ownership/costs and protection against repeated actions during signal callbacks.

---

## ⚙️ Autoload Singletons
Configured in `project.godot`:
- `EventBus` (`res://scripts/core/event_bus.gd`): Handles global signals like `power_spent`, `epoch_advanced`, `battle_concluded`, and `chronicler_event_logged`.
- `RulesEngine` (`res://scripts/core/rules_engine.gd`): Enforces canonical costs and rule invariants.
- `GameManager` (`res://scripts/core/game_manager.gd`): Controls round state, active deity, and demographics.

---

## 📄 License
This project is open-source under the [MIT License](LICENSE).
Game mechanics inspired by John Bobek's *Dawn of Worlds* (2005).
