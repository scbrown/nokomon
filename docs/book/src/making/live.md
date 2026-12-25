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
game itself.

## What was tried first

In the release build for Linux, with the link added from outside:

| | Result |
| --- | --- |
| Another picture of the same size | `RenderingServer.texture_replace` on the texture that is there: every place that shows it has the new one, 0.2 ms |
| Another picture of another size | `take_over_path`: whatever loads it from now on gets the new one. Places that hold the old one have to be found and given the new one |
| A value in a data file | set on the loaded resource, and everybody who shares it reads the new one |
| Code | a script compiles at run time, and an object that uses it keeps its values with `reload(true)`. Scripts in the build carry no source, so the workshop sends the whole file |
| Broken code | refused with an error; the game goes on |
| Drawing one creature with `pxl render` | 1 second |

**Not tried yet:** the browser, a phone, a script that is in the middle of an `await`.

## What can be changed

| What | How it gets into the game |
| --- | --- |
| Pictures from `art/pxl/` | the workshop draws what the changed file makes, and sends each picture that differs |
| Animations, points for hats | the same, and the `SpriteFrames` and points are read anew |
| Numbers and words in `src/data/` | property by property, on the loaded resource |
| Rules, words and behaviour in code | the whole script, after it has compiled in the workshop. If it adds an error in the next five seconds, it goes back by itself |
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
| `find WORDS` | files and data that make what is seen, such as "the hat of the porter" |
| `draw FILE` | draws a changed `.pxl` file of the checkout and shows it in the game; answers with before and after in one picture |
| `set FILE PROPERTY VALUE` | the old and the new value |
| `code FILE` | compiled or not, with the line of the error |
| `sound FILE` | played once |
| `go PLACE [--hour H] [--rain]` | a picture from there |
| `compare` | the person sees the old and the new in turn, with a key or a tap |
| `undo [N]`, `changes` | one change back; the list |
| `keep [N...]`, `drop` | see below |
| `listen` | waits until the person says something, and answers with the words, a picture and `state` |
| `say WORDS` | speaks and shows them in the game |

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

Recordings are not kept: they are deleted as soon as they are words. The browser gives the microphone
only to a page with `https`.

## Keeping what is good

The workshop has a checkout of its own on a branch of its own. Each change is one commit there, with
the words that led to it left out: they stay with the workshop. `undo` takes the commit back.

`keep` runs the nearest tests, makes the generated files anew and opens a pull request with the
before and after pictures. From there everything goes its ordinary way: the complete
checks, the main line, the pages. `drop` throws the branch away.

When the game is loaded again, the workshop sends the open changes once more, so the player goes on
where they were. The live game has a save of its own, copied from the other one at the first start.

## Rooms: who may change what

Everybody plays in a room of their own: an own game, an own save, an own branch with its changes. What one
person tries out never shows up in the game of another. The device code opens one room, and the room says what is allowed there:

| | Maker | Player | Child |
| --- | --- | --- | --- |
| Pictures, movement, numbers, words | yes | yes | yes |
| Going to a place, hour, rain | yes | yes | yes |
| Rules and behaviour in code | yes | no, it becomes a wish | no, it becomes a wish |
| Commands with `/` | yes | no | no |
| `keep` | opens a pull request | opens a pull request that a maker looks at | the same |
| Generated voice of an outside service | if set | if set | never: the voice of the own computer or of the browser |
| Filter before the agent sees the words, and before the answer goes back | no | no | yes |

**A wish** is what cannot be done at once: too large, not allowed in this room, or nobody is there to
answer. It is written down with the picture and the state, the player is told so, and it is never lost.
Later they hear what became of it.

**In the room of a child** a filter stands between the player and the agent, in both directions. It is a program
that the household names in its settings: it gets the words and says yes or no. Without one, a room for a child does not open. Words that it holds back are
not stored, not logged and not passed on, and the player gets a kind, fixed answer. The agent speaks about the game and nothing
else, asks nothing about the person, and answers in short sentences.

## With an agent of your own

Nobody needs access to anybody else's computer. Whoever wants to change the game with their own agent
runs all of it at home:

1. get the project, and run `tools/live/nokomon-live start`. It fetches the tools, builds the game once, and opens it in the
   browser;
2. give the agent the one line for MCP that `start` prints, or let it use the command line;
3. play and talk. Without a key for a voice service the browser speaks, and the words are written
   down by a recogniser on the own computer;
4. `keep` makes a pull request from a fork. It is a proposal like any other, and a person or an agent of the project
   reads it before it becomes part of the game.

The agent works with the rights of the person who runs it, in their own checkout, at their own cost.

**From far away** the way in is a private network such as WireGuard: the phone is then at home, as far as
the workshop can tell. The workshop itself is never put on the open internet.

## Safety

- **The public game holds nothing of it.** No code, no address, no switch. `tests/test_live_is_outside.gd`
  fails if a release build contains the link.
- The workshop listens on the own computer only. Opening it to the home network is a switch of its own. A game needs the code that the
  workshop shows, once for each device; an agent needs a token from a private file.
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
| `{"id":1,"do":"picture","path":"res://assets/gen/x.png","png":BASE64}` | show it everywhere |
| `{"id":2,"do":"set","path":"res://src/data/creatures/x.tres","property":"attack","value":12}` | `"was"` is in the answer |
| `{"id":3,"do":"code","path":"res://src/x.gd","source":TEXT}` | |
| `{"id":4,"do":"sound","path":"res://assets/sound/x.wav","bytes":BASE64}` | |
| `{"id":5,"do":"see","of":"NAME or empty"}` | `"png"` is in the answer |
| `{"id":6,"do":"state"}` | |
| `{"id":7,"do":"go","place":"farms","hour":18.5,"rain":false}` | |
| `{"id":8,"do":"say","words":TEXT,"ogg":BASE64 or empty}` | |
| `{"id":9,"do":"compare","changes":[...]}` | the list of messages for "before" and "after" |

| From the game | |
| --- | --- |
| `{"hello":{"code":"1234","commit":...,"size":[1280,720],"touch":false}}` | first of all |
| `{"id":1,"ok":true}` or `{"id":1,"ok":false,"why":TEXT}` | to every question, within five seconds |
| `{"said":{"words":TEXT}}` or `{"said":{"sound":BASE64,"kind":"audio/webm"}}`, both with `"png"` and `"state"` | |
| `{"trouble":{"text":...,"path":...,"line":...}}` | an error of the engine |

The sound of `say` is Ogg Vorbis, not Opus: `AudioStreamOggVorbis` plays it from its bytes. If it is empty, the game has
the browser speak, or only shows the words. How speaking and listening work, and how well, is in `tools/live/README.md`.

A value is written as in JSON; a color is `"#aabbcc"`, a vector `[x, y]`, a resource its path.

## In this order

1. **The first round trip:** link, workshop, command line and MCP with `see`, `state`, `draw`, `set`, `undo`, `say`, `listen`, and the chat.
2. **Voice**, both ways.
3. **Keep:** from a change to a pull request.
4. **Pages by themselves.**
5. **Rooms:** maker, player and child, the filter, and wishes.
6. **With an agent of your own:** `start`, and a guide that a stranger can follow.
7. **The rest:** code, sounds, places, `go`, `compare`, `find`.

It is done when a person on a phone says something about a creature, sees the change within a
minute, says "keep it", and finds it on the page of the game later without anybody having done anything by hand.
