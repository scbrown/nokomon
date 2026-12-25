# People remember

The farm families, those who care for the old path, the people of Brassleaf and those who look after
Fernwood remember what the player **did**, and are to them accordingly, in words and deeds. All of it is a
**Proposal**. The rules and the words are in `src/game/remembrance.gd`, what one sees of it is in
`src/world/features/remembrance.gd`, and the work that makes up for something in
`src/world/features/helping_hands.gd`.

Before each decision the same groups also propose an answer of their own, see
[The neighbors propose](proposals.md).

There is no number, no bar and no list of points, not in the code either. Everything follows from facts that
a deed has set, so an older save knows it all at once.

## What they do

| | What the player sees |
| --- | --- |
| **Greets** | calls out first, with the name of the familiar; the player has none |
| **Comes over** | walks up to the player, most of them with something small, once |
| **Opens** | the farmhouse has a bed for the night, for whoever is welcome there |
| **Asks** | wants help with something that can really be done |
| **Falls silent** | turns away and says nothing the first time; asked again, they say why |
| **Goes aside** | goes to the other side of the street, once, and then stands still |

Nobody is out of reach for it: whoever is silent answers the second time, the doctor heals everybody, the
mill gives its treats, and no step of the story asks what anybody thinks.

## Who remembers what

The first line that is true counts for each person. *Later* is the deed that wins somebody back.

| Group | Deed | What they do |
| --- | --- | --- |
| **Farm families** | The path goes through the field | The farmer falls silent. The farmhand has left |
| | *Later:* the last sheaves are carried in | The farmer opens the house |
| | Led around | The farmer comes over with a biscuit. The farmhand, who tied the cloth, falls silent |
| | *Later:* the herd was watched on its new way | The farmhand comes over and speaks low: they go there, too |
| | A lane | The farmhand greets. The farmer asks for help with the stone in the ditch |
| | The ditch runs again | The farmer comes over with a biscuit, the farmhand greets |
| | The farms worn out by battles | Both go aside |
| | Left in peace for two days after that | Both greet |
| | Water for the town | The farmer greets |
| **Those who care for the old path** | The path goes through the field | The orchard keeper comes over with seeds, and asks for help for the farmer |
| | Led around | Goes aside |
| | A lane, for which three old trees fell | Falls silent |
| | *Later:* the herd was watched after either of them | Comes over; after a lane with seeds from the oldest tree |
| | The herd was watched before any answer | Greets |
| | The farms worn out, or left in peace | Goes aside with a pail of water, or greets |
| **Brassleaf** | Water for the town | The elder comes over with a biscuit, the porter and the mill keeper greet. The child asks for help for the last tadpoles |
| | *Later:* they were carried to the ice pond | The child comes running |
| | Water for the pool | The elder goes aside, the porter asks for help with the barrel. The child greets: it heard them sing |
| | *Later:* the barrel was filled | The elder comes over with a biscuit, the porter greets |
| | Water for the pool, but the path led around | The elder greets: cross about the buckets and thankful for the bread |
| | The path goes through the field | The porter, who saw three people off, falls silent. The mill keeper asks for help with the sheaves |
| | *Later:* they were carried in | Both greet |
| **Those who look after Fernwood** | Water for the pool | The doctor greets. The milliner comes over with seeds |
| | Water for the town | The doctor asks for help for the last tadpoles. The milliner falls silent |
| | *Later:* they were carried to the ice pond | The doctor has something put aside. The milliner greets |
| | Fernwood or the pool worn out by battles | The doctor does not look up, the milliner falls silent |
| | Left in peace for two days after that | Both greet |
| | The log pushed to pieces | The milliner falls silent |
| | *Later:* its moss was laid in the shade | The milliner greets |
| | The log left where it lies, or the pool cleared | The milliner greets; after the pool the doctor does, too |

- **Never simply for or against.** Every answer to the two large questions makes one group glad and
  disappoints another, and inside the groups the child and the elder, or the farmer and the farmhand, do not
  agree. `tests/test_remembrance.gd` holds that.
- **Won back by deeds only.** Neither talking nor time nor a gift changes anything. Each of the deeds
  under *Later* can only be done after what it makes up for, so nobody can do it in advance, and the order
  need not be saved. It takes nothing back: the pool stays dry, and three people stay away.
- **Those who look after Fernwood** are the doctor, who nurses the wild ones, and the milliner, who once
  used up a whole marsh and has not forgotten it. No new person was needed.
- **Worn out** begins where a [habitat](habitats.md) grows uneasy, at eleven beaten in one day. The creatures
  have forgotten it after a night, people after two, and for three more days they are glad of the quiet.

## Work that waits

| Where | After | What |
| --- | --- | --- |
| In the stubble behind the gate | the path through the field | Carry the last sheaves to the barn |
| West of the red house | water for the pool | Fill the barrel for those who can no longer carry |
| At the edge of the dry pool | water for the town | Carry the last tadpoles to the ice pond, in a hat |
| At the broken log | the push that broke it | Lay the moss in the shade |

Each asks first, and the first answer changes nothing. It takes some time of the day and brings nothing:
no item, no EXP, no thanks at the place. People speak of it later.

## In the Field Journal

The spread *Who knows you* has the latest words of two people in each group, as they said them. Before anybody
has said something there is only a line in pencil. It does not say who is missing, and it judges nothing.

## Adding a memory

One entry in `Remembrance.MEMORIES`: `if` and `unless` name deeds of `Remembrance.holds()`, `act` is what they do,
`calls` stands over them in the world, `words` are spoken, and `page` is for the journal. Put it above whatever
it is more important than. A person who runs in a feature of their own asks
`keeps_silent(id)` and `words_for(id)` before they speak. A line has at most two rows in the box
(`tests/test_lettering.gd`).
