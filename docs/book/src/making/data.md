# Data and code: who may touch what

Content is data. Files are found by listing their folder with
`ResourceLoader.list_directory`, so adding one never edits a shared list.

| Folder | Class | Holds |
| --- | --- | --- |
| `src/data/affinities/` | `AffinityDefinition` | `id`, `display_name`, `color`, `strong_against`, `resists`, `strike` |
| `src/data/moves/` | `MoveDefinition` | `id`, `display_name`, `description`, `affinity`, `is_instinct`, `power`, `priority`, `effects` |
| (inside moves) | `MoveEffect` | `kind`, `on_self`, `stat`, `amount`, `status`, `turns` |
| `src/data/statuses/` | `StatusDefinition` | `id`, `display_name`, `description`, `color` and its numbers |
| `src/data/traits/` | `TraitDefinition` | `id`, `display_name`, `description`, `hook`, numbers |
| `src/data/tempers/` | `TemperDefinition` | `id`, `description` (a few words for the journal) and what it counts for how much, see [Tempers](battle-rules.md#tempers) |
| `src/data/creatures/` | `CreatureDefinition` | everything in the vision's creature list, including `species_text`, `habitat`, `rarity`, `base_exp`, `learnset` (move ID to level), `evolves_to`, `evolution_level`, `behavior`, `recruitment`, `observation` (a second way, by watching it, or none), `trait_id`, `temper`, `adaptation_id`, `voice` |
| `src/data/recruitment/` | `RecruitmentCondition` | `id`, `kind` (treat, calm_then_treat, observe, help), numbers and hint text |
| `src/data/encounters/` | `EncounterDefinition` | `id`, `kind`, `creatures`: the fixed party of the rival or the guardian, each an `EncounterCreature` with `species`, `level`, `given_name` and, if it does not carry what it learned last, `moves`; `against_full_party`: who else comes against six; `ready_margin` |
| `src/data/adaptations/` | `AdaptationDefinition` | `id`, `display_name`, `description` |
| `src/data/spirits/` | `SpiritDefinition` | `id`, `sort_order`, `title`, `whereabouts`, `story`, `after` (a fact) and `after_words` (what each of its values adds), `picture` |
| `src/data/items/` | `InventoryItemDefinition` | as now, plus `sort_order` |
| `src/data/spawns/` | `SpawnDefinition` | `id`, `creature`, `position`, `whereabouts`, `home`, `lowest_level`, `highest_level`, `roams`, `return_seconds`, `after`, `always_another` |

Everything is read through `ContentCatalog`: `ContentCatalog.move(id)` for one,
`ContentCatalog.moves()` for all. Content names other content by ID, except
`recruitment` and `observation`, which are the conditions themselves. IDs are the file name; affinity IDs
start with a capital (`Plant`).

What a creature must have is written once, in `workbench/creature_checks.gd`. The tests and
the workbench both ask there, so a new rule goes there. The workbench is a scene for whoever
makes creatures. It is not exported, and nothing in `src/` may use it. How to add a creature:
[A new creature](new-creature.md).

| `MoveEffect.kind` | Meaning |
| --- | --- |
| `STAGE` | moves `stat` by `amount` stages |
| `STATUS` | gives `status`, for `turns` turns or, when 0, the status's own length |
| `HEAL` | restores `amount` of maximum HP, at once or, with `turns`, at the end of each of the next `turns` turns |
| `CLEANSE` | ends the status |
| `GUARD` | multiplies damage taken for the rest of the turn by `amount` |
| `COUNTER` | if a technique hits the user this turn, its next technique deals `amount` times the damage. An Instinct can therefore prepare a counter without dealing damage (**Proposal**) |
| `PUNISH_SWITCH` | if the opponent is switching out, strikes it before it leaves, for `amount` times the damage |
| `HURRY` | the user's next technique comes before every other move. It waits until then, or until the user leaves the field |
| `WELCOME` | whoever comes in next on the user's side gets back `amount` of maximum HP |

Effects follow the damage, in order. Each species has one trait; what a trait
does is its `TraitDefinition.Hook`. Evolved creatures keep the trait of their
first form (**Proposal**). The sums are in `BattleRules`: `technique_damage`,
`stage_factor`, `effectiveness_against` and `status_hp_loss`.

`CreatureInstance` holds `experience`, `known_moves`, `equipped_moves` (the
Instinct last), `status` and `has_tended`. Change moves with `learn()` and `equip()`, which
refuse an invalid set. A new instance knows every move up to its level and equips
the latest three techniques and the latest Instinct (**Proposal**).
