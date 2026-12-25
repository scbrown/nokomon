# The workshop

Tools for [changing the game while it runs](../../docs/book/src/making/live.md). Nothing in this
folder is part of the game.

## Voice

[`voice.py`](voice.py) has the ears and the mouth of the workshop:

```python
import voice

voice.warm()                                          # once at the start, gets both ready
words = voice.ears(sound, "audio/webm;codecs=opus")   # "" if nobody spoke
words = voice.right_names("the muscling is too fast") # "the Mossling is too fast"
ogg = voice.mouth("The ears are shorter now.")        # None: the browser speaks, or the chat shows it
```

Both may be called from any thread, and both block: a server calls them outside its loop.

### Ears

They run on the computer of the workshop. **No recording leaves it, none is written to a file, and no
word that somebody said is logged.** Whoever calls `ears` keeps to the same.

```sh
uv pip install faster-whisper==1.2.1
uv pip install nvidia-cublas-cu12 'nvidia-cudnn-cu12==9.*'        # only with a graphics card of NVIDIA
python -c 'from faster_whisper import download_model as get; get("small.en"); get("base.en")'
```

The last line fetches the recogniser, once. After that nothing is fetched: if it is missing, `ears`
raises `voice.Problem` and says so. With a graphics card it uses `small.en`, without one `base.en`;
`NOKOMON_EARS_MODEL` names another.

They read webm, ogg, wav and mp4, as the recorder of a browser names them. Another kind is a
`ValueError`. A recording that is broken, shorter than 0.3 seconds or without speech is `""`. After
60 seconds the rest is left out.

**The made-up names** are given to the recogniser as a hint. They are read from `src/data/creatures`, so a
new creature is known without a change here.

Measured on a graphics card, on a computer that was very busy with other things:

| 32 sentences about the game, 87 seconds, as webm | Words right | Names right | Seconds for a sentence: middle, longest |
| --- | --- | --- | --- |
| **`small.en` with the names as a hint** | **92.6 %** | **19 of 22** | **0.45, 2.1** |
| `small.en` without | 79.3 % | 1 of 22 | 0.34, 1.1 |
| `base.en` with the names as a hint | 88.8 % | 15 of 22 | 0.49, 1.3 |
| `base.en` without | 77.5 % | 1 of 22 | 0.53, 2.0 |

Six seconds of speech took 0.3 to 1.1 seconds, in each of the four containers. Loading takes 5 to 10
seconds. Without the graphics card the busy computer needed 5 seconds for a sentence; a quiet one was not measured.

The sentences were spoken by a program, in 32 voices, some of them very quiet or with hiss.
**Nobody has spoken into it yet**, and no phone has been tried.

**A noise is not a sentence.** Without a check the calls of some creatures became "Sparchin, Sparchin,
Sparchin ...", for up to 15 seconds. So a sentence only counts if the recogniser is sure enough of it, does not
think that nobody spoke, and does not repeat itself; and it has to be finished in the time in which somebody could have said
it. The limits were chosen with 142 recordings of speech and 222 sounds of a game: none of the speech
is lost, and no sound becomes a sentence.

### Names, whoever wrote them down

The browser and the microphone key of a phone write words down, too, but nobody told them the names of the game.
`right_names` puts right what is plainly a name: "muscling", "moss burrow", "hot madras". `ears` uses it as well.
A command, a line that begins with `/`, stays as it is.

It would rather miss a name than change what somebody said:

| | |
| --- | --- |
| 114 sentences with a name, from recognisers that did not know it, in voices that were not used to make this | 1 name right before, 36 after, never a wrong creature |
| 470,000 words of ordinary English text | none changed |
| 73,000 words of a dictionary | five changed: muscling, phrasal, tearier, terrier and terriers |

So the ears of the workshop stay much better for names. What it cannot know is a name that became another
sentence: "the drill room" for the Drovewyrm, "SR memo go" for Srmimilghel. The agent sees the picture and the state, and
can guess those. A new way to mishear a name goes into the list `HEARD`. "Terrier" always becomes the Tarrier.

**No phone and no recogniser of a browser has been tried.** The sentences came from three recognisers
of the kind that the workshop uses, without the hint.

### Mouth

It asks the ElevenLabs service, through [`make_samples.py`](../sound/README.md), and makes Ogg Vorbis
of the answer, which the game can play. This needs `ffmpeg`. **What it is given leaves the computer**, so it is only for
the answer of the agent, never for what a person said.

| Setting | |
| --- | --- |
| `SOUND_KEY_FILE` or `SOUND_KEY` | the private file with the key, or the key |
| `NOKOMON_VOICE_FLOOR` | **needed:** so many credits always stay in the plan. There is no value that is right for every plan, so without it the mouth is silent |
| `NOKOMON_VOICE_CREDITS` | the most that a day may cost, 3,000 if not set |
| `NOKOMON_VOICE_PEOPLE` | a private file with the names of the people who play, one on each line. An answer with one of them in it is not sent |
| `NOKOMON_VOICE` | the number of the voice. If not set, "Maisie", which the service made from licensed recordings. The older default voices of the service end on December 31, 2026 |
| `NOKOMON_VOICE_MODEL` | `eleven_flash_v2_5` if not set, the fast one |
| `NOKOMON_VOICE_CACHE` | a folder outside the project, `~/.cache/nokomon-voice` if not set |

Measured with the real service, three answers of 40 to 94 letters: 0.4 to 0.7 seconds, and as many credits as half the
letters. The ears understood every word of them. The first sentence without `warm()` came too late, because the service is
asked first what is left of the plan.

`mouth` gives `None`, and the log says why, without the key and without the words:

- without a key, a floor or `ffmpeg`, and if the service refuses or cannot be reached;
- when a limit would be passed. The cost is written down before the service is asked, so that a stop
  in between does not hide it. What the service then says it cost is put right afterwards;
- after four seconds. A sentence that comes later is kept, because it has been paid for;
- when a name from `NOKOMON_VOICE_PEOPLE` is in it.

The same words in the same voice are bought once. Of an answer with more than 300 letters only the first whole
sentences are spoken; the chat shows all of it.

**Not tried yet:** the service itself. Its answers in `tests/test_live_voice.py` come from a stand-in, so how
long it takes, what a sentence costs and how the voice sounds are still open.
