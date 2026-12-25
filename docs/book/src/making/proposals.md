# The neighbors propose

[The vision](../../../../VISION.md) says that different communities propose competing responses:
preservation, adaptation, relocation, management, exploitation or control. Before each of the three
decisions, three or four of the four groups of [People remember](remembrance.md) speak for an answer of
their own. **All of this page is a proposal**, and the owner may change any of it. The rules and the words
are in `src/game/proposals.gd`.

## Who proposes what

Each proposal is said by one of the people who stand there already, in two short lines: what they want,
what it costs, and who pays. Each of them says *we*, not *I*. *Nearest* means that the stance has no
answer of its own; when the player decides, the words of that person come back, and say which of the
answers on offer comes nearest. No answer was added for it.

| Decision | Group | Who | Stance | Answer |
| --- | --- | --- | --- | --- |
| The water | The farm families | the farmhand | relocation | nearest `town` |
| The water | Those who care for the old path | the orchard keeper | adaptation | nearest `pool` |
| The water | The people of Brassleaf | the porter | exploitation | `town` |
| The water | Those who look after Fernwood | the milliner | preservation | `pool` |
| The old path | The farm families | the farmer | control | nearest `around` |
| The old path | Those who care for the old path | the orchard keeper | preservation | `through` |
| The old path | The people of Brassleaf | the elder | management | nearest `lane`, else `around` |
| The caps | The farm families | the farmer | exploitation | `light` |
| The caps | Those who care for the old path | the orchard keeper | relocation | `left` |
| The caps | The people of Brassleaf | the porter | control | nearest `light` |
| The caps | Those who look after Fernwood | the doctor | management | `sleep` |

- **Every stance at least once.** Preservation, relocation, management, exploitation and control twice each,
  adaptation once. Those who live from the fields and the rails propose control, and mean it well: a fence
  along the bank, a bell at the gate and a watch at dusk; a register at the station of who goes into the
  Hollow, a bell on the first root, and never alone.
- **Nobody has to be asked.** The proposal is said the first time the player speaks to that person while
  the question is open, after whatever they remember. The way to a decision is as short as before: nothing
  here is needed for it. The old path is spoken of only once the water is given away, and the caps once
  Antlermoth is calm and the water given away, as before.
- **None is praised.** Each costs somebody something, and the game says nothing about which was best.

## In the journal

The page *What you decided* keeps what was heard under its open question, in pencil, one short line for
each group that has spoken, such as *Brassleaf: "A register of who goes in."* While a question is open it
has the right page, and what was already decided stands on the left in fewer words, with its price. Late in
the game, with more than three decided, the four oldest stand on the left in one line each, title and
price, and the newest on the right above the question: nothing decided is left out, and nothing runs under
the arrows, which `tests/test_upright.gd` checks at every size. Once the question is decided those lines
are gone and the decision is written there instead. What was heard is
a fact of the save, `proposal_heard_` with the decision and the group, so it is there after a restart, and
an older save simply has heard nothing yet.

## Afterwards

Once a question is decided, each of them says, once a day, one line about what they had asked for and what
came of it, where they speak already: in Brassleaf, at the farms, in the clinic, and at the milliner's
table. A new proposal the same day does not bring that line back, and neither does a restart: the day it
was said is a fact of the save, `proposal_after_said_` with the person. `tests/test_proposals.gd` holds this table against the data, every stance, at least three groups for
each decision, and what the journal shows, also after a restart. How it looks in the running game, also on
a phone: [design/verification/proposals](../../../../design/verification/proposals/README.md).
