#!/usr/bin/env python3
"""Ask the ElevenLabs service for sample sounds, a few takes of each.

Usage: tools/sound/make_samples.py PLAN FOLDER [--limit COST] [--dry-run]
       tools/sound/make_samples.py --list FOLDER... FILE

The game never calls the service, and neither do its tests or its builds: this is
run by hand, and only somebody who listens can choose from what comes back. FOLDER
lies outside the repository. The sounds of the game are still those of
scripts/make_sounds.py.

PLAN is a JSON file:

    {"sounds": [
      {"name": "calls/mossling", "takes": 3, "prompt": "...", "seconds": 1,
       "influence": 0.5, "loop": false, "model": "eleven_text_to_sound_v3"},
      {"name": "speech/a", "voice": "ID", "text": "...", "model": "eleven_v4",
       "settings": {"stability": 0.5}, "before": "...", "after": "..."}
    ]}

`takes`, `influence`, `loop`, `settings`, `before` and `after` may be left out. The last
two are what is said before and after the text. The service does not speak them, but
reads the text as a part of the whole. The key of the service is
read from the file that SOUND_KEY_FILE names, or from SOUND_KEY itself. It is no
argument, because other programs can read those, and it is never printed.

FOLDER then holds the files and made.json: for each file the prompt, model, settings,
date, hash and cost. What is already there and unchanged is not asked for again. No
request is made that could take the cost of this folder over --limit.

--list writes what may be shown to anybody into FILE: the sound effects of every FOLDER
without their hash and cost, and no speech.
"""

import argparse
import datetime
import hashlib
import json
import math
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

ADDRESS = "https://api.elevenlabs.io"
FORMAT = "mp3_44100_128"
# The documented price of a second of a sound effect and of a letter of speech. The
# service may charge less and then says so.
COST_OF_SECOND = 40
COST_OF_LETTER = 1
# What the plan calls the neighbours of a text, and what the service does.
NEIGHBOURS = {"before": "previous_text", "after": "next_text"}
SHOWN = ("file", "prompt", "model", "settings", "date")


class Problem(Exception):
    """Something to tell in one line. It never contains the key."""


class Refused(Problem):
    """The service said no, so nothing was made and nothing is paid."""

    def __init__(self, code, said):
        super().__init__(f"the service answered {code}: {said}")
        self.code = code


def read_key(environment):
    """The key, from the file that is named or from the environment."""
    place = environment.get("SOUND_KEY_FILE")
    if place:
        try:
            key = Path(place).expanduser().read_text(encoding="utf-8").strip()
        except (OSError, UnicodeError):
            raise Problem("the file that SOUND_KEY_FILE names cannot be read") from None
    else:
        key = environment.get("SOUND_KEY", "").strip()
    if not key:
        raise Problem("no key: set SOUND_KEY_FILE to a private file that holds it")
    # Otherwise the error of the HTTP library would quote it.
    if not (key.isascii() and key.isprintable()) or " " in key:
        raise Problem("what was read as the key is not one")
    return key


class _StayHere(urllib.request.HTTPRedirectHandler):
    """The key goes to the service and to nobody it points to."""

    def redirect_request(self, *_arguments):
        return None


class Service:
    def __init__(self, key, address=ADDRESS):
        self._key = key
        self._address = address
        self._opener = urllib.request.build_opener(_StayHere)

    def __repr__(self):
        return f"Service({self._address})"

    def _ask(self, path, body=None):
        """The answer and its headers."""
        data = None if body is None else json.dumps(body).encode()
        headers = {"xi-api-key": self._key, "Content-Type": "application/json"}
        request = urllib.request.Request(self._address + path, data, headers)
        try:
            with self._opener.open(request, timeout=180) as answer:
                return answer.read(), answer.headers
        except urllib.error.HTTPError as error:
            said = error.read(600).decode("utf-8", "replace").replace(self._key, "[key]")
            raise Refused(error.code, said) from None
        except (OSError, ValueError) as error:
            said = str(error).replace(self._key, "[key]")
            raise Problem(f"no answer from the service: {said}") from None

    def used(self):
        """What the service has counted since its last reset, by everybody who uses the key."""
        answer, _headers = self._ask("/v1/user/subscription")
        return json.loads(answer)["character_count"]

    def left(self):
        """What the plan still has until its next reset, without what would cost extra."""
        answer, _headers = self._ask("/v1/user/subscription")
        plan = json.loads(answer)
        return plan["character_limit"] - plan["character_count"]

    def make(self, request):
        """The bytes of one sound and what it cost, or None if the service did not say."""
        path, body = request
        answer, headers = self._ask(f"{path}?output_format={FORMAT}", body)
        if not answer:
            raise Problem("the service sent an empty file")
        cost = headers.get("character-cost")
        return answer, None if cost is None else int(float(cost))


def request_for(sound):
    """Where to ask, and what."""
    if "voice" in sound:
        body = {"text": sound["text"], "model_id": sound["model"], "voice_settings": sound.get("settings", {})}
        body.update({theirs: sound[ours] for ours, theirs in NEIGHBOURS.items() if sound.get(ours)})
        return f"/v1/text-to-speech/{sound['voice']}", body
    return "/v1/sound-generation", {
        "text": sound["prompt"],
        "model_id": sound["model"],
        "duration_seconds": sound["seconds"],
        "prompt_influence": sound.get("influence", 0.3),
        "loop": sound.get("loop", False),
    }


def expected_cost(sound):
    if "voice" in sound:
        return COST_OF_LETTER * len(sound["text"])
    return math.ceil(COST_OF_SECOND * sound["seconds"])


def entry_for(sound, take):
    """What made.json says about a take, before it is made."""
    path, body = request_for(sound)
    settings = {name: value for name, value in body.items() if name not in ("text", "model_id")}
    settings["output_format"] = FORMAT
    entry = {"file": f"{sound['name']}_{take}.mp3", "prompt": body["text"], "model": body["model_id"], "settings": settings}
    if "voice" in sound:
        entry["voice"] = sound["voice"]
    return entry


def takes_of(plan):
    """Every take of the plan, with its sound."""
    takes, names = [], set()
    for sound in plan["sounds"]:
        name = Path(sound["name"])
        if name.is_absolute() or ".." in name.parts or sound["name"] in names:
            raise Problem(f"{sound['name']} is no name, or there twice")
        names.add(sound["name"])
        for take in range(1, sound.get("takes", 1) + 1):
            takes.append((sound, entry_for(sound, take)))
    return takes


def digest(data):
    return hashlib.sha256(data).hexdigest()


def read_made(folder):
    path = folder / "made.json"
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else []


def is_made(folder, made, entry):
    """Asked for with the same words and settings, and the file is still what came."""
    path = folder / entry["file"]
    return path.exists() and any(
        {**old, **entry} == old and old["sha256"] == digest(path.read_bytes()) for old in made
    )


def write_json(path, value):
    path.write_text(json.dumps(value, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")


def make_all(plan, folder, service, limit, say=print):
    """Ask for what is missing. After each answer it is written down."""
    made = read_made(folder)
    for sound, entry in takes_of(plan):
        if is_made(folder, made, entry):
            continue
        # What was replaced has been paid for as well.
        spent = sum(old["cost"] for old in made)
        if spent + expected_cost(sound) > limit:
            raise Problem(f"stopped before {entry['file']}: {spent} spent, and the limit is {limit}")
        data, cost = service.make(request_for(sound))
        entry["date"] = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d")
        entry["sha256"] = digest(data)
        entry["cost"] = expected_cost(sound) if cost is None else cost
        path = folder / entry["file"]
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        for old in made:
            if old["file"] == entry["file"]:
                old["replaced"] = True
        made.append(entry)
        write_json(folder / "made.json", made)
        say(f"{entry['file']}: {len(data)} bytes, cost {entry['cost']}")
    return sum(old["cost"] for old in made)


def shown(made):
    """The part of made.json that may be shown to anybody."""
    return [
        {name: entry[name] for name in SHOWN} for entry in made if "voice" not in entry and not entry.get("replaced")
    ]


def main(arguments, environment, address=ADDRESS):
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("places", nargs="+", metavar="PLACE", help="PLAN FOLDER, or with --list FOLDER... FILE")
    parser.add_argument("--limit", type=int, default=1000, help="the most that FOLDER may cost")
    parser.add_argument("--dry-run", action="store_true", help="only say what is missing and what it should cost")
    parser.add_argument("--list", action="store_true", help="write what may be shown to anybody")
    options = parser.parse_args(arguments)
    if len(options.places) < 2 or len(options.places) > 2 and not options.list:
        parser.error("PLAN FOLDER, or with --list FOLDER... FILE")
    *folders, second = map(Path, options.places)
    first = folders[0]
    try:
        if options.list:
            write_json(second, [entry for folder in folders for entry in shown(read_made(folder))])
            return 0
        plan = json.loads(first.read_text(encoding="utf-8"))
        if options.dry_run:
            made = read_made(second)
            missing = [(sound, entry) for sound, entry in takes_of(plan) if not is_made(second, made, entry)]
            for sound, entry in missing:
                print(f"{entry['file']}: about {expected_cost(sound)}")
            print(f"{len(missing)} to make, about {sum(expected_cost(sound) for sound, _entry in missing)}")
            return 0
        service = Service(read_key(environment), address)
        print(f"counter before: {service.used()}")
        try:
            print(f"cost of the folder: {make_all(plan, second, service, options.limit)}")
        finally:
            print(f"counter after: {service.used()}")
    except (Problem, OSError, KeyError, json.JSONDecodeError) as problem:
        print(f"make_samples: {problem!r}" if isinstance(problem, KeyError) else f"make_samples: {problem}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:], os.environ))
