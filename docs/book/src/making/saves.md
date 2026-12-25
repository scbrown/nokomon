# Saves

A save is version 2: party, sanctuary, satchel, world facts and position. `tended` may be
missing for a creature, as in saves from before friends could tend each other. A won battle
against the rival or the guardian is a fact before the summary shows, so that it is in
the same save as the EXP.

`packs` holds the names of the packs that were on (`src/packs/`), and is missing without one. It
is only there to tell the player which one is not on now; the save opens either way.

`SaveStore` never writes over a save it cannot use. Each save that loads is copied to
`save.previous.json`; when the save is damaged, the game goes on from that copy and says
so, and the damaged file stays beside it as `save.aside-1.json` (**Proposal**). A save
from a newer version is only moved aside. In a browser each tab has its own copy of the
files, so only the tab that saved or loaded last may save (`SaveTabs`); the other one
says that the page must be loaded again (**Proposal**).
Whatever happens is saved at once. A walk, on which nothing happens, is saved where the
player stops, every ten seconds, and when the window closes or loses the focus
(`Main.STOP_SECONDS`, `Main.WALK_SECONDS`): a browser tab can be gone at any time without
asking. After a save that failed it is not tried again on a walk, so that the player hears
of it once (**Proposal**).
