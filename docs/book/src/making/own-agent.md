# With an agent of your own

You play, you say "the hat of the porter should be red", and a moment later the hat is red, in the game
that is running in front of you. This page is for everybody who wants that at home. **You do not have to know
how to program.** You will copy a few lines, and an agent does the rest.

An agent is a program that you talk to and that can change files, such as Claude Code or Codex.

![Left the porter with a black hat, right with a red one](../../../../design/verification/live/own-agent-before-after.png)

## What you need

- **A computer** with Linux, Windows or macOS, about 1.5 GB of free space, and a connection that may fetch about 600 MB once.
- **An agent.** [Claude Code](https://claude.com/product/claude-code) and [Codex](https://github.com/openai/codex) are described
  here, and others that know MCP can be used as well. Most of them need an account with their maker, and that can cost money. It is
  the only thing here that does.
- **Perhaps half an hour** for the first time. Much of it is waiting.

You need no key, no password and no account of this project.

## 1. Open a window for commands

Everything here is typed, or copied, into a window that takes commands. After each line press Enter.

| | How to open it |
| --- | --- |
| Windows | press the Windows key, type `powershell`, press Enter |
| macOS | press Cmd and Space, type `terminal`, press Enter |
| Linux | look for "Terminal" among the programs |

Two helpers have to be there, **git** 2.40 or newer and **Python** 3.12 or newer. Ask for them:

```sh
git --version
python3 --version
```

On Windows the second line is `py --version`. A Mac has a `python3` of its own, which answers 3.9: that one is too old, and the
start says so. If one of them is missing or older:

| | |
| --- | --- |
| Windows | [git](https://git-scm.com/downloads) and [Python](https://www.python.org/downloads/): download, open, and say yes to what they suggest. Then open a new window for commands |
| macOS | the same two pages |
| Ubuntu 24.04 and newer, Debian 13 and newer | `sudo apt install git python3 python3-venv` |

## 2. Get the game

```sh
git clone https://github.com/scbrown/nokomon
cd nokomon
```

The first line fetches the project into a new folder with the name `nokomon`. The second one goes into it.

## 3. Start it

On Linux and macOS:

```sh
python3 tools/live/nokomon-live start
```

On Windows:

```sh
py tools/live/nokomon-live start
```

**The first time this takes several minutes**, and it says what it does: it fetches the tools, compares each with
its checksum, and builds the game. It installs nothing. Later it takes a few seconds.

At the end it writes this, and the game opens in your browser:

```text
The game is ready:  http://127.0.0.1:8765/#code=1234
```

If it does not open by itself, copy that address into your browser. **Leave the window open** for as long as you play. This is the
workshop: it stands between the game and your agent.

## 4. Connect your agent

Below that address stand the lines for your agent, already complete for your computer. **Open a second window** for commands and copy
them there, one after the other. They look like this:

**Claude Code**

```sh
cd THE-CHECKOUT
claude "Listen to the player ..." --mcp-config THE-SETTINGS --allowedTools mcp__nokomon-live --permission-mode acceptEdits
```

**Codex.** The first line is needed only once:

```sh
codex mcp add nokomon-live --env NOKOMON_LIVE_HOME=THE-FOLDER -- python3 THE-PROJECT/tools/live/nokomon-live mcp
codex -C THE-CHECKOUT "Listen to the player ..."
```

**Any other agent** that knows MCP gets the file `mcp.json`, of which `start` says where it is. It holds what nearly
all of them want to know, in the form that nearly all of them read. One without MCP can use the same commands in a shell:
`tools/live/nokomon-live help` lists them.

Codex keeps the first line in its own settings. If you want them left as they are, give Codex a folder of its own for this, with
`CODEX_HOME`: then it asks you to log in once more. Inside its sandbox Codex cannot use the commands in a shell, because the sandbox
lets nothing reach the workshop; over MCP it can.

The agent may ask whether it can trust the folder, and whether it may use a tool. The folder is a copy of the game
that belongs to the workshop, and the tools have names that begin with `live_`.

## 5. Say what you wish for

Go back to the game. **Begin a new game and give your familiar a name first**, because until then every key is a
letter of that name. Then:

- **write:** click on the bubble at the left edge, write, and press Enter. While you walk about, Enter opens it as well;
- **or speak:** hold the microphone below the bubble, or the key `V`, and let go when you have finished. The browser asks once
  whether the game may use the microphone. Above the line stands who turns your voice into words. `Ears: workshop` is your own
  computer. *CHANGE* lets the browser do it, and if the sound would go to the maker of the browser, the game asks you first.

![The game with the chat open. The player wished for a red hat, the porter wears one, and the agent asks: "Shall I keep it?"](../../../../design/verification/live/own-agent-wish.png)

The agent answers first, and then it begins to work. A new color takes less than a minute, a new behavior a few. Say
one thing at a time, and say it as you would to a person: "it is too fast", "make it rain more often", "that one, but sadder".
If it could mean several things, the agent asks back in the chat.

**You cannot break anything.** Say "undo that", and it is as before. If a change stops the game, it goes back by itself.

## 6. Keep what is good

Say "keep it", or name the one that you mean: "keep the red train". The workshop now takes your change over to the newest version of the game and runs the tests that are nearest to
it, which takes a few minutes. You can go on playing. If a test says no, the agent reads why, repairs it and tries again.

What comes out depends on whether you have an account on GitHub, the place where the project lives:

- **Without one** you get a file, and the agent tells you where it is. Your change is in it as a whole. Send it to
  somebody of the project, or to anybody who has an account.
- **With one** you get a *pull request*: a page on the web that shows your change and asks the project to take it. For that
  the program [gh](https://cli.github.com) has to be there, and you log in once with `gh auth login`. The workshop then
  makes a copy of the project under your name, a *fork*, and sends your change from there. A pull request is
  public, and your name on GitHub stands beside it.

If git on your computer knows your name and your e-mail address, both stand in the file and in the pull request.
`git config user.name` and `git config user.email` show them. If they show nothing, the file names nobody.

You can begin without an account and get one later. Say "keep number 1 again", and the file becomes a pull request. This works until you
[get the newest version](#stop-go-on-and-be-rid-of-it) of the game.

**Or give it to a friend.** Say "make a pack of it, and call it Red Train". You get one small file, and nobody has to agree. Whoever
has a game with *Settings* on its first screen adds the file there, under *Packs*, without a workshop and without an agent. A pack holds
pictures, numbers, words and sounds. It may hold no code, so a change of behavior cannot go into one.

## 7. What we do with it

1. **The checks run by themselves**: all tests of the game, and whether each picture is really what its source draws.
2. **Somebody reads it**, a person or an agent of the project. Code is read line by line, because it will run on the computers of others.
3. **It is taken, or you hear why not.** Most often it is a question or a small wish. A no is about the change, and not about you.
   Whether something fits the game is measured by its [vision](../../../../VISION.md).
4. **Then it is in the game**, for everybody.

Two creatures always stay as they are: **Ampust** and **Srmimilghel** were drawn by hand by the one who invented them. The workshop refuses to
change their pictures, so you find out at once and not at the end.

## Stop, go on, and be rid of it

- **Stop:** press Ctrl and C in the window of the workshop. What you have changed stays.
- **Go on:** the same line as before, `... nokomon-live start`, in the folder `nokomon`.
- **Get the newest version:** `git pull` in the folder `nokomon`, then start. If changes are still open, it goes on with the old
  version and says so. Say "keep it" or "drop the rest" first, then stop, and start again.
  What you kept as a file is not in the new version until the project has taken it. The start says where the file is.
- **Be rid of it:** delete the folder `nokomon` and the folder of the workshop, `.local/state/nokomon-live` in your own folder. There is
  nothing else, apart from the one line that Codex remembers: `codex mcp remove nokomon-live`.

## When something does not work

| What you see | What helps |
| --- | --- |
| `git` or `python3` "not found" | step 1. On Windows it is `py`, not `python3`. After installing, open a new window |
| "cannot be fetched" or "broke off" | the connection. Start again: what has arrived is not fetched a second time |
| "is not what it should be" | a file arrived damaged, or it is not the one we chose. It has been thrown away. Start again |
| "The workshop will not hear you" | the recogniser of speech does not fit your computer, as on a Mac with an Intel processor. Everything can be written |
| "the sandbox that it runs in forbids it" | the agent tried the commands in a shell from inside its sandbox. Connect it with MCP, as in step 4 |
| "port 8765 cannot be used" | another program has it: add `--port 8766` to the line |
| The game asks for a code | it stands at the end of the address, after `#code=` |
| The agent does nothing | look into its window. Perhaps it waits for your yes. If it has stopped listening, write there: "Listen to the player" |
| It says "the workshop is not running" | the first window was closed. Start it again |
| "Nobody is here to change the game right now" | no agent listens. Connect it as in step 4; what you wished for is written down and waits |
| "the tests say no" | nothing is lost. Tell the agent: "Repair what the test names, and keep it again" |

If that does not help, ask your agent: it can read this page, too.

## What to know about your computer

- **The agent works with your rights**, on your computer and at your cost. It is told to change only the copy of the game that belongs to the
  workshop, and whether it asks you before other things is set in the agent itself.
- **What you say stays with you.** Your voice is written down on your own computer and not kept. The agent gets the words and a
  picture of the game, and with it the maker of the agent. Your words are in no pull request.
- **Nobody else gets in.** The workshop answers only your own computer. With `--home-network` the devices in your house can come in as
  well, with the code. Leave the code as it is: it may go (`--no-code`) only behind a web server of your own that lets in nobody but your
  house, and [the page about the workshop](live.md#safety) says when. It never belongs on the open internet; from far away the way in is a private network such as WireGuard.

## What has been tried

| | |
| --- | --- |
| Linux, 64 bit | all of it, from an empty home folder to a change that was kept as a file, with the game in Chrome. A program played and wrote; nobody has spoken into a real microphone |
| macOS on Apple silicon | all of it up to step 6, from an empty home folder and an empty folder for the tools: `start` fetched Godot, Pixelsrc, the web template and the recogniser itself, each checked by its checksum, and the game was ready in 2 minutes. A program played in Chrome without a window and wrote three wishes; one was undone, one was kept as a file, and `git am` took that file into a second fresh copy. In Safari it has not been tried, and nobody has spoken into a real microphone. `scripts/build_game.sh` builds nothing on a Mac: `start` builds the game there |
| Codex | its line for MCP works in a folder of its own, and the commands in a shell are refused inside its sandbox. Its login could not be renewed, so it has not yet heard a player or changed anything |
| Windows, Linux on ARM, macOS on Intel | **not tried.** The tools exist for all of them, and their checksums are here. The game itself is built and played on Windows by a check, but not the workshop |
| A pull request from a fork | with a stand-in for GitHub, not with the real one |
| Somebody who knows only this page | an agent that had read nothing else, on Linux and without an account: 19 minutes from the first line to a change that was kept as a file. It was the player as well, and wrote three wishes. **No person has done it yet.** If you get stuck, that is a mistake of this page: tell us where |
| A pack | made of one change, and added under *Settings*, *Packs* in a game that did not have the change |
| Claude Code and Codex by the lines of step 4 | not in that trial: the agent came in by `mcp.json`, like any other |

How it works inside is in [Changing the game while it runs](live.md), and what an agent has to know in
[`tools/live/README.md`](../../../../tools/live/README.md).
