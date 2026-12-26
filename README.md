# Auto Action Bar (AAB) 0.4.8

An out-of-combat setup tool for **WoW: Forever 1.60.1** (interface 16001). This first catalog matches English spell names (`enUS` / `enGB`). No libraries, network access or other addons are required.

## Install with WowUp

The public release is https://github.com/shawndseibert/AAB. In WowUp-CF open **Get Addons**, choose **Install from URL**, and paste that repository URL. Later versions show up under **Check Updates**. The installed folder must be `AddOns\AAB`, with `AAB_Forever.toc` inside it.

## Install and try it

1. With the client closed, extract the zip into `World of Warcraft\_forever_\Interface\AddOns\` or copy the `AAB` folder there. The result should be `AddOns\AAB\AAB_Forever.toc`, not `AddOns\AAB\AAB\…`.
2. Enable **Auto Action Bar (AAB)** in the AddOns list. Log in and type `/aab` or use the addon compartment. `/autoactionbar` also works.
3. For a first test, select a spare page and check **Empty only**. The preview is laid out left to right like the bar, and each slot shows its real key, such as Q, 2, 3, 4. A slot with no bind stays blank. **Main bar** is the bar on screen. **Main bar page 2 · hidden** is the next main-bar page, which uses the same keys but is not the bar you are looking at.
4. The second pair of arrows switches layouts. Hover any row to compare the original action with the proposal and read the exact macro. Click a row to pin or unpin its slot. Pins persist for this character.
5. Click **Apply layout** once. With **Empty only** off, Apply replaces the spells, items and macros on the slots it needs, and creates any missing `AAB ` macro before assigning it. Check the result and click **Undo** on the same page to restore the last setup. Replacing a bar button does not delete the old macro from `/macro`.
6. **Keybinds** is separate. It draws the keyboard and mouse. Gold keys are the ones that will change: A and D strafe, main bar `1 2 3 4 5 Q E R F C X Z`, Shift with those keys on the bottom-left bar, and G to interact. Each of those keys shows the spell currently on the bar button it will press. Hover a key for the full spell name. Set **extra** mouse buttons to match your mouse; mouse buttons keep their current binds and show the spell those binds cast. Nothing changes until **Confirm**. **Restore previous** puts the old keys back. Mouse buttons stay as they are.

## Save and restore

On the main window, **Save current** opens the name box. Type a name such as `Questing` and click **Save current**. That stores the bars you have now, not the suggested setup. Saving doesn't move anything. Use the same name again and confirm if you want to replace that save. Named saves stay until you delete them.

**Restore saved** opens the same window on the list of saves. Choose a name, review the pages, then click **Restore page** or **Restore all** and **Confirm**. **Undo** can reverse the last restore.

- **Original layout** is kept once, before the first bar change. It is a safety copy, not a new save after every Apply. It cannot reconstruct bars that were already changed before this copy existed.
- AAB does not keep a rolling pile of automatic backups. Name the setups you want to recall. **Undo** covers the last Apply or restore on the pages it changed.
- Restore opens on the main bar. The lower arrows move to other bars. A page marked hidden is not the bar currently on screen. Hover for current and proposed actions. A clear means a saved empty slot will remove the current shortcut. Restoring can replace later manual changes; **Undo** skips them.

Snapshots cover 156 player slots on pages 1–10 and 13–15, including stance and extra pages. They exclude vehicle/override pages, pet bars, key bindings and frame positions. Restore respects pins, but **Empty only** applies to setup recommendations, not an explicit restore. Missing spells, unavailable items, changed or ambiguous macros and unsupported actions are skipped, not treated as empty. Try again after switching builds or recovering a missing item. Restore never creates, edits or runs a macro.

## Priority guide

Select a layout, then click **Priority guide**. You can try this without ever clicking Apply. The setup window gives way to a compact, draggable guide. Drag it near the screen's center lines to snap it into alignment. Close it with Escape or the X, or type `/aab` to return to setup. Its position is saved per character.

Hunters and Paladins get live suggestions using their learned spells. The guide checks the current target, mana, buffs, range and cooldowns four times per second while open. It explains the suggestion; it doesn't press a key, direct a pet, change an action slot or assume an ability is available when the client hides its cooldown. Restricted information is skipped or replaced with general priorities. Other classes get their selected layout's play notes.

- **Hunter:** Questing favors pet upkeep, mark, sting and Summon Hawk. Aimed Shot alone doesn't identify a Marksmanship build. Marksmanship favors ranged shots, Survival prefers available melee strikes, and **Ranged · Packs** opts into area damage. Check nearby enemies yourself. The guide doesn't count active hawks; the Arcane Shot alternative is conditional.
- **Paladin:** Seal choice uses the selected layout and gear. Retribution checks Echo of Command stacks with Unsealed Wrath, execute health and creature type. Protection checks for a shield. Holy considers the selected ally, **not** the unit under your mouse; mouseover macros can cast on a different ally.
- **Tuning:** The 25% mana reserve, 40% pet-heal threshold and 35/60/95% healing bands are starting heuristics, not game rules. They live in `Priority.lua`. Select the relevant encounter layout yourself; AAB doesn't count nearby enemies or predict their remaining lifespan.

Opening the window never changes a bar. The active page can be a stance, stealth or form page; switch into the desired form first. **Apply layout** changes one 12-slot page. It does not enable bars, change bindings, move frames, spend talent points or cast abilities. Keybinds change only from the **Keybinds** button. Vehicle, possession and temporary override bars are excluded. During combat a request to open AAB waits for combat to end; Apply, Restore and Undo never run automatically.

## How it recommends a layout

`Profiles.lua` contains 34 starter layouts across the nine classes. `Build.lua` filters them against the active spellbook, removes duplicates, selects trained ranks and uses specialization, active talent names and signature abilities to rank the choices. Before level 10, AAB offers the class's starter layout. On a Paladin, weapon type and a shield also affect seal placement. Reopen the window after training or changing your build.

The notes are short play priorities, not a promise that every mentioned ability is trained. The preview is limited to spells AAB can actually find. Packs, healing and tanking can call for different decisions: choose the layout that fits the encounter. The suggested button order and matching weights are AAB's own choices, not measured DPS, a live vote or a simulation.

### Catalog sources

Guide snapshot reviewed 2026-12-26 for Forever 1.60.1. No live fetching or scraping happens in the game.

- [WarcraftMaps: all class and spec rotations](https://warcraftmaps.com/classes/rotations) — class priorities and roles, including [Feral](https://warcraftmaps.com/classes/druid/feral-combat/rotation) and [Beast Mastery](https://warcraftmaps.com/classes/hunter/beast-mastery/rotation).
- [Icy Veins: Beast Mastery leveling](https://www.icy-veins.com/wow-forever/beast-mastery-hunter-leveling/), [Wowhead: Survival leveling](https://www.wowhead.com/forever/guide/classes/hunter/survival/dps-leveling-tips), [TimeSaver: Survival](https://timesaver.gg/guides/wow-forever/hunter/survival/rotation) and [Marksmanship](https://timesaver.gg/guides/wow-forever/hunter/marksmanship/rotation) — pet, shared shot cooldowns, ranged packs and melee priorities.
- [Wowhead: Retribution leveling](https://www.wowhead.com/forever/guide/classes/paladin/retribution/dps-leveling-tips) and [TimeSaver: Retribution](https://timesaver.gg/guides/wow-forever/paladin/retribution) — seal choice, Unsealed Wrath and pack priorities.
- [Wowhead: Echo of Command](https://www.wowhead.com/forever/spell=1311703/echo-of-command), [Azebott: Judgement](https://www.azebott.com/spell/20271-judgement), [Method: Protection](https://www.method.gg/wow-forever/class-guides/protection-paladin/rotation-and-playstyle) and [TimeSaver: Holy](https://timesaver.gg/guides/wow-forever/paladin/holy/rotation) — active seal, threat and healing decisions.
- Icy Veins: [Frost leveling](https://www.icy-veins.com/wow-forever/frost-mage-leveling/), [Arcane leveling](https://www.icy-veins.com/wow-forever/arcane-mage-leveling) and [Fire rotations](https://www.icy-veins.com/wow-forever/fire-mage-ranged-dps-pve-rotation-cooldowns-abilities) — spell priorities and variants.
- [TimeSaver Paladin macros](https://timesaver.gg/guides/wow-forever/paladin/macros) and [Classic WoW Forever Warrior macros](https://classicwowforever.com/macros/warrior/) — mouseover and start-attack patterns.

To add a layout, put its prioritized `core` spells in the class list, use `need` for any-of eligibility, `signals` for distinctive talents or spells, and `manual = true` for a situational option that should not be recommended automatically. Class `utility` fills remaining space. Record sources, patch and review date here when priorities change.

## What is backed up

`AABCharacterDB` holds pins, preferences, guide position, the original layout, named saves and one quick Undo record per changed page. Snapshots include spell IDs for exact ranks, plain item IDs, empty slots, and unique macro names, scopes and bodies for identity checks. Keep the character's SavedVariables private. A normal logout or `/reload` lets the client persist them. If a write fails, AAB attempts to roll back every touched page and retains unresolved entries for recovery. Apply leaves pinned slots, **Empty only** slots, and actions it cannot identify. A macro without a unique name stays until you rename it in `/macro`.

**Use macros** is on by default. AAB reuses a matching macro when one already exists, and otherwise creates the character macro and assigns it. Hunter Mark, pet care, Auto Shot and Aimed Shot have their own macros. Hunter's Mark sends the pet in and then casts the mark. Forever can title Call Pet with the pet's name, and AAB still treats that spell as Call Pet. Aimed Shot casts Arcane Shot while Shift is held, because Forever stops the macro when Aimed Shot is on cooldown. Arcane Shot also stays on its own slot. Other layouts can create up to one macro per category on a page: start melee attacks with a strike, prefer a friendly mouseover, or prefer a hostile mouseover. Mouseover actions fall back to normal targeting. They still require a keypress. Name conflicts and full storage fall back to plain spells. Undo restores slots, not the macro list: AAB never edits or deletes existing macros. Remove unwanted `AAB ` entries in `/macro` only when no bar or saved layout needs them.

## Verification

Run `lua5.1 tests/run.lua` from this directory with a Lua 5.1 interpreter. These tests use a mock client. The game loads only the six Lua files in the manifests. For a real-client smoke test, save a named layout, apply to a spare page, `/reload`, then preview and restore that page. Check the original, an item, an existing macro and empty slots. Try a manual edit before Undo, then test the guide, alternate forms and combat lockdown. Neither the mock nor static validation can prove in-game protected-action behavior.
