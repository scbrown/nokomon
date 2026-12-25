# The public page

<https://scbrown.github.io/nokomon/>, made by `scripts/public_page.py` and played by
`tests/tools/play_page.py`. [How it is renewed](../../../docs/book/src/making/build.md#the-public-page).

| Upright | While it loads | A browser that is too old |
| --- | --- | --- |
| <img src="upright-front.png" width="260" alt="The evening town above a frame with a Play button and a few words"> | <img src="slow-loading.png" width="260" alt="The same with a bar and the words: Loading, 4.4 of 12.6 MB"> | <img src="trouble-no-scripts.png" width="260" alt="The same, but without a button. It says what the game needs"> |

Sideways:

<img src="sideways-front.png" width="560" alt="The evening town over the whole screen, with the frame on the left">

After the page was loaded again and Continue was touched:

<img src="sideways-walked.png" width="560" alt="Brassleaf with the player, the familiar and the ring and buttons for touch">

| Played by touch alone, in headless Chrome | Upright | Sideways |
| --- | --- | --- |
| The front page alone | 26 kB | 26 kB |
| From the touch to the game, and again after a reload | 4.6 s, 2.6 s | 6.6 s, 5.9 s |
| The familiar is named, the page loaded again, and the player walks on from the save | yes | yes |
| Requests to other hosts, errors and warnings | none | none |

Over a line of 4 Mbit/s the game began after 27.8 s, and the page said at least every 0.7 s how
far it was. A page that was replaced after it had been opened says so and offers to load again.

**Changed since these pictures, and not played again:** the picture of the town is now the whole
one of the start menu instead of a part of it, so the front page is 25 kB heavier; upright it
shows a place a little further to the right; and a browser that is too old no longer reads how
to walk.

**Played in the engines of Safari and Firefox** by touch, upright and sideways: every question
has its answer [in engines.md](engines.md), with what to try on a real iPhone. **Not tried:** a
phone in a hand, and Safari itself beyond loading and starting.
