# The page in the engines of Safari and Firefox

Played on 25 December 2026 against the public page as it is now, made from 3f302621, by touch
alone, in Playwright's WebKit 27.2 and Firefox 162.0.1 on a Mac, one engine at a time. The
sizes are what the page has of the screen between the bars of the browser: an iPhone 15 in
Safari (393 x 659 upright, 734 x 343 sideways, three screen pixels to one of the page) and a
common Android phone in Firefox (412 x 780 and 780 x 340, two).

## The questions

| | WebKit, upright | WebKit, sideways | Firefox, upright | Firefox, sideways |
| --- | --- | --- | --- | --- |
| The page fits, and its button is in view | yes | yes | yes | yes |
| The game unpacks and starts | yes, 1.6 s | yes, 1.3 s | yes, 1.3 s | yes, 1.6 s |
| Silent before the first tap, sound after it | yes ¹ | yes ¹ | yes ¹ | yes ¹ |
| The storyteller speaks | yes, 3 lines | yes, 3 lines | yes, 3 lines | yes, 3 lines |
| The game is saved, and goes on after a reload | yes ² | yes | yes | yes |
| The ring and the buttons are in view (look at `town`) | yes | yes | yes | yes ³ |
| A double tap neither zooms nor scrolls | yes | yes | yes | yes |
| The game follows when the phone is turned | yes | yes | yes | yes |
| It stands still while the page is hidden, and comes back | yes | yes | yes | yes |
| The sound comes back after an interruption | yes | yes | yes | yes |
| Memory, after 45 s in the town | ⁴ | ⁴ | ⁴ | ⁴ |
| A slow line, 4 Mbit/s | yes, 61 s, news at least every 1.5 s | not played ⁵ | yes, 61 s, every 1.3 s | not played ⁵ |
| No error and no warning in the log | yes | yes | no ⁶ | no ⁶ |

1. No sound began before the first tap, and the first lines were heard after it (the loudest
   moment 0.63 in WebKit, 0.15 in Firefox). A browser without a screen lets a page play at
   once, so the browser's sound was already running before the tap: that Safari would refuse
   it is not shown here.
2. The first run said yes here although the tap for Continue fell between two buttons. See
   below; after the repair Continue is touched and the game itself saves again.
3. 340 high is little: the four buttons on the right fill the whole edge, and the lowest one
   ends just above it. Everything can be reached.
4. The same in all four: the game's own memory is 84 MB; sounds unpacked or copied so far
   17 MB, of which 4 MB are still held. Before the repairs of the sounds every start was a
   copy that was never given back.
5. The slow line was played upright only, as the page is the same sideways.
6. Once each: Firefox says "The execution of microtasks on this page was reordered to avoid
   unsafe execution". The game goes on as if nothing were. In the first run Firefox also once
   ended the two sound worklets with "Script terminated by timeout" in the sideways part, and
   that did not come again in the next run.

| WebKit, upright, in the town | WebKit, after the reload and Continue | WebKit, on a slow line |
| --- | --- | --- |
| <img src="webkit-upright-town.png" width="200" alt="The town with the ring at the lower left and four round buttons on the right"> | <img src="webkit-upright-continued.png" width="200" alt="The same place, with the words: Welcome back. Your journey continues."> | <img src="webkit-upright-slow.png" width="200" alt="The front page with a bar and the words: Loading, 1.9 of 26.9 MB"> |

| Firefox, upright, in the town |
| --- |
| <img src="firefox-upright-town.png" width="200" alt="The town as in WebKit, a little larger"> |

Sideways, in WebKit and in Firefox, and Firefox while the page is hidden:

<img src="webkit-sideways-town.png" width="560" alt="The town and the edge of the forest, the ring at the lower left, four buttons on the right">

<img src="firefox-sideways-town.png" width="560" alt="The same in Firefox, 340 high">

<img src="firefox-sideways-hidden.png" width="560" alt="The pause menu over the town: Resume, Sound, Shaking and Flashes, Save and Go to the Start Menu">

This asks all of them, about five minutes for both engines:

```sh
export PLAYWRIGHT_BROWSERS_PATH=/some/folder
uv run --with playwright playwright install webkit firefox
scripts/build_game.sh web && scripts/public_page.py
uv run --with playwright tests/tools/play_engines.py --stay 45 --pictures /some/other/folder
uv run --with playwright tests/tools/play_engines.py --slow --way upright --pictures /some/other/folder
```

With `--url https://scbrown.github.io/nokomon/` the same plays the public page. The storyteller
is known by the lengths of the lines in `--narration`, the `list.json` of the sound pack in the
page. For the public page it is inside its game file.

### What was wrong with the tool

The tool placed its taps by the width of the page alone. The game draws its interface in whole
screen pixels, so on Safari's 393 x 659 at three pixels the interface is a ninth smaller than
on the phone that the places were measured on, and the tap for Continue fell between two
buttons. The check of the reload said yes all the same, because the save is there with or
without Continue. Now the places follow the scale that `PixelView` chooses, and the check needs
the game itself to save again after Continue, which the start menu never does.
`tests/test_play_tools.py` has the scale. Firefox's notices on Godot's old form of WebAssembly
exceptions and on its drawing do not count as warnings any more: every page of Godot 4.7.1 has
them.

### In Safari itself

Safari 27.3 on the Mac, driven by `safaridriver`. Remote automation had to be allowed for that,
and nothing else was changed in Safari; Safari keeps that setting. The Mac's screen was
locked, and Safari keeps the window of a locked screen hidden: it gets no clicks and draws
nothing. So of the two minutes only this could be seen:

* The front page, as a computer has it (the words about keys, not the ring):

  <img src="safari-front.png" width="560" alt="The front page in Safari on a Mac: the title, Play, the words on keys, For players 18 and over">
* With Play pressed by a script, the game loaded and started in 3 s; WebGL 2 and
  `DecompressionStream` are there. Its sound was `interrupted`, a state that only Safari has,
  as it is for a hidden page.

Not seen in Safari: sound before and after the first click, full screen, another tab and back,
a reload and going on. They want a person at a Mac that is not locked: the steps are those of
the iPhone below, with a click in the place of a touch and the menu entry Full Screen.

## What was found by reading, and repaired

| Fault | Repair | Shown by |
| --- | --- | --- |
| **Memory.** Godot unpacks a sound as a whole, 0.35 MB for each second and 0.38 on a phone with 48 kHz, and [has no call](https://github.com/godotengine/godot/blob/4.7.1-stable/servers/audio/audio_server.cpp#L2113-L2114) that lets go of it again. It [copies it](https://github.com/godotengine/godot/blob/4.7.1-stable/platform/web/js/libs/library_godot_audio.js#L152) for every start and every round of a loop. The pack of the public page has 568 seconds: up to 200 MB once all of it was heard, and more for the copies. | `BrowserSound` lets go of a line, a place and a piece of music when it is over, and all starts share one copy. | `test_sound_pack.gd` for what the game lets go of. In WebKit and Firefox after 45 s in the town: 17 MB unpacked or copied, 4 MB still held. |
| **Full screen.** The menus offer it, and on an iPhone nothing would happen. | The line is left out where the browser has none to give. | Nothing yet. |
| **Zoom.** Safari does not mind `user-scalable=no`, so the front page could be zoomed. The game takes all touches for itself, so it would have stayed zoomed. | `touch-action` on the whole page. | `test_public_page.py`, that it is there. A double tap in WebKit and Firefox. |
| **Another tab.** The game saves and stands still when it loses the focus. Nothing says that Safari takes the focus from a page that it hides. | The page does it when it is hidden, and gives it back. | WebKit and Firefox: the pause menu, and no move while hidden. |
| **Saves.** Safari may delete them after a week. | The page asks to keep them, and says so to whoever holds an iPhone. | `test_public_page.py`, that it asks. |
| **No sound** with the silent switch looks like a fault. | The front page says why. | |

## What an engine without Apple's phone cannot show

Playwright's WebKit is the same engine as Safari's: the same rules for pages, scripts, touch,
storage and Web Audio. What Apple builds around it is not there. So a "yes" from it is a promise
about the engine, not about a phone.

| On a real iPhone | Does Playwright's WebKit show it? | What the sources say |
| --- | --- | --- |
| **Sound begins only with a tap** | Partly: whether the game is silent before the first tap and heard after it. Not that Safari would refuse. | Playing [needs a handler for `touchend`, `click`, `doubleclick` or `keydown`](https://webkit.org/blog/6784/new-video-policies-for-ios/). Godot asks for sound [at the start and at the end of every touch](https://github.com/godotengine/godot/blob/4.7.1-stable/platform/web/display_server_web.cpp#L740), so the end of the first tap is enough. |
| **The silent switch** | No. | It silences the game. Web Audio alone is ["ambient" sound](https://github.com/WebKit/WebKit/blob/9cab4b8e84a0e38928e996b98cd5423445b28e00/Source/WebCore/platform/audio/cocoa/MediaSessionManagerCocoa.mm#L198), and a WebKit engineer writes that it ["will be muted if the phone is muted"](https://bugs.webkit.org/show_bug.cgi?id=237322). A page may ask for `navigator.audioSession.type = "playback"` instead. This one does not: whoever silences a phone means games, too, and it would stop the player's own music. The front page now says it in words. |
| **A call, the lock screen, another app** | Partly: the tool stops the sound by hand, and looks whether a tap brings it back. | Safari stops the sound, and it is [not always resumed](https://bugs.webkit.org/show_bug.cgi?id=263627) when the page comes back; that report is open. Godot asks again with every touch. |
| **How much memory a page may take** | No, only how much the game takes. | There is no fixed number: ["on iOS the OS is free to kill any process it wants for using too much memory"](https://bugs.webkit.org/show_bug.cgi?id=221530). Safari then loads the page again. |
| **Crashes from sound** | No. | Godot's [leak of sound nodes in WebKit](https://github.com/godotengine/godot/pull/107948) is repaired since 4.5, and this is 4.7.1. A report that a page [crashes after 10 to 30 minutes of sounds](https://github.com/godotengine/godot/issues/116750) is open. Its cause is not known; the copies of sounds that this game no longer makes may be one. |
| **Zooming with two fingers** | No: Playwright has one finger. | Safari [ignores `user-scalable=no`](https://webkit.org/blog/7367/new-interaction-behaviors-in-ios-10/) since iOS 10. `touch-action` is what holds, and the page now has it. |
| **The bars of the browser, the notch, the home bar** | No. The sizes used here are what the bars leave. | Without `viewport-fit=cover` Safari [keeps the page inside the safe area by itself](https://webkit.org/blog/7929/designing-websites-for-iphone-x/). A swipe up from the lowest edge still belongs to the phone. |
| **Full screen** | No. | Safari has it for pages [on macOS and iPadOS](https://webkit.org/blog/13966/webkit-features-in-safari-16-4/), and [a Godot report](https://github.com/godotengine/godot/issues/89220) finds only the iPhone without it. The Home Screen is the way around: since iOS 26 [every site opens there as an app](https://webkit.org/blog/16993/news-from-wwdc25-web-technology-coming-this-fall-in-safari-26-beta/). |
| **How long a save is kept** | No. | Safari deletes what a page has stored ["after seven days of Safari use without user interaction on the site"](https://webkit.org/blog/10218/full-third-party-cookie-blocking-and-more/). An app on the Home Screen has its own count and is not expected to lose it. The page now [asks to keep it](https://webkit.org/blog/14403/updates-to-storage-policy/); WebKit grants that by its own judgement, for example on the Home Screen. |
| **Numbers of fingers** | No: Playwright has one finger. | On an iPhone they are [large and go on and on](https://github.com/godotengine/godot/issues/95941). The ring and the buttons do not mind; `test_controls.gd` now plays with such numbers. |
| **Speed and heat** | No: without a screen a processor draws, not a graphics chip. | |

## Two minutes with a real iPhone

In Safari, with the silent mode off:

1. Open the page and touch **Play**. Does the bar move, and does the start menu come?
2. Touch **New Game**. Is there sound? Does somebody read the first words aloud?
3. Give the familiar its name and walk with the ring. Does a thumb at the lowest edge pull up
   the home bar instead? Do Safari's bars cover the ring or the buttons?
4. While walking, press the hand with the other thumb. Then touch twice quickly, and pull two
   fingers apart. Does the picture stay as it is?
5. Turn the phone and turn it back. Is everything in view, and nothing under the notch?
6. Go to another app for ten seconds and come back. Is the pause menu there? Is there sound
   after the next touch?
7. Load the page again. Does **Continue** lead to where you were?

If there is time: turn the silent mode on (no sound is right), and play for twenty minutes. If
Safari loads the page again by itself, the memory was too much: please say which iPhone it was
and how long it took.
