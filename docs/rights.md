# What may be sold: every part of the game, its source and its terms

This page lists everything that goes into Nokomon or is made for it, where it comes from, and
whether a copy of the game that contains it may be sold on Steam. It is a reading of published
terms, not legal advice. [`NOTICES.txt`](../NOTICES.txt) is what the game itself says about the
work of others: the start menu shows it under **Settings, Credits**, followed by every licence
text that the engine carries, and `scripts/licences.gd` writes the same text beside the public
page. `tests/test_credits.gd` checks that the page shows all of it.

**Yes** may be sold, **No** may not, **Unclear** is not known yet. The rule for a release build:
nothing that is No or Unclear goes into it.

## In the release build

The web, Linux and Windows builds hold the same files (`tests/test_export_presets.gd`). The web
build is refused by `scripts/public_page.py` if it holds a sound that `scripts/make_sounds.py`
did not make, and `tests/test_picture_sources.py` fails on a picture without a recorded source.

| Part | Source | Terms | Sold on Steam |
| --- | --- | --- | --- |
| Godot Engine 4.7.1 and its export templates | godotengine.org, the version pinned in `scripts/build_game.sh` | MIT License; the engine's own parts by others (FreeType, HarfBuzz, zlib and more) under their licences, which `Engine.get_copyright_info()` lists | **Yes**, with the notices. The credits page shows them all |
| The Godot logo: the picture while the game starts, and the icon | built into the engine: `project.godot` sets no boot image and no icon, and `application/boot_splash/show_image` is on | CC BY 4.0, Andrea Calabró | **Yes**, with the credit in `NOTICES.txt`. See question 3 |
| Galmuri 2.40.4, the letters (`assets/fonts/`) | github.com/quiple/galmuri, cut down by `scripts/export_fonts.py` | SIL Open Font License 1.1; no Reserved Font Name is declared, so a changed version may keep the name; the licence goes with the game | **Yes**. The font may not be sold by itself, only with the game |
| The fonts inside the engine (Open Sans and others) | Godot Engine | SIL Open Font License 1.1, in the engine's list | **Yes** |
| Plugins and add-ons | none: there is no `addons/` folder | none | not used |
| Pixel art drawn in Pixelsrc (`art/pxl/`, built to `assets/gen/` by `pxl.toml`) | written for the game, mostly by AI agents | the project's own | **Yes**. Steam asks that content made with AI be disclosed; copyright in pictures that a machine made is weak. See question 4 |
| Pictures made by scripts (`scripts/export_*.py`) | the project's own scripts, from its own pictures and the letters | the project's own; the letters as above | **Yes** |
| The owner's own drawings: Ampust (`source.aseprite`), Srmimilghel, the floor of Fernwood | drawn by the owner (`tests/test_picture_sources.py`) | the owner's | **Yes** |
| Sounds and music (`assets/sound/`) | synthesised by `scripts/make_sounds.py`: nothing recorded, nothing downloaded | the project's own | **Yes** |
| Voices | none in the game | | not used |
| Code: `src/`, the scenes and the data | written for the game | the project's own; licence not chosen yet, see below | **Yes** |

## Not in the release build

| Part | Source | Terms | Sold on Steam |
| --- | --- | --- | --- |
| Pixelsrc 0.14.1 (`pxl`) | the tool that draws `art/pxl/` | MIT, as read on 2026-12-24; what it renders belongs to whoever wrote the source | only a tool; nothing of it is shipped |
| Sample sounds from ElevenLabs (`tools/sound/`) | asked for by hand; **none is in the repository** | ElevenCreative Terms, Exhibit 4, below | **Unclear** in the game, **No** as loose files in this public repository |
| Eleven Music | nothing has been made | Music Terms, below | **Unclear**: no Eleven Music output goes into the game until it is answered |
| The voice of the workshop (`tools/live/voice.py`, the voice "Maisie") | ElevenLabs, for the agent's answers in the workshop | Terms of Service and Voice Library Addendum, below | **Unclear** per voice; not in the game |
| Sound packs of players (**Settings, Packs**) | whoever made the pack | the pack's own; `scripts/public_page.py` only lets a named pack beside the web game | not part of the game that is sold |
| The recogniser of the workshop (faster-whisper) and other Python tools | installed by hand | their own licences | only tools; nothing is shipped |
| Recordings and pictures under `design/` | taken from the game itself | the project's own | not exported (`exclude_filter`) |

## ElevenLabs, read at the source on 2026-12-25

Pages, with the date that each shows:

- Terms of Service, <https://elevenlabs.io/terms-of-use>: last updated 9 October 2026.
- Music Terms with Exhibit A, <https://elevenlabs.io/music-terms>: last updated 9 October 2026.
- ElevenCreative Terms with Exhibits 1 to 5, <https://elevenlabs.io/creative-terms>: last updated 18 December 2026.
- Voice Library Addendum, <https://elevenlabs.io/vla>: last updated 21 December 2026.
- Pricing, <https://elevenlabs.io/pricing>: no date.

Not read: the terms for the European Economic Area, the Prohibited Use Policy, and sections 12(b)
to 17 of the Terms of Service word for word.

**Paid plans in general.** Terms of Service 1(c)(i), free users: "you may only use the Services
for non-commercial purposes". 1(c)(ii), paid users: "you may use the Services for commercial
purposes", subject to the Prohibited Use Policy. 4(c)(ii): "you retain all rights in and to your
Output". 1(a): "If you are under 18 years of age (or the age of legal majority where you live),
you may not use our Services". Supplemental terms such as the Music Terms win where they differ.
The pricing page lists "Commercial License" and "Music commercial use" from the Starter plan up.

**Eleven Music in a game sold commercially.** Exhibit A, Media Rights, every plan from Free to
Business: "All online and offline commercial use permitted, except film, TV, radio, and Studio
Games". Only Enterprise Music says "All online and offline commercial use permitted". Section
4.8(j): a Studio Game is "a video game or other interactive or playable experience made available
to the public", "but does not include an Indie Game". Section 4.8(c): an Indie Game "has generated
revenue of less than $500,000 since its first commercial release", and its developer or publisher
is one "whose revenue from all games was less than $1,000,000 in its most recently completed
financial year". Section 4.7: "You are responsible for determining whether a game you develop or
publish qualifies as an Indie Game"; when it no longer does, "you have 60 days from that date to
obtain a plan that permits use of Output in a Studio Game". Eligibility, Free, Starter, Creator
and Pro: "For Individual Use Only", which the terms do not define. Section 1.5: "Output remains
subject to the plan in effect when that Output was created". Section 4.2: "You must not, directly
or indirectly, use Output to compile, create, or contribute to a Music Library", and 4.8(f) makes a
Music Library "any collection of Output, in whole or in part, made available to third parties".

So: allowed in an indie game on a paid plan, as long as the game stays under the limits and the
seller fits the plan: an individual on Creator or Pro, a small company on Scale or Business. Whether selling a game on Steam is still "individual use" is not said. **Unclear**, and nothing of it is used.

**Sound effects.** ElevenCreative Terms, Exhibit 4, section 2: Output may be used,
"including by incorporating it into films, trailers, advertising, video, games, applications",
for commercial purposes "only where your plan permits commercial use". The same section forbids
making Output "available as isolated audio files or samples", or use "as part of any sound,
sample, effects, or music library or other collection of sounds"; what is allowed is "in respect of
Output combined with other material". So: inside the packed game on a paid plan, **yes** as far as
these words go. As loose `.wav` or `.ogg` files in this public repository, **no**. A web build
whose files can be taken out one by one sits between the two, which is why it stays **Unclear**.

**Raw audio files in a public repository.** No page names repositories, sample packs or data
sets. The closest words are those above: no "isolated audio files or samples" for sound effects
and no "Music Library" for music. **No**: such files stay out of the repository, as
`tools/sound/README.md` already requires.

**Voices from the Voice Library.** Voice Library Addendum section 4: after a voice is removed,
what was made with it "will continue to exist and remain available for use thereafter". Section
6: ending the participation "will not impact the transfer or licensing of intellectual property
and other rights up to the point of termination". Section 8: ElevenLabs may "reserve the right to
review and remove any User Voice Model". No limit for games and no duty to credit were found, so
the general terms apply. **Unclear** per voice, because the person whose voice it is can have
terms of their own.

**After the subscription ends.** Terms of Service 6(a): "you will continue to have access to the
applicable Services through the end of your current subscription period". No page says that
Output made on a paid plan loses its licence afterwards; the Music Terms keep it "subject to the
plan in effect when that Output was created".

## The licence of the project's own code and art

Nothing is chosen: that is the owner's decision. The repository is public, and without a licence
file anyone may read it but nobody may reuse it.

| Option | What others may do | For a game that is sold |
| --- | --- | --- |
| 1. No licence, all rights reserved | read the code, nothing more | the safest for sales, but nobody can fix or learn from the code lawfully |
| 2. **MIT for the code; pictures, sounds, music, words and names reserved** | reuse the code anywhere, also in games they sell; not the art, the creatures or the story | others cannot sell this game, only make their own with its code |
| 3. GPL-3.0 for the code; art reserved | reuse the code only in work under the GPL | the same as 2 for the art; forks must stay open, which some consoles do not allow |
| 4. MIT for the code, CC BY-NC 4.0 for the art | share the art, but not for money | fan work grows; a copy with all the art may be given away freely |
| 5. Source-available, such as PolyForm Noncommercial, for everything | read and change it, but not use it for money | close to 1, with lawful learning and fixing |

**Recommendation: option 2.** It matches the engine (MIT) and the openness of the repository, it
keeps the parts that make the game worth buying for the owner, and it is a common choice for
games whose code is open. Then a `LICENSE` file would hold MIT for the code and a sentence that the
assets are not under it, with the folders named.
