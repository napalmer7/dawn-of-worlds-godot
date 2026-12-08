# Holy and arcane orders

Continue the approved roadmap from2a82d55. Connect the unused orders.gd placeholder to real founding, passive effects, commands, inspection and persistence. Use the TypeScript OrderCreationModal hierarchy (role, host, title, creed) and its five role identities as reference. The specification supplies canonical6/4 founding and3/2 command costs; retain them without technology discounts. The user has repeatedly requested continuing implementation without extra design check-ins; the routine mechanics below are implementer decisions.

## Approach and scope

Registry owns optional version2 order records. An Orders service validates and commits paid actions; pure shared OrderRules defines roles and derived effects. A themed popup manages owned orders and reads all world orders. Query passive effects from active chapter cities instead of permanently copying buffs into realms/armies, so destruction immediately suspends them. Alternatives (signal-only creation or copied stats) would repeat the placeholder's missing behavior or leave stale bonuses. NPC automatic founding, espionage/diplomacy, research discounts and custom miracles remain separate work.

## Records and limits

Order fields: id, name (1–80, single line), description (0–240, single line), type, civ_id, city_id, creator_deity_id, founded_year, last_command_round (initial0). Five roles: knightly, religious, arcane, druidic, syndicate. One order of each role per realm, unique case-insensitive title across the world. Found only in an inhabited, unruined city of a living realm created by the acting deity, on that deity's turn in Age2/3. All validation precedes spending. A busy guard plus the established spend-notification guard prevent callback replay.

Older saves default orders to empty. Validate unique IDs/titles and realm-role pairs, creator/realm/city links, bounded strings/integers and last_command_round<=saved current_round. Preserve orders in ruined cities as dormant records; do not silently relocate or delete them. Their active state is derived from a living realm and an inhabited unruined host. Saving/loading never grants founding wealth or commands again.

## Real benefits and commands

Founding grants15 city wealth (35 for syndicates), saturating at the existing integer cap; history reports the actual gain. The reference's unsupported faith/tech-affinity promises are replaced by the working effects below, rather than displayed as implemented.

| Role | Passive while chapter is active | Paid command |
|---|---|---|
| Knightly Chapter | +1 realm army attack; +2 defense at its host city | Rally one army of the same realm, clearing positive fatigue |
| Holy Monastic Order | +1 realm defense | Consecrate: shift realm alignment+1, capped at+1 |
| Arcane College | +1 realm defense | Strengthen host's base walls+1, up to3 |
| Druidic Circle | Effective fertility×1.3 at host city, capped1.0 | Restore host's base fertility+0.1, capped1.0 |
| Shadow Syndicate | +5 wealth to inhabited host per completed round | Trade mission grants15 host wealth up to cap |

One successful command per order per round, persisted through saves. Reject unavailable/no-effect commands without power loss, including zero-fatigue rally, capped alignment/walls/fertility/wealth, wrong realm army, foreign actor and dormant chapters. Rally does not reset army movement/battle timing. The druidic bonus feeds the current growth formula; syndicate income uses the existing once-per-round simulation watermark and new-town timing. Combat reports show separate order modifiers, preserving existing technology values and wall caps; legacy reports default missing order fields to0. Host-city defense applies even when an allied realm supplies its garrison.

## Interface and acceptance

Orders navigation and Miracles → Orders open the native dark/gold panel. Formation section: owned city, role, title, optional creed, exact costs/availability, Found. Command section: owned order, role/effects/active status, optional own-realm army for Rally, command cost/cooldown/disabled reason, Command. Read-only world roster includes patron, host, role and dormancy. Browsing/cancel is free and preserves map selection/scope. Keep fixed Close, scrolling content, long-name clipping, keyboard reachability and1280×720/800×480 bounds. Extend Civilizations/Guide and battle reports with actual order data.

Tests cover all roles/costs, effect queries and real battle/growth/income, invalid/duplicate/poor/wrong-turn founding, command caps/cooldown, callback replay, host ruin/extinction, malformed/legacy saves and load/Continue without replay. Exercise actual buttons, live availability and layout. Run all prior647 checks, rendered checks and independent review before committing.
