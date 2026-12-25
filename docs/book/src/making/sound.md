# Sound

`scripts/make_sounds.py` makes every file in `assets/sound/` from a few notes and
filtered noise, the same bytes on every run. Nothing is recorded or downloaded, and
CI compares the files with the script (`tests/test_sounds.py`), which also fails for any
other audio file in the repository. The tone is 1900:
wood, brass, reeds, water, leaves; soft and short, nothing electronic or shrill.

- **Nothing is told by sound alone.** Whatever is heard is also written or seen.
- **Calls:** `voice` in the creature's data. An evolved creature has the call of its
  first form two pitches (whole tones) lower, a third longer, and with the same call an
  octave below for a body (**Proposal**). It calls when it enters a battle, when it
  notices the player in the world, in the sanctuary, and after evolving.
- **Strikes:** `strike` in the affinity's data. Ghost and Mystic share one, as do Bug
  and Poison, and Beast and Dragon; the other eight have their own (**Proposal**).
- **Battle events:** `BattleSound.of(event, creature)`. A new kind of event needs a
  sound there or a line in `BattleSound.WITHOUT_SOUND`.
- **Places:** `src/world/features/hearing.gd` decides from the place in view and the
  facts, and hears steps, creatures and great moments, so no other feature has to know
  of it. Town and pool each have three loops of ten seconds:

| Where | Before the decision | Water to the town | Water to the pool |
| --- | --- | --- | --- |
| Town | `town`: wind, somebody hammers | `town_water`: brook and mill wheel | `town_still`: more wind, a loose shutter |
| Pool | `pool_low`: a slow drip; cleared, `pool_full` | `pool_dry`: dry reeds, cracking mud | `pool_full`: water, bubbles, croaks |

  Fernwood and the sanctuary share one, and the Hollow, the clinic and the farms
  (`farmland`: open wind, a lark) have their own. The first steps at the farms and each
  landmark there are heard as `world/landmark`, and the herd, when it is watched and when
  its way is decided, as `world/herd`. The nose that finds a track is `world/sniff`, and
  whoever goes through the bushes to Kilnvole hears `world/leaves`.
  At the ice pond the full pool is heard, planks sound like the clinic's floor, and whoever
  goes into the water is heard as `world/snag`, a little higher.
  The familiar's skills share `battle/friend`, because each of them means the same; only the
  glow has its own, and to see who was here before is that glow, a little lower. At the old
  graves it is the slow drip of the choked pool.
  One place fades out while the next fades in, for 1.5 seconds.
- **With closed eyes** (all of it **Proposal**): what the newer pieces of the world want the
  player to know has a sound of its own in `world/`. What comes or bears rises, and what goes
  or lets go sinks, so that the two are not taken for each other
  ([all of them, and what was heard before](../../../../design/verification/new-sounds/README.md)):

| What | Sounds |
| --- | --- |
| The dog | `dog_bark` when it gets up to come along; `dog_sniff` when it has its nose under something beside the player, or smells at their hand; `dog_sigh` when it lies down for the night. When it notices somebody it has its call |
| Those who once were | `spirit_comes` and `spirit_goes`, each time |
| The fen | `moss_bears` when the moss comes up, `moss_sinks` when it goes under; `stone_laid` for the seventh stone |
| Heavy things | `push_moves` for the boulder and the stone in the ditch, `tree_falls`, `log_breaks`. `push_holds` once for each push that moves nothing, after half a second: nobody helps, or it is the wrong side or the wrong moment. While both lean in time nothing is heard until it gives |
| The very old ones | in the lesson `crown_down` for "stand still" and `crown_up` for "your turn"; `old_asks` whenever one waits for a picture, `old_answers` when it has understood the answer, the year or the row. After any other picture it asks again |
| The old row | `row_comes` when they set out behind the player. When the last one falls too far behind, Drovewyrm calls |
| Gaps | `glide_carries` or `glide_drops` when the familiar jumps, in its lesson as well, and `line_holds` when the player steps on the line |

- **Rain and night** lie over the place, each as loud as the clock says (`heard_in()` in
  `hearing.gd`, all of it **Proposal**): `rain_light`, and `rain_strong` on top of it while
  it pours; `drops` from the leaves of Fernwood, the pool and the lane until the puddles
  are dry; `night_town` and `night_fernwood` with crickets, and an owl in the forest. Birds
  and people are silent meanwhile, water and a loose shutter are not. In the clinic and
  in the Hollow the rain is a fifth as loud, and the night is not heard.
- **Evening and morning** come with a short sound each, `world/evening` and
  `world/morning`. Like the places, all of this goes down behind a voice, follows the
  volume of the places, and can be replaced by a sound pack.
- **Music:** one melody in the start menu and one in the closing scene, each played once
  (**Proposal**). The world and battles have none.
- **Menus:** every button confirms, and moving between buttons is heard, without any
  code of the menu: `Sound` listens to the tree and to the focus.
- **Volume:** *Sound* in the start and pause menus opens a page for sounds, places and
  music, six steps each, and all off. With a voice in the game it has a fourth volume.
  It is kept in `user://sound.json`, apart from the save, so it holds for every game
  (**Proposal**). The choice of the full screen is kept the same way, in
  `user://screen.json`. Before the first choice the game has a window, but fills a
  screen that is hardly larger than one, such as a handheld's (**Proposal**). A browser
  always begins with the page, and one that has no full screen to give, such as Safari on
  an iPhone, gets no line for it in the menus.
- **In a browser** nothing sounds before the first key, click or touch.

```gdscript
Sound.play(&"battle/heal")          # a file in assets/sound/, by its name
Sound.play_stream(creature.voice)   # one that content names
Sound.stay_in(&"fernwood")          # the place that is heard; &"" for none
Sound.stay_among({&"fernwood": 1.0, &"rain_light": 0.4})  # several, each with its loudness
Sound.play_far(&"world/evening")    # once, as loud as the places are set
Sound.play_music(&"ending")         # &"" lets it fade
Sound.speak(&"narration/guide/pool")  # a line of Narration; &"" ends the one before
```

A new sound is a function and a line in `SOUNDS` in the script, then
`python3 scripts/make_sounds.py`.

## How much room sounds have

- **Two kinds of files.** Short sounds are `.wav`. Places and music are long, and are kept
  as `.tres`: the script packs them (QOA) into the same bytes that Godot's import makes of
  a `.wav`, a fifth of the size, or a quarter as text. The game plays the same samples
  either way. `Sound.path_of(name)` knows the ending, so code only names the sound. What is
  longer than about 2.4 seconds belongs in `PACKED`, in the script and in `Sound`.
- **The end of a loop:** Godot 4.7 plays one sample from behind it, and in a packed sound
  that is a wrong one, which clicks. So the script puts the first sample there once more.
  `tests/test_sound.gd` listens to the seam as the engine plays it. A loop therefore has to
  be among `PACKED`.
- **The limit** is 6.2 MB for all files in `assets/sound/` (`tests/test_sounds.py`). It is for
  the repository, which keeps every version of every file for ever. A short sound is about
  24 kB there, a place 65 kB.
- **The game file** holds every sound packed, so there a short sound costs about 5 kB and a
  place 49 kB, whichever file it comes from.
- **No lower rate for the places.** They have rustling up to their highest pitch. At 8000
  instead of 12000 samples a second, what lies around 8000 Hz gets 26 dB weaker as the
  engine plays it ([what was measured](../../../../design/verification/sound-room/README.md)).
- **With a new Godot,** `tests/test_sound.gd` asks the engine whether it still packs in
  this way.
- **In the memory of a browser** a sound is not packed: 0.4 MB for each second, and Godot 4.7
  keeps it until the page is closed. So `Sound` lets go of a line, a place and a piece of
  music when it is over (`BrowserSound`), and keeps only the short sounds. Whoever adds
  another player for something long has to end it with `_end()`.

## A sound pack

The game is complete with its own sounds. A pack may take their place, name by name, and
is the only thing that can speak. It is never in this repository.

- **What it is:** a folder with the names of `assets/sound/`, such as
  `calls/mossling.ogg` or `places/fernwood.mp3`, and `narration/...` for spoken lines;
  `.ogg`, `.mp3` or `.wav`. Or a `.pck` file that holds this folder as `res://sound_pack/`.
- **What it lacks** is heard as before. So is what is damaged, and a damaged line is
  silent. `list.json` in the pack has the length and fingerprint of every file, so that a
  file which was cut off is noticed.
- **Building with it:** `NOKOMON_SOUND_PACK=/a/folder scripts/build_game.sh web linux`
  puts the files into the game file as they are. A name that the game does not know, or a
  file that is no sound, stops the build.
- **Trying it:** the same variable, naming a folder or a `.pck`, works for the running
  game too. A finished desktop game also looks for `sound_pack/` and `sound_pack.pck`
  beside itself (**Proposal**).
- **In the repository** is only `scripts/sound_pack.json`: names, lengths and fingerprints
  of the pack that was chosen. It is empty, because none is chosen yet. The build says how
  many files differ from it.

```sh
godot --headless --path . --script res://scripts/sound_pack.gd -- list /a/folder
godot --headless --path . --script res://scripts/sound_pack.gd -- lines docs/book/src/making/narration.md
```

## The voice of the story

One storyteller speaks lines that are on the screen anyway: the opening, the guide's
hints, the first sight of the pool, the dark Hollow, the roots and the guardian, the
sluice and the closing scene. `Narration` names them and takes the words from where the
game shows them; [What a voice may speak](narration.md) lists them for whoever records them.
Beside the main story they tell of places, creatures and battles, see
[below](#beside-the-main-story).

- **Silent** stay lines with the name that the player gave the familiar, and what people
  say, such as Corin at the sluice (**Proposal**).
- Moving on ends the voice. In the world, where the guide's hint is spoken while the
  player walks, the interact key, button or hand does when nothing else wants it.
- A new line ends the one before, recorded or not. So does whatever covers the hint, like
  the pause menu, and the window losing the focus. No line is spoken twice in a row.
  What is told beside the main story keeps out of its way, as said below.
- A line begins a quarter of a second after its words, so whoever taps on quickly hears no
  scraps. One that is cut short fades for a tenth of a second first, because a browser ends
  a sound within one sample, which clicks. Two lines never sound at once (**Proposal**).
- Behind another tab, or on a locked phone, a browser stops the game but not its sounds. So
  the page tells `Sound` when it is hidden, and all of it is silent until the player is back.
- A hint stays on the screen for as long as it is spoken.
- Places and music go down to a third meanwhile, and calls, steps and all other sounds to
  half, because a call is as loud as the voice (**Proposal**).

### Beside the main story

All of this is **Proposal**. `Narration.BESIDE` names the words that a feature shows
anyway; `Telling` has the few that were missing, and `first_sight` in the data of a creature
is its line.

- **It gives way.** While a line of the main story is spoken, nothing beside it begins: it is
  only read. The other way round the story ends it. A talk whose first line is told beside
  the story lets the hint go on, and whoever moves on hears the next line.
- **Never twice in a row at one place.** Whoever looks at the same thing again only reads,
  until something else was told in between. `Narration.place_of()` says what one place is: all
  lines with the same first part of the name.
- **Nothing waits for it.** Words in a battle stand for as long as they take to read, and one
  can choose while the voice goes on. Words over the world and at the top stay until the
  voice has ended.
- **Without a pack** only the new words on the screen are new. The volume of the voice is for
  all of it.
- **A game from before** knows its places, its creatures and its first battle already, so it
  is not told of them all at once.

Everything that is told by nobody in the world, and what becomes of it. "In part" means that
the lines with a name that the player gave stay silent:

| Where | Words | Spoken | Why |
| --- | --- | --- | --- |
| Opening, sluice, closing scene, the guide's hints | the main story | yes | As before |
| Fernwood, clinic, sanctuary, the Hollow with a light | one new line each, the first time | yes | The first time at a place |
| Farms | the first look at them | yes, in part | As before |
| Icehouse, ice pond, old graves, den, hiding place of Kilnvole | the first look inside | yes | The first time at a place |
| Pool | the first look, and how the newt comes along | yes, in part | A friendship begins. The words about brush, log and stump are only read: the hands are busy |
| Mill, old path, split oak, ring of mushrooms | the first look | yes, in part | Landmarks. What is seen on a later visit, and what a decision has changed there, is only read |
| Small carved stones by the way | what is cut into them | no | One passes them often, and no story hangs on them |
| Signposts, boards, letters, labels | what is written there | no | Somebody in the world wrote it |
| Things that Milliner can use | where they are found | yes | Each is found once |
| Glow, digging, tracks, swimming, pushing, gliding, spirits, listening | the end of the lesson | yes, in part | The familiar learns something. For glow, swimming, spirits and listening the last line is new, because all others have its name |
| The same lessons | "keep still", "once more", what went wrong | no | They come many times, and in the middle of something |
| Ice pond | the stone, the ferry | yes | Moments. The hollows in the bank are only read |
| Old graves and fen | the stones, the seventh, the one who leads, the other side, the last stone | yes, in part | Moments. The edge of the fen, and what a decision adds to the last stone, are only read |
| Heavy things: boulder, dead tree, stone in the ditch | what they are, and how they give way | yes, in part | Moments. The steps between two pushes are only read |
| The log with the small Mosslings | what it is, and how it breaks | yes | It can be decided once |
| The snail at the slag heap | the heap, and how it comes along | yes | A moment. Its waters are only read, because they change from day to day |
| The dog in the town | how it is fetched, or stays | yes, in part | A moment. What it does by day, asleep or in the evening is only read |
| Four stones and the old row | what they are, and that all have gone past | yes, in part | A moment. Most of it depends on who walks where |
| The guardian | how it calms down | yes | Its meeting is in the main story |
| The end of a track | that it ends, was washed away, or was too old | yes | What was followed is over |
| Words over the world on the way | "It lifts its nose", counting, creeping | no | They are gone in two seconds, and a voice would lag behind |
| Hay at the farms | dusk | yes | A moment. The rest is a question |
| After a decision | the first evening and the first morning, new | yes | One hears what it has changed. Whoever sleeps through the evening is told of the morning only |
| Creatures | one new line for each species, at the first sight close by | yes | Once in a game |
| Battle | Corin begins, the guardian begins, the first wild one, the first friend who can go on no longer; new | yes | Never for a single blow |
| Battle | what happens in it | no | It has its own sounds, and goes too fast |
| Field Journal, party, satchel | notes, numbers | no | They are read in one's own time |
| "New in your Field Journal", "It is saved", new friends, EXP | messages | no | They tell of the game and not of the valley |
| People, and what the familiar feels | what they say | no | People keep their own words |

`tools/sound/` asks a service for samples to compare with these sounds. It is run by
hand, and nothing that it made is in the repository. `tools/sound/new_pieces.json` is a plan
for it: the sounds of the newer pieces, each with its name, its length in the game and one
sentence of what is heard. A pack replaces them by these names, like all others. When a line gets other words, its
recording in a pack still says the old ones and has to be made again.
