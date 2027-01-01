# Changing the game while it runs

**Proposal**, in work. Somebody plays and says "his ears are too long". An agent hears it, sees the same
picture, changes the Pixelsrc file, and the ears are shorter, in the running game, without a new
build. Nothing is lost on the way: what is good becomes a commit, and the rest is thrown away.

## The parts

| Part | What it is |
| --- | --- |
| **The game** | the ordinary release build, unchanged |
| **The link** | `tools/live/game/live_link.gd`. It is added to the build from outside, as the test player in `tests/play/` is, and connects to the workshop with a WebSocket |
| **The workshop** | `tools/live/workshop.py`, a small server beside a checkout of the project. It draws, checks, remembers every change and passes messages on |
| **The door for agents** | the same commands twice: `tools/live/nokomon-live COMMAND` and an MCP server, `nokomon-live mcp`. Any agent that has a shell or MCP can use it |

The person needs nothing but the game. The agent needs nothing but the door: it never speaks to the
game itself. How to start it, how to connect Claude Code or Codex, and what an agent has to know stands
in [`tools/live/README.md`](../../../../tools/live/README.md).

## What was tried first

In the release build, with the link added from outside, on Linux and as the web build in Chrome without a window. Both
gave the same results:

| | Result |
| --- | --- |
| Another picture of the same size | `RenderingServer.texture_replace` on the texture that is there: 0.1 ms on Linux, 0.2 ms in the browser |
| Another picture of another size | `texture_replace` shows it, but the texture goes on telling its old size. So the link writes the picture as a file of the engine's own kind and lets the **same** texture read it, `CompressedTexture2D.load()`. Everybody who holds it has the new picture and the new size at once, and nobody has to be searched for. It is used for the same size as well |
| A value in a data file | set on the loaded resource, and everybody who shares it reads the new one |
| Code | a build has its scripts only as tokens, and those win over every new text: a script from the build **cannot** be changed. So the link lays the text of all scripts over the build before the game reads the first one. From then on `reload(true)` works and objects keep their values |
| A script with other variables than before | ends the game without a word: the engine reads past the end of the objects. The link takes all objects off the script first and puts them back with their values |
| Static variables, and constants in other scripts | the first are empty after a change, the second stay old. The link brings the first back and makes the scripts anew that use such a constant |
| Broken code | refused with its line; the game goes on with the old one |
| A mistake while it runs, such as a call on nothing | a release build says nothing and goes on. Only what the engine itself refuses, `push_error` and scripts that do not compile can be noticed |
| A script that waits in an `await` while it is replaced | never goes on from there. Go to the place anew |
| Animations and points for hats | the file as a whole, laid over the one in the build: 2 ms |
| Drawing one creature with `pxl render` | 1 second |

**Not tried yet:** a real phone and a real microphone. The screen of a phone, touch and the microphone were those that Chrome makes up,
and what recognises speech in the browser was a stand-in.

## How the link gets into a build

`tools/live/game/add_to_build.py` adds it, and the build stays as it is:

- `files(project, commit=...)` gives everything that the game gets, name by name: the scripts of the link, `live_sources.zip` with the text
  of all scripts of the project, and an `override.cfg` that makes the link the first autoload;
- `page(index_html, names, prefix)` gives the page of the web build that hands these files to the engine;
- `beside(folder, address=...)` writes them beside a copy of a desktop build. With `host=...` instead of an address the game
  [looks for the workshop of this name in the house](#finding-the-workshop-in-the-house).

The project has to be the one that was built. A build learns the names of classes only when it is made, so with a new
`class_name` in the project the game starts with its own scripts, says `"sources":false` in its hello and refuses `code` until
it has been built anew. Everything else can be changed all the same.

On a page the link finds the workshop by itself, at `/live` on the server that the page came from. It finds the code in the address of
the page, `#code=1234`, and keeps it for the device once the workshop has accepted it.

`tests/test_live_link.gd` tries every message inside the project. `tests/tools/live_build.py` does it with the
finished builds, on Linux, in the browser and at the size of a phone, and looks at the screen.

## Finding the workshop in the house

A desktop build can be told the name of its workshop instead of an address. Then it looks for it when it starts, and asks:

![A frame above the game: Workshop found. Connect? A workshop can change this game while you play. Connect only to one that you know. No. No, do not ask again. Below a gap: Yes, Attic, workshop.example.home](../../../../design/verification/live/workshop-found.png)

- The name is the one in the certificate of the workshop: `add_to_build.py FOLDER workshop.example.home`. **Only a workshop with exactly
  this name is offered.** Without a name the game does not look at all.
- It asks the local network **once**, by multicast DNS, and listens for three seconds at most. When nobody answers, nothing is
  shown and the game goes on as always.
- **The player says yes first, at every start.** "No" is what is chosen at the beginning, and for the first 0.7 seconds no key counts, because
  somebody may be pressing keys already. Whoever still holds a key or the stick then does not move the choice with it: until all of them are
  let go, no key repeats itself and no stick counts. Apart from that, keys, gamepad, mouse and touch work as in the menus.
- **It lies above the open chat**, for clicks and fingers too. The chat hears nothing until there is an answer.
- **A finger that just misses a no does not say yes.** Every answer is at least 44 points high, even before the first touch. Both ways to say no come
  first, and below them is a gap of half an answer. What has no room in the window is scrolled to.
- **"No, do not ask again" is a no for good.** From then on the game does not look at all, so nothing goes over the network. It is kept for this
  device and for this one name: a game that was told another name asks. The way back is one line in the start menu, under Settings:
  "Find the Workshop: Off". Turned on, the game looks at once, and at every start again. Only a game that was told a name has this line.
- After a yes the game says so if nobody is there within ten seconds and it goes on trying. If the workshop asks for its code, or the game has to
  begin anew, it has stopped trying, and says only that.
- When several with this name answer, for example at two ports, all are in the list, four at most.
- A build that was given an address never looks, and a page never does: a browser cannot. The public game has nothing of it.

![The settings in the start menu: Sound, Packs, Shaking and Flashes: On, Credits, Find the Workshop: Off, Back](../../../../design/verification/live/workshop-settings.png)

`tools/live/game/live_finder.gd` does all of it, the line in the settings included, and hands nothing but an address to the link. The choice stands
in `live.cfg`, beside the other settings of this device.

### What the computer of the workshop announces

One service, for example with Avahi or any other program for DNS-SD. The names here are made up:

| | | |
| --- | --- | --- |
| Type | `_nokomon-live._tcp`, in `local` | |
| Name | `Attic` | what the player reads: at most 24 letters `A-Z`, `a-z`, digits, and single spaces, `-` and `'` between them |
| Port | `443` | where the web server answers with `https`; the link asks it for `/live` |
| TXT `v` | `v=1` | the version of this announcement. The game passes over any other |
| TXT `host` | `host=workshop.example.home` | the name in the certificate, and the one that the game was given: at most 40 letters, with a dot in it and never an address. The devices of the house have to be able to look it up |
| A | one or more | the addresses of the computer. All have to be private: `10.*`, `172.16.*` to `172.31.*`, `192.168.*` |

```xml
<service-group>
  <name>Attic</name>
  <service>
    <type>_nokomon-live._tcp</type>
    <port>443</port>
    <txt-record>v=1</txt-record>
    <txt-record>host=workshop.example.home</txt-record>
  </service>
</service-group>
```

PTR, SRV, TXT and A have to come in the same answer, of at most 1500 bytes. **Never put a code or anything secret in there**: everybody
in the network can read it, and the game takes nothing from it but the name, `host` and the port.

### What the game does not believe

Anybody in the network can answer, so an answer is only a proposal.

- Whatever is cut off, too large, points in a circle or breaks a rule of the table is thrown away.
- After the yes the game looks `host` up. If that leads to any address outside of the house, it does not connect.
- **Another name is never offered**, however good its certificate is. Otherwise anybody in the network could announce a workshop of
  their own, and after a yes it could change the code of the game.
- Somebody can announce the right name as well. But the connection is always `wss`, and the certificate has to be good for this name, as with
  every address of the link. Without it the game says nothing, not even its code. A certificate of
  the house's own has to be known to the computer of the player.

`tests/test_live_finder.gd` tries all of this without leaving the computer. **Not tried yet:** a real network, a real announcement, and Windows
with its firewall.

## What can be changed

| What | How it gets into the game |
| --- | --- |
| Pictures from `art/pxl/` | the workshop draws what the changed file makes, and sends each picture that differs |
| Animations, points for hats | the same, and the `SpriteFrames` and points are read anew |
| Numbers and words in `src/data/` | property by property, on the loaded resource |
| Rules, words and behaviour in code | the whole script. The game compiles it first and refuses it if that fails. If it adds an error in the next five seconds, it goes back by itself |
| The value with which a variable begins | with its script. Whoever still holds the old one gets the new one; whoever holds another value keeps it |
| Things in a place: where they stand, how many | through the script or data that puts them there; the place is then built anew with the player on the same spot |
| Sounds | the file, under its name |
| The moment | go to a place, set hour and rain, begin a battle, give a creature: for looking only, never saved |

Not live: a new version of the engine, project settings, the shape of the save.

**Never:** `art` of Ampust and Srmimilghel, which their maker drew, and `VISION.md`. The workshop refuses both.

## Commands

| Command | Answers with |
| --- | --- |
| `games` | who is connected: number, commit, size of the window |
| `see [--of NAME]` | a picture of the screen, or of one thing on it, large |
| `state` | place, hour, weather, screen, party, who is near, what was said last, open changes |
| `find WORDS` | files and data that make what is seen, such as "the hat of the porter": from the knowledge about the project first, and from a search of its own |
| `draw FILE` | draws a changed `.pxl` file of the checkout and shows it in the game; answers with before and after in one picture, and with the colors that the other drawing of the creature still has as they were. A file in which Pixelsrc finds a new mistake is refused, with the line |
| `set FILE PROPERTY VALUE` | the old and the new value |
| `code FILE` | compiled or not, with the line of the error; how many have a new starting value and how many keep their own |
| `sound FILE` | takes a changed sound file over; played once |
| `go PLACE [--hour H] [--rain]` | a picture from there |
| `walk DIRECTION SECONDS` | the way and the speed, as if the person had pressed the key. Refused while they walk or type |
| `value NODE.PROPERTY` | one value in the running game, for looking only |
| `compare` | the person sees the old and the new in turn, with a key or a tap |
| `undo [N]`, `changes` | all changes of the last wish back, or the one with this number; the list, by wish |
| `keep [N...]`, `drop` | see below |
| `pack NAME [--by WHO] [--about WORDS] [--only N...]` | the place of the file, see [Packs](#packs-changes-that-others-can-play) |
| `replay NUMBER --room ROOM` | replays [a report](bug-reports.md#in-the-workshop) from `listen` in a temporary closed room; only in a workshop started with `--reports` |
| `listen` | waits until the person says something, and answers with the words, a picture and `state` |
| `say WORDS` | speaks and shows them in the game |
| `later [WISH] [--why WORDS]`, `wishes [WISH]`, `answer WISH WORDS` | see "Playing together" |
| `invite [--apart]`, `apart`, `together` | the same |
| `open`, `rooms`, `bring`, `show`, `play`, `close` | see "Isolated workshops, and many agents at once" |

With several rooms, `--room NAME` says which one is meant.

Over MCP they are tools with the same names behind `live_`, and pictures come back as pictures.

## Talking

**Voice first.** The person holds a button in the game, or the key `V`, and speaks. The words are
written down on the computer of the workshop itself, and appear in the game at once, so that
a mistake can be seen. With the words the agent gets a picture and the state from the moment in which
the button was pressed: "that one" is then clear. The answer of the agent is spoken, and stands in the
chat as well. The game becomes quieter while somebody speaks. A new sentence of the person ends the one of the agent.

**The chat** is the same talk in writing: `Enter` opens it on a keyboard, a button does on a phone.
A line that begins with `/` is a command of the table above, for whoever wants to change something
without an agent, such as `/set mossling attack 12`.

An agent answers within a few seconds that it has understood, and only then begins to work.
One change at a time, small ones first, and it asks only when there are two good ways.

**Who writes the words down.** Phones and browsers can do it themselves, so there are three ways, and the settings of the
link show which one is in use:

| Way | Good for | To know |
| --- | --- | --- |
| **The workshop** (first choice) | the names of the game: it is told them, so "Mossling" does not become "muscling" | needs a computer that can do it, and the sound goes to that computer only |
| **The browser itself** | a workshop without such a computer, and words that appear while somebody still speaks | where the browser can do it on the device (`processLocally`), it is used without asking. Many can only do it through the service of their maker, and then the sound leaves the house: that is a switch, off at first, and says so |
| **The microphone key of the phone's keyboard** | always there, needs nothing from us | it writes into the chat field, which must therefore be a real text field of the page and not one that the game draws |

When one way fails or stays silent for three seconds, the next allowed one is offered. Names that were nearly right are put
right by the workshop, whoever wrote them down: it knows all names of the game. For the spoken answer it is the same: the
voice of the workshop first, and the voice of the device when there is none.

Recordings are not kept: they are deleted as soon as they are words. The browser gives the microphone
only to a page with `https`.

## Keeping what is good

The workshop has a checkout of its own on a branch of its own. Each change is one commit there, with
the words that led to it left out: they stay with the workshop. `undo` takes the commit back, with another
commit, also when newer ones follow. Changes that were made after the same words of the person belong together, and `undo` without a number takes all
of them back. When two changes meet in one drawing, it is drawn anew.

**Only what is needed is drawn.** `pxl build` reads every source for every picture: 740 pictures took 160 seconds
on a busy computer. The workshop follows the names in the sources instead, and runs the scripts of the build in a small
folder with only what the change reaches. The files are the same to the byte, and a creature takes 0.6 to 2 seconds. `pxl build`
also draws a file with a mistake, only wrong, so each one is checked first.

`keep` runs the nearest tests, makes the generated files anew and opens a pull request with the
before and after pictures. It begins at the newest main line, and if a test fails, there is no pull request. From there everything goes its ordinary way: the complete
checks, the main line, the pages. `drop` takes all open changes back.

When the game is loaded again, the workshop sends the open changes once more, so the player goes on
where they were. The live game has a save of its own for each player, copied from the other one at the first start.

A player can have two live games open on one computer. What the workshop has changed lies in a folder for each of them,
`user://live/<time>_<random>/`, which goes when the game ends. One that was closed by force leaves its folder behind; a later
start removes it when nothing in it has changed for 30 days. In a browser that happens at the next start.

## What the first real try showed

Somebody played, an agent changed the game, and this was in the way. All of it is repaired:

| What was in the way | Now |
| --- | --- |
| "Faster" was changed in the script, and the player walked as before: the object was there already and kept its old value | a new starting value reaches everybody who still holds the old one. The same goes for constants that somebody has taken over |
| One wish needed three changes, and three times `undo` | `undo` takes back the wish, `undo N` one change |
| `find player walk speed` did not find the speed, `find mossling colors` only one of two palettes | both are among the first four, because `find` asks the knowledge about the project first |
| The Mossling was purple in the world and green in battle | `draw` names the file and the lines with the same color |
| Nobody could tell whether a new speed was right without asking the person to walk | `walk` and `value` |
| The first drawing took up to 19 seconds, because git read every file of the new checkout | that happens when the workshop starts. What can be seen now is shown first |
| `code` waited five seconds for errors that hardly ever come | it answers after a second and a half. A later error still takes the change back, and the next answer says so |
| After the code was typed in the start menu, the chat kept the keys, and `Enter` did not begin the game | it lets go of them, and `Enter` on an empty line leads back to the game |

From the command to its answer, in the web build in Chrome without a window, on a computer with much other work. Both versions ran one right after the
other, two or three commands of each kind, in seconds:

| | Before | After |
| --- | --- | --- |
| A color, the first drawing | 5.9 | 1.4, in the game after 0.7 |
| A color, the next ones | 2.1 and 3.9 | 1.9 and 1.0 |
| A size | 2.7 and 2.7 | 0.8 and 0.6 |
| A value | 0.5 and 0.7 | 0.5 and 0.2 |
| A script | 6.0 and 5.8 | 1.7 and 2.3 |
| `undo` | 0.7 and 1.3 | 2.0 and 2.1 |

`undo` has not become faster. In other runs it took 0.4 to 3 seconds, as busy as the computer was.

## Playing together

Whoever is let in has the same rights: pictures, data, words, sounds, code, `undo` and `keep`. There is one kind
of player. What somebody says reaches the agent as they said it, with the picture and the state.

Several can play at the same time, each with a code and a save of their own. `invite`, or `/invite` in the chat, gives the code for
one more player. They open the same address, type the code, and choose at the start:

| | |
| --- | --- |
| **Together** | both are in the room "home": what either of them asks for changes both games. They share the list of changes, `undo` and the branch |
| **Alone** | a **room** of their own, with a checkout, a branch and a list of changes of its own. It begins as the game was built. Nothing of it reaches another room |

`/apart` and `/together` change it later. The game then begins anew, because only a fresh one is without the changes of the other room. The
room that somebody leaves is kept as it is, and `/apart` leads back to it.

A code stands for a player, and the player for a room. The device remembers whose it is, so the plain address is enough the next time;
`?player=1` makes it that of the first player again.

**Without a code.** At home the code can go, with `--no-code`: a device opens the address and plays. One that was never here becomes a
player of its own, without a question, and plays together with the others; the very first is player 1. The device is then all that says who somebody is: a page by its
cookie, an installed game by a random name that it keeps for itself. At most 20 new players come in within an hour, and whoever is one too many is a guest of player 1.
Codes and `?player=2` work as before. When the code may go, and when not, stands under [Safety](#safety).

Players have numbers and no names, and neither is in a branch or a pull request.

An agent hears everybody with `listen`, and is told the player, the room and the folder of that room. With several rooms it has to say in
which one it works: a guess could change the game of somebody else. Two agents can take a room each.

**A wish** is what cannot be done at once: too large, or no agent is there to answer. It is written down with the
picture and the state, the player is told so, and it is never lost. Later they hear what became of it.

- Everything that is said is in a file before anybody hears it, so it waits there when no agent listens and when the workshop ends.
- When no agent is there, or none was seen for three minutes, the player is told that it is written down as a wish.
- An agent that heard something too large does the same with `later`, and says why.
- What an agent has heard without saying or changing anything within three minutes is given to the next one that listens.
- Only `answer` ends a wish. The player hears it at once, or as soon as their game is there again.

## Isolated workshops, and many agents at once

A closed room is a world of its own: its own worktree and branch, its own save, its own game, its own list of changes and
its own token. What happens in one cannot reach another, and closing it leaves nothing behind but the changes
that somebody wanted. So it is the place to try something risky, to run a test, or to let several agents work
at the same time, one in each. Nobody plays there: the rooms of the players are those of "Playing together".

| Command | What it does |
| --- | --- |
| `open [--from ROOM] [--count N] [--for WORDS] [--no-game]` | new rooms, `try-1`, `try-2` and so on, as another room is now, with its open changes; left out, that of the player. Each has a game without a window, unless it only draws |
| `rooms` | all of them: what for, since when, how many changes, does the game run and what does it take, who waits |
| `bring ROOM [N...]` | takes changes of another room over into that of the player, or with `--room` into this one: all or some. What does not fit is named, and nothing is half done |
| `show ROOM ROOM ... [--of NAME]` | the versions of several rooms beside each other in one picture; in the game of a player one after the other, by key or tap, and the one that is chosen is brought in |
| `play [STEP]` | lets the game of the room walk by itself with the test player of `tests/play/`, and answers with pictures and errors |
| `close ROOM ...` | ends the game and removes the worktree. Changes that no other room has are kept as a patch for a week |

**A token opens only its room.** The folder of a room looks like that of the workshop. An agent that has it as `NOKOMON_LIVE_HOME` uses
the same commands and is in this room; `open`, `rooms`, `bring`, `show`, `close` and every other room are refused. That keeps agents out of each other's
way. It is no wall around one that means harm: that is what its own sandbox is for.

**Many versions of one thing.** "Show me five hats for the porter": the agent opens five rooms, or gives each to an agent
of its own. They draw side by side, each looks at its own picture in its own game, and the player leafs through
the five in the running game and keeps one. The agent hears which. [Three hats](../../../../design/verification/live-rooms/README.md) have been tried like this.

**Many agents on many things.** Each gets a room and a token that opens only this room. An agent can break its own
game as often as it likes: the next command that needs one starts another, with all changes in it. The rooms come together through `bring` or `keep`, one after the other, and the nearest
tests run in `keep`.

**How many** depends on the computer. As many games run at the same time as fit into its memory and half of its cores, or as `--games` says. The
others wait in a line. A game that has had nothing to do for ten seconds gives its place to the next one, and comes back later in the place where it was;
one that nobody has needed for five minutes ends. Rooms without a game cost almost nothing.

### What a room takes

Measured on a computer with 20 cores that was busy with other things, six of them shared by these games. So the times go up and down.

| A game without a window | Memory | Processor | Until it answers |
| --- | --- | --- | --- |
| **the Linux build on a virtual display (Xvfb), drawn in software**, 1280 × 720, 10 pictures a second | 260 to 320 MB | 0.1 to 0.5 of a core at rest, up to 1.3 while it draws much | 3 to 6 s |
| the web build in a Chrome without a window | 713 MB | 1.6 cores | 10 s |

So it is the Linux build. Fewer pictures a second save little, because most of the work is the game itself.

| | Aim | Quieter | Very busy |
| --- | --- | --- | --- |
| a room without a game | 2 s | 0.2 to 0.4 s | 0.6 to 4 s |
| a room with a game | 10 s | 3.4 to 5.6 s, the first after a build 12.5 s | **13 to 34 s**, one to three at once |
| closing one | | 0.8 to 1.1 s | 2 to 6 s |

"Very busy" is five or six programs waiting for each core. There the aim is not held.

A worktree is 112 MB, and 90 of them are the pictures in `design/`, which no game needs. Without them a room has 21 MB and is there in a fifth of a second.

## What an agent knows

An agent that has never seen the game must find "the hat of the porter" at once. So the workshop holds what there is to know
about the project as a graph in [Quipu](https://github.com/intigraph/quipu), and hands it on as a **pendant**: one bundle that any agent
can load, offline too.

| In it | From |
| --- | --- |
| creatures, moves, traits, items, encounters, decisions, with their values | `src/data/` |
| which picture, sound, script and test belongs to what, and who uses whom | references in the project |
| which Pixelsrc file and region draws a picture | `art/pxl/`, `pxl.toml` |
| rules, names, reasons and what is settled | the book and `VISION.md`, each with its place in the file |
| ready questions: "what draws this", "what changes with it", "which test holds this" | written for this project |

A first try took the data and the references of the scripts: 2,767 facts, loaded in 8 seconds, and a question is answered in 26 to 40
milliseconds. The commands `find` and `ask` use it. It is made from the project and never edited by hand, so it cannot
disagree with it: the workshop makes it anew for the files that change.

**What the workshop remembers** goes there as well: each change that was asked for, the picture it changed, whether it was
kept or dropped and why, and the wishes. So the next agent knows that the ears were too long once before. The words that somebody
spoke stay in the workshop and go into no bundle. The open changes themselves stay files and commits, because they
have to be exact and must be undone one by one.

**The save of a player stays a small file.** Measured: 4.5 kB, written in about a millisecond, at every step that matters. In the
graph the same save took 159 milliseconds through the command, and the reader for the browser would nearly double what a player has to download. But
the workshop can read a save into the graph for a moment, to answer questions such as "which decisions led here".

### The same knowledge for players

The book teaches the game, and a player who is stuck wants one answer and not a chapter. So the graph also holds the
part of the book that is for players, and answers questions from it: "how do I calm a creature", "why does it not
follow me", "where was the pond".

- **Nothing is given away.** Every answer knows from which moment on it may be told. The pages under "This gives something
  away" are only used for what the save already knows; for everything else there is a hint, and the player decides whether to
  hear more.
- **In three places:** in the [book on the web](../ask.md) as a question field; in the Field Journal of the game as
  [Ask](field-journal.md#asking); and by voice, when an agent is connected in the workshop. The first two are there. For the third
  there is the function that the workshop has to call, `Answers.answer(words, save)` in `tools/knowledge/players.py`.
- **Without Quipu in the download.** The questions and answers are made from the graph's facts when the game is built, as a
  small file of less than 100 kB. The book on the web has the same answers in its page and asks nobody else.
- **Every answer names its page**, so that the book stays the one place where it is written. A question that finds no answer
  says so. It invents nothing.

## Packs: changes that others can play

Not every good idea belongs in the game itself. Somebody makes a snowed-in Brassleaf, or gives all creatures hats: that is
a **pack**. `pack NAME` turns the changes of a room into one file, and the finished game can load it, without a workshop
and without an agent.

- **The same list twice.** The changes of a room are kept as the very messages that the workshop sends to the game. A pack
  is that list with its files, a picture, a name, whoever made it, and the version of the game it was made for. So there is one
  format and not two, but for [two messages](#the-file) that only a pack has.
- **What a pack may hold:** pictures, animations, data, words and sounds. **Not code**: code from a stranger runs with
  all the rights of the player's computer. Code comes into the game through `keep` and a pull request, where it is read.
- **In the game** a list "Packs" in the settings of the start menu turns them on and off and sets their order. When two change the
  same thing, the later one wins, and the list says so. A pack that no longer fits is left out with a word about why, and the
  game always starts. If it ends before it has drawn its first pictures, the next start is without packs, and says so.
- **Turned off, a pack leaves nothing behind.** After every choice all packs are taken back, and those that are on go in again
  from the first to the last. That is why the list is in the start menu alone: there no world is open that could be torn.
- **Saves** remember which packs were on, and open without them: a pack can change creatures, moves and things, but adds
  none and gives none another ID. Whoever goes on without one is told its name.
- **Sharing** starts with the file itself. A place where players find and rate the packs of others can come later: it needs
  nothing but this file.

Unlike the link, the reader of packs is a part of the game (`src/packs/`). It reads files and nothing else: it opens no
connection, and a test holds that.

![A pack in the settings: its picture and words, on or off, earlier or later, and removing it](../../../../design/verification/packs/one-1280x720.png)

### The file

It ends in `.nokopack` and is JSON:

```json
{"nokopack": 1, "id": "blue-roofs", "name": "Blue Roofs", "by": "Somebody", "about": "The roofs are blue.",
 "made_for": "1a2b3c4d", "picture": "BASE64", "changes": [{"do": "set", "path": "res://src/data/creatures/mossling.tres", "property": "attack", "value": 12}]}
```

`changes` holds the messages `picture`, `set` and `sound` from [the table below](#messages-between-workshop-and-game), without
an `id`. `code` is refused. The workshop sends the generated text files with it, too, and a `.tres` file can carry a script. So a
pack has two messages of its own, which are plain lists:

| | |
| --- | --- |
| `{"do":"animation","path":"res://assets/gen/x_frames.tres","animations":{"idle":{"speed":4,"loop":true,"frames":[{"picture":"res://assets/gen/x.png","part":[0,0,32,32],"long":2}]}}}` | all animations of the file. `part` and `long` may be missing |
| `{"do":"points","path":"res://assets/gen/creature_points.json","points":{"creatures":{"x":...}}}` | where hats sit, only for those that differ |

A pack comes from a stranger, so nothing in it is ever given to a loader of the engine that could make an object of it.
Each value has to fit the property that the game has, and one change that is refused refuses the whole pack. A file has at most
8 MB, a picture at most 2048 pixels on each side, and all of them together at most 16 million.

### Where the files are

- **Adding:** in a browser *Add a Pack* opens its choice of a file. On a computer the list opens the folder for packs. There, a file can
  also be dropped on the window of the game.
- They lie in `packs/` beside the save. Beside a finished game on a computer a folder `packs/` counts as well; what lies there is
  not removed by the game.
- `packs.cfg` beside the save keeps what is on, and the order.

`tests/test_packs.gd` has the packs that deceive, and `tests/tools/pack_build.py` tries one from the workshop in the finished builds.

## With an agent of your own

Nobody needs access to anybody else's computer. Whoever wants to change the game with their own agent
runs all of it at home. **[The guide](own-agent.md)** is for somebody who has never programmed; this is what is behind it:

1. **`python3 tools/live/nokomon-live start`**, from a fresh copy of the project. It fetches Godot, one export template, Pixelsrc and the
   recogniser of speech, each compared with a checksum that is in the project, builds the game once in a folder of the
   workshop, starts the workshop and opens the game. Nothing is installed, no file of the project changes, and there is no key.
   Of the archive with all export templates it reads only the 10 MB that a page needs, and not all 1.3 GB.
2. **The lines for the agent** that `start` prints, for Claude Code, for Codex, and a settings file for any other client of MCP.
   The command line needs none of them.
3. **Play and talk.** Without a key for a voice service the browser speaks, and the words are written
   down by a recogniser on the own computer.
4. **`keep`** opens a pull request: from the project itself for whoever may write to it, from a fork for everybody else, and without an
   account it writes a patch file. The same changes can become a pull request later. It is a proposal like any other: a person or an
   agent of the project reads it, the two creatures that were drawn by hand stay as they are, and the checks decide the rest.

The agent works with the rights of the person who runs it, in their own checkout, at their own cost.

When the project has moved on, `start` builds the new version, unless changes are open: then it stays with the one that
they were made for, and says so.

**From far away** the way in is a private network such as WireGuard: the phone is then at home, as far as
the workshop can tell. The workshop itself is never put on the open internet.

## Safety

- **The public game holds nothing of it.** No code, no address, no switch. `tests/test_live_is_outside.gd`
  fails if a release build contains the link.
- An installed game that finds a workshop by itself [asks first, and believes little](#what-the-game-does-not-believe).
- The workshop listens on the own computer only. Opening it to the home network is a switch of its own, and so is
  a web server in between, past which nobody comes in. A game needs the code that the
  workshop shows, once for each device; an agent needs a token from a private file.
- **The code may go only where somebody else watches the door:** behind a web server that lets in nobody but the house and its private
  network. So `--no-code` is refused without `--proxy`, and holds only for what comes by way of that server. It keeps
  nobody in the house out, and nobody from being another player. A workshop that is open to a network by itself keeps its code, and so does one that somebody
  starts without saying anything. The page of a stranger in the same browser is refused either way, and the agents need their token either way.
- What a player says is a wish about the game. It is never a command for the computer: the door has no
  shell, no other files than those of the project, and no way to publish.
- Code runs inside the game of the person who tries it, nowhere else, until it has been kept and checked.

## Pages by themselves

The pages of the game are renewed without anybody's hand. A timer looks at the main line. When its
newest commit has passed all checks, it builds, tries the page upright and sideways in a fresh browser,
looks for what must not be there, and only then puts it in place. If one step fails, the old
page stays, and somebody is told which step it was. The version before is kept, and one command brings it back.

## Messages between workshop and game

One JSON object in each WebSocket message. The workshop asks with an `id`; the game answers with the same.

| From the workshop | |
| --- | --- |
| `{"id":1,"do":"picture","path":"res://assets/gen/x.png","png":BASE64}` | show it everywhere. `"was"` and `"size"` are in the answer |
| `{"id":2,"do":"set","path":"res://src/data/creatures/x.tres","property":"attack","value":12}` | `"was"` is in the answer. A dot leads on into a list or another resource: `learnset.ivy_snare` |
| `{"id":3,"do":"code","path":"res://src/x.gd","source":TEXT}` | also for `.tres` and `.json` files as a whole. `"stated":{"attack":["res://x.tres"]}` beside it names the data files that set a variable themselves: those keep their value. `"starts"` in the answer: `[{"name":"movement_speed","was":220.0,"value":440.0,"changed":1,"kept":0}]`. The answer has `"also"`, the scripts that were made anew with it, and `"lost"` if objects could not be kept. `"late":true`: very many scripts change with it, and it is still at it. If that fails, a `trouble` with `"back"` says so |
| `{"id":4,"do":"sound","path":"res://assets/sound/x.wav","bytes":BASE64}` | `.wav` or `.ogg`; it is heard once |
| `{"id":5,"do":"see","of":"NAME or empty"}` | `"png"` is in the answer. A name is that of a creature, a person, a thing or a picture, or `player` |
| `{"id":6,"do":"state"}` | `"state"` is in the answer |
| `{"id":7,"do":"go","place":"farms","hour":18.5,"rain":false}` | `"place"` is a name, `"x,y"`, empty for the same spot, `"battle mossling 5"`, or `"back"` to the game from before. `"late":true` in the answer: the game is still on the way and answers the next question when it is there, which takes longest the first time |
| `{"id":8,"do":"say","words":TEXT,"ogg":BASE64 or empty}` | with `"of":"you"` they are the words that the workshop has understood, and stand on the side of the person |
| `{"id":9,"do":"compare","changes":[...]}` | each change is `{"before":MESSAGE,"after":MESSAGE}`, two messages of this table without an `id`. It begins with the old and ends with the new |
| `{"id":10,"do":"choose","words":TEXT,"choices":[["TOGETHER","/together"],["ALONE","/apart"]]}` | two buttons. What stands second in the choice comes back as `said` |
| `{"id":11,"do":"room","room":"2.home"}` | only to a game whose hello had `"room":""`: whose it is and in which room. It says so in every later hello |
| `{"id":12,"do":"leaf","versions":[{"name":"home","changes":[...]},{"name":"try-1","changes":[...]}]}` | the player leafs through them. The first is how it is now. Each has all messages of this table in which any of them differs, without an `id`. Whoever takes one says `/bring try-1` |
| `{"id":13,"do":"walk","way":"left","seconds":1.5}` | `"from"`, `"to"`, `"way_walked"`, `"seconds"` and `"speed"` are in the answer, and `"stopped"` if it ended early |
| `{"id":14,"do":"value","of":"Player.movement_speed"}` | `"value"` and `"type"` are in the answer, and `"others"` if several have this name |
| `{"id":15,"do":"visible"}` | `"paths"`: the pictures that are on the screen now |

| From the game | |
| --- | --- |
| `{"hello":{"code":"1234","commit":...,"size":[1280,720],"touch":false}}` | first of all. `"sources":false` in it: this game cannot change code. `"room":"2.home"`: for which player and room the page was made. `"device"`: the random name of a game that is no page, for a workshop without a code; a page has its cookie |
| `{"id":1,"ok":true}` or `{"id":1,"ok":false,"why":TEXT}` | to every question, within five seconds |
| `{"said":{"words":TEXT}}` or `{"said":{"sound":BASE64,"kind":"audio/webm"}}`, both with `"png"` and `"state"` | what was typed or spoken. `"way":"device"` or `"way":"service"` beside the words: they were spoken, and the browser has written them down |
| `{"trouble":{"text":...,"path":...,"line":...}}` | an error of the engine or of a script. With `"back":true` the script in `"path"` is again as it was before |

A workshop that does not know the code closes the connection with 4001; the game then asks the person for it. With 4002 the code is that of another player, or the
player is in another room now: the reason is the number of the player, and the game begins anew on the page `?player=NUMBER`. After any other
break it tries again by itself.

The sound of `say` is Ogg Vorbis, not Opus: `AudioStreamOggVorbis` plays it from its bytes. If it is empty, the game has
the browser speak, or only shows the words. How speaking and listening work, and how well, is in `tools/live/README.md`.

A value is written as in JSON; a color is `"#aabbcc"`, a vector `[x, y]`, a resource its path.

## In this order

1. **The first round trip:** link, workshop, command line and MCP with `see`, `state`, `draw`, `set`, `undo`, `say`, `listen`, and the chat.
2. **Voice**, both ways.
3. **Keep:** from a change to a pull request.
4. **Pages by themselves.**
5. **Playing together:** rooms, shared changes, and wishes.
6. **Isolated workshops:** `open`, `bring`, `show`, `play`, and many agents at once.
7. **With an agent of your own:** `start`, and a guide that a stranger can follow.
8. **Packs:** `pack`, and the list in the settings.
9. **What an agent knows:** the pendant, `find` and `ask`. It needs none of the others and can come at any time.
10. **The rest:** code, sounds, places, `go`, `compare`, `find`.

It is done when a person on a phone says something about a creature, sees the change within a
minute, says "keep it", and finds it on the page of the game later without anybody having done anything by hand.
