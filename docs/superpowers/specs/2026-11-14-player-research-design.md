# Player research and technology effects

Continue the approved roadmap in its established Godot project and visual style. This batch closes player access to the five-branch research system and knowledge income; armies, travel, catastrophes and visual redesign remain separate milestones.

## Approach and decisions

Use the existing TechTree service and replace the unused signal-only tech modal with a themed PopupPanel. A realm selector lists only realms founded by the player; branch buttons select one of five branches, and a scrolling list shows its five tiers. This follows the TypeScript reference's realm/branch/tier hierarchy. A second simulation implementation or an all-25-cards dock would duplicate rules or overload the gameplay layout. The user has authorized continuing implementation without further design check-ins; these routine UI choices are the implementer's calls.

- Research is reachable from top navigation and the Races powers panel, without a map selection. Opening, browsing and closing spend nothing. The current realm/branch remain selected during purchases.
- Every tier shows its technology name, benefits, and owned/next/locked status. Only the immediate next tier can be purchased; no tier skipping. Age 1, other turns, insufficient power, tier cap, foreign/missing realms and realms without inhabited cities explain why research is unavailable. Cost stays the already established canonical 6/4 power in Age 2/3, without the TypeScript tier surcharges or skip rules.
- One pure `research_error(civ_id, category, deity_id)` serves both display and execution. Purchase uses the existing guarded research transaction and records the real effect in history. Signals refresh visible UI after the transaction completes; focus and scroll remain usable.
- Central effect queries return attack, defense, growth multiplier, wealth per city, mana capability and logistics range from current tiers. Preserve existing combat bonus behavior, including tier-3 arcane defense. Agriculture's growth calculation consumes the same query. Ready combat and travel capabilities are labeled as awaiting those systems; do not promise active armies, mana spending or ocean migration.
- Knowledge gives each existing active inhabited city +0/5/15/30/60 wealth per completed Age 2/3 round, by current tier. This is a research bonus, not a full trade economy. New towns start at zero and earn next round. Ruined/empty cities do not earn. Use the existing once-per-round simulation watermark. Wealth is a nonnegative bounded integer, persisted in version-2 entity records; missing legacy wealth defaults to zero. Display city and realm wealth in inspection and research.
- Use shared dark/gold styling, visible keyboard focus, fixed header/footer and scrolling cards. Verify at 1280×720 and 800×480. No dependency or project configuration changes.

## Acceptance

Exercise actual button paths, multiple owned realms, foreign exclusions, all branches to tier 5, rejected/stale submissions, exact costs, live affordability, history, growth effects and knowledge earnings. Verify old saves, malformed wealth rejection, save/load/Continue without replay, and all prior suites. Render normal/compact research screens and independently review the final branch. Preserve the user's existing project.godot edits.
