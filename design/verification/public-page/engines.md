# The page in the engines of Safari and Firefox

**The game has not been played in either engine yet.** The tool for it is written, but the
computer it was written on had no room for a build or a browser. So the first table has
questions and no answers, and there are no pictures. What was repaired was found by reading the
page, Godot 4.7.1 and WebKit.

## The questions

| | WebKit, upright | WebKit, sideways | Firefox, upright | Firefox, sideways |
| --- | --- | --- | --- | --- |
| The page fits, and its button is in view | not played | not played | not played | not played |
| The game unpacks and starts | not played | not played | not played | not played |
| Silent before the first tap, sound after it | not played | not played | not played | not played |
| The storyteller speaks | not played | not played | not played | not played |
| The game is saved, and goes on after a reload | not played | not played | not played | not played |
| The ring and the buttons are in view (look at `town`) | not played | not played | not played | not played |
| A double tap neither zooms nor scrolls | not played | not played | not played | not played |
| The game follows when the phone is turned | not played | not played | not played | not played |
| It stands still while the page is hidden, and comes back | not played | not played | not played | not played |
| The sound comes back after an interruption | not played | not played | not played | not played |
| Memory | not played | not played | not played | not played |
| A slow line, 4 Mbit/s | not played | not played | not played | not played |

This asks all of them, about five minutes for both engines:

```sh
export PLAYWRIGHT_BROWSERS_PATH=/some/folder
uv run --with playwright playwright install webkit firefox
scripts/build_game.sh web && scripts/public_page.py
uv run --with playwright tests/tools/play_engines.py --stay 45 --pictures /some/other/folder
uv run --with playwright tests/tools/play_engines.py --slow --way upright --pictures /some/other/folder
```

With `--url https://scbrown.github.io/nokomon/` the same plays the public page.

The tool has run once in both engines, against a public page from before the repairs below, to
check the tool, not the page. Its taps land where they should, upright and sideways. Three
faults of the tool were repaired: a still picture alone counted as standing still, so now the
game also has to lose the focus; `--slow` did nothing with `--url`, and now a relay gives that
page the same slow line; and WebKit's notice about each WebGL extension that Godot enables
counted as a warning. The answers in the table wait for a page with the repairs. The
storyteller is only there in a page with a sound pack, and `--narration` needs the list of that
pack.

What is known of the engines: Playwright's WebKit 27.2 and Firefox 162 start without a
screen, and both have WebGL 2, Web Audio and `DecompressionStream`, which the page needs.

## What was found by reading, and repaired

| Fault | Repair | Shown by |
| --- | --- | --- |
| **Memory.** Godot unpacks a sound as a whole, 0.35 MB for each second and 0.38 on a phone with 48 kHz, and [has no call](https://github.com/godotengine/godot/blob/4.7.1-stable/servers/audio/audio_server.cpp#L2113-L2114) that lets go of it again. It [copies it](https://github.com/godotengine/godot/blob/4.7.1-stable/platform/web/js/libs/library_godot_audio.js#L152) for every start and every round of a loop. The pack of the public page has 568 seconds: up to 200 MB once all of it was heard, and more for the copies. | `BrowserSound` lets go of a line, a place and a piece of music when it is over, and all starts share one copy. | `test_sound_pack.gd` for what the game lets go of. The two calls into the engine did what they should with Godot's own class outside of a browser. **Not measured in a browser.** |
| **Full screen.** The menus offer it, and on an iPhone nothing would happen. | The line is left out where the browser has none to give. | Nothing yet. |
| **Zoom.** Safari does not mind `user-scalable=no`, so the front page could be zoomed. The game takes all touches for itself, so it would have stayed zoomed. | `touch-action` on the whole page. | `test_public_page.py`, that it is there. |
| **Another tab.** The game saves and stands still when it loses the focus. Nothing says that Safari takes the focus from a page that it hides. | The page does it when it is hidden, and gives it back. | Nothing yet. |
| **Saves.** Safari may delete them after a week. | The page asks to keep them, and says so to whoever holds an iPhone. | `test_public_page.py`, that it asks. |
| **No sound** with the silent switch looks like a fault. | The front page says why. | |

## What an engine on Linux cannot show

WebKit on Linux is the same engine as Safari's: the same rules for pages, scripts, touch,
storage and Web Audio. What Apple builds around it is not there. So a "yes" from it is a promise
about the engine, not about a phone.

| On a real iPhone | Does WebKit on Linux show it? | What the sources say |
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
