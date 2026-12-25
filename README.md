<h1 align="center">Nokomon</h1>
<p align="center"><em>🌿 Make friends with creatures where the railway crosses their old paths</em></p>
<p align="center">
  <a href="https://github.com/scbrown/nokomon/actions/workflows/godot-tests.yml"><img src="https://github.com/scbrown/nokomon/actions/workflows/godot-tests.yml/badge.svg" alt="Godot tests"></a>
  <a href="https://scbrown.github.io/nokomon/book/"><img src="https://img.shields.io/badge/docs-the_book-8B5E3C.svg" alt="Docs: the book of the game"></a>
  <a href="https://github.com/scbrown/pixelsrc"><img src="https://img.shields.io/badge/art-Pixelsrc-1d5948.svg" alt="Art made with Pixelsrc"></a>
</p>
<p align="center"><strong><a href="https://scbrown.github.io/nokomon/">Play it in the browser →</a> &nbsp;·&nbsp; <a href="https://scbrown.github.io/nokomon/book/">Read the book →</a></strong></p>

<p align="center"><img src="https://scbrown.github.io/nokomon/shown/friend.gif" width="640" alt="Moving picture: a Mossling comes over with a heart above its head, takes a biscuit out of the player's hand and gets the name Fern. Then Corin, a young surveyor, introduces himself."></p>

**Nokomon is a pixel art game about collecting creatures, set around 1900.** Railways, mills and farms
spread over the old paths of the creatures. You make friends by understanding who lives there. Your
decisions change the town and the wild, and none of them is free. It runs in the browser and on the
desktop, with keys, a gamepad or touch, and is made for players 18 and over. It is an unfinished preview.

## What you do in it

<table>
<tr>
<td width="50%" valign="top">
<img src="https://scbrown.github.io/nokomon/shown/day.gif" width="100%" alt="Moving picture: a street with a locomotive goes from day to evening to night. The lamps and the windows light up.">
<br><strong>Live a day in Brassleaf.</strong> Morning, evening, night and rain each bring out somebody else. People go home, lamps are lit, and some creatures come only in the dark. <a href="https://scbrown.github.io/nokomon/book/playing/day.html">The day</a>
</td>
<td width="50%" valign="top">
<img src="https://scbrown.github.io/nokomon/shown/battle.gif" width="100%" alt="Moving picture: a turn-based battle in a forest clearing. Brackenewt strikes, a moth unfolds its wings and makes it drowsy.">
<br><strong>Battle without luck.</strong> No blow misses by chance, and you see what the other side is about to do. Whoever loses can see why. <a href="https://scbrown.github.io/nokomon/book/playing/battles.html">Battles</a>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<img src="https://scbrown.github.io/nokomon/shown/offer.png" width="100%" alt="A Mossling with a heart over its head, and the question whether to offer it food.">
<br><strong>Win somebody over.</strong> With food from the hand, with patience, or with help. Friends keep their names, wear hats and remember. <a href="https://scbrown.github.io/nokomon/book/playing/friends.html">Making friends</a>
</td>
<td width="50%" valign="top">
<img src="https://scbrown.github.io/nokomon/shown/glow.png" width="100%" alt="A pool in the forest on a rainy night. The familiar glows and lights the way.">
<br><strong>Teach your familiar.</strong> It never fights. It learns to glow, to swim, to follow tracks and to listen, and each of these opens a way that was shut. <a href="https://scbrown.github.io/nokomon/book/playing/familiar.html">The familiar</a>
</td>
</tr>
</table>

## Pictures that are text

<img src="docs/book/src/pictures/mossling.png" align="right" width="128" alt="Mossling, a round green creature with two leaves on its head">

Nearly every picture in the game is written, not painted. [Pixelsrc](https://github.com/scbrown/pixelsrc) turns text like
this into sprites and animations. So a change to a creature can be read, reviewed and undone
like a change to code, and an AI agent can draw, too.

```json5
{
  "type": "palette",
  "name": "mossling",
  "colors": {
    "outline": "#172422",
    "shadow": "#285f52",
    "moss": "#6f9d55",
    "light": "#bdd28c",
    "cream": "#f3e6bd"
  }
}
```

Change `moss` to a blue, and a blue Mossling walks through the forest. Two creatures are drawn by hand by a player, and
stay as they are.
[Where every picture comes from](https://scbrown.github.io/nokomon/book/making/pictures.html)

## A game that agents can ask

Whoever changes the game first has to find out what hangs together. [Quipu](https://github.com/intigraph/quipu), a
knowledge graph, answers that here. It is built from the game's own files: creatures, places, drawings,
tests, the book and the vision. Every answer names a file and a line.

```sh
tools/knowledge/nokomon-know find the hat of the porter       # needs only Python
tools/knowledge/nokomon-know ask what-draws porter            # needs quipu
```

It also speaks MCP, for Claude Code, Codex and others. [What one can ask](tools/knowledge/README.md)

With the **live workshop** an agent changes the game while you play it: say that Mossling's leaves are too
small, and they grow in front of you. [Changing the game while it runs](https://scbrown.github.io/nokomon/book/making/live.html).
**[With an agent of your own](https://scbrown.github.io/nokomon/book/making/own-agent.html)** goes through it step by step, also for somebody who has never programmed.

## Run it from the source

Open `project.godot` in [Godot 4.7.1](https://godotengine.org/download) and press Play. Or build it:

```sh
scripts/build_game.sh web        # or linux, or windows
```

[Open, test and build](https://scbrown.github.io/nokomon/book/making/build.html) has the tests and everything else.

## What's next

- **[The book](https://scbrown.github.io/nokomon/book/)**: how it is played, what is in it, and how it is made.
- **[The roadmap](ROADMAP.md)**: what is here already, and what comes next.
- **[The vision](VISION.md)**: the whole idea.

<sub>The pictures from the game on this page are filmed again for every new version of [the public page](https://scbrown.github.io/nokomon/).</sub>
