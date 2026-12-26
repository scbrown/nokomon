#!/usr/bin/env python3
"""Several players in the live workshop: rooms, codes, saves and wishes (standard library only)."""
import os
from pathlib import Path
import re
import subprocess
import sys
import threading
import time
import unittest
import unittest.mock
import urllib.request

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / "tests"), str(ROOT / "tests/live"), str(ROOT / "tools/live")]
from stand_ins import git  # noqa: E402
import commands  # noqa: E402
import pixels  # noqa: E402
import rooms  # noqa: E402
from test_live_workshop import PUDDLE, WorkshopCase  # noqa: E402
import wishes  # noqa: E402
import workshop  # noqa: E402

RAIN = "src/world/rain.gd"


class RoomsCase(WorkshopCase):
    def setUp(self):
        super().setUp()
        self.house = self.server.house

    def ask(self, *words, code=0):
        """As from the command line, but without starting a program each time."""
        try:
            answer = self.house.do(words[0], commands.parse(words[0], list(words[1:])))
        except workshop.REFUSALS as error:
            self.assertEqual(code, 1, error)
            return {"why": str(error)}
        self.assertEqual(code, 0, answer.data)
        return answer.data | ({"pictures": answer.pictures} if answer.pictures else {})

    def player(self, number, **more):
        """The game of this player, once it is in its room."""
        before = len(self.house.games_of(number))
        game = self.game(self.house.codes()[number], **more)
        self.until(lambda: len(self.house.games_of(number)) > before)
        return game

    def alone(self):
        """Two players, each in a room of their own."""
        self.ask("invite", "--apart")
        return self.player(1), self.player(2)

    @staticmethod
    def said_to(game):
        return [message["words"] for message in game.told if message["do"] == "say"]

    def write(self, room, new, file=PUDDLE, old="#55aa66"):
        path = self.house.rooms[room].checkout.folder / file
        path.write_text(path.read_text().replace(old, new))

    def page(self, path="/", cookie=None):
        request = urllib.request.Request(f"http://127.0.0.1:{self.port}{path}", headers={"Cookie": cookie} if cookie else {})
        with urllib.request.urlopen(request, timeout=20) as answer:
            return answer.read().decode(), answer.headers.get("Set-Cookie", "")


class Together(RoomsCase):
    def test_both_see_what_one_asks_for_and_everybody_has_the_same_rights(self):
        invited = self.ask("invite")
        self.assertRegex(invited["code"], r"^\d{4}$")
        self.assertNotEqual(invited["code"], self.server.gate.code)
        self.assertEqual((invited["player"], invited["room"]), (2, "home"))
        first, second = self.player(1), self.player(2)
        second.wait(lambda told: any(message["do"] == "choose" for message in told))
        self.assertEqual(second.take()[-1]["choices"], [["TOGETHER", "/together"], ["ALONE", "/apart"]])
        # The second player does everything that the first one can.
        for line, answer in (("/set puddle attack 12", "and is 12"), ("/changes", "attack"), ("/undo", "is undone"), ("/drop", "no open change"),
                             ("/find drops", "rain.gd"), ("/state", "the state"), ("/invite", "lets player 3 in"), ("/together", "already")):
            with self.subTest(line=line):
                second.take()
                second.say(line)
                second.wait(lambda told: told and told[-1]["do"] == "say")
                self.assertIn(answer, second.told[-1]["words"])
        self.assertEqual([message["value"] for message in first.told if message["do"] == "set"], [12, 10])
        self.write("home", "#aa55aa")
        self.assertEqual([one["took"] for one in self.ask("draw", "puddle")["shown"]], [4, 4])
        first.take()
        second.say("/keep")
        self.until(lambda: self.requests)

    def test_the_answer_goes_to_whoever_was_heard(self):
        self.ask("invite")
        first, second = self.player(1), self.player(2)
        self.house.wishes.agent_is_in(["home"])
        first.say("shorter ears")
        self.until(lambda: self.room.said)
        second.say("a green hat")
        self.until(lambda: len(self.room.said) == 2)
        for game, words, number in ((first, "shorter ears", 1), (second, "a green hat", 2)):
            heard = self.ask("listen")
            self.assertEqual((heard["said"], heard["player"]), (words, number))
            self.ask("say", f"for {number}")
            game.wait(lambda _: self.said_to(game) == [f"for {number}"])
        second.take()
        first.take()
        second.say("/go farms")
        second.wait(lambda told: any(message["do"] == "go" for message in told))
        self.assertEqual(first.told, [])

    def test_players_are_still_known_after_a_new_start(self):
        code = self.ask("invite", "--apart")["code"]
        self.ask("set", "puddle", "attack", "14", "--room", "room-2")
        again = rooms.House(self.open_room(), self.server.gate.code, workshop.Answer, workshop.Refusal)
        self.assertEqual(again.codes(), {1: self.server.gate.code, 2: code})
        self.assertEqual([change["value"] for change in again.room_of(2).changes], [14])
        self.assertEqual(again.home.changes, [])
        self.assertEqual(oct((self.work / "home/players.json").stat().st_mode & 0o777), "0o600")


class Apart(RoomsCase):
    def test_two_rooms_never_see_the_changes_of_each_other(self):
        first, second = self.alone()
        for room, color, drops, attack in (("home", "#111111", "81", "21"), ("room-2", "#222222", "82", "22")):
            self.write(room, color)
            self.ask("draw", "puddle", "--room", room)
            self.write(room, drops, RAIN, "40")
            workshop.CODE_SECONDS, seconds = 0.2, workshop.CODE_SECONDS
            self.addCleanup(setattr, workshop, "CODE_SECONDS", seconds)
            self.ask("code", "rain", "--room", room)
            self.ask("set", "puddle", "attack", attack, "--room", room)
        one, two = self.house.rooms["home"], self.house.rooms["room-2"]
        self.assertNotEqual(one.checkout.branch, two.checkout.branch)
        for own, other, game in ((("#111111", "81", 21), ("#222222", "82", 22), first), (("#222222", "82", 22), ("#111111", "81", 21), second)):
            room = one if game is first else two
            texts = [(room.checkout.folder / file).read_text() for file in (PUDDLE, RAIN)]
            for text, mine, others in zip(texts, own, other):
                self.assertIn(mine, text)
                self.assertNotIn(others, text)
            told = game.take()
            self.assertEqual([message["value"] for message in told if message["do"] == "set"], [own[2]])
            self.assertEqual([re.search(r":= (\d+)", message["source"])[1] for message in told if message.get("path", "").endswith("rain.gd")], [own[1]])
            for path, data in self.pictures(told).items():
                self.assertEqual(data, (room.checkout.folder / path).read_bytes())
            # Neither does a page, nor a game that comes later.
            number = 1 if game is first else 2
            self.page(f"/?player={number}")
            self.assertIn(own[1], self.page(f"/live/{number}/code.txt" if number > 1 else "/live/code.txt")[0])
            later = self.player(number)
            later.wait(lambda told: any(message["do"] == "set" for message in told))
            self.assertEqual([message["value"] for message in later.told if message["do"] == "set"], [own[2]])
        self.ask("drop", "--room", "home")
        self.assertEqual(second.take(), [])
        self.assertEqual({change["state"] for change in two.changes}, {"open"})
        # What is said is in the list of the own room only.
        second.say("/wishes")
        second.wait(lambda told: told)
        self.assertEqual(self.said_to(second), ["no wish is open"])

    def test_a_command_has_to_name_the_room_when_there_are_several(self):
        self.alone()
        self.assertIn("several rooms: home, room-2", self.ask("set", "puddle", "attack", "3", code=1)["why"])
        self.assertIn("no room moon", self.ask("changes", "--room", "moon", code=1)["why"])
        self.assertEqual(self.house.rooms["home"].changes + self.house.rooms["room-2"].changes, [])
        game, = self.house.games_of(2)
        self.assertEqual(self.ask("state", "--game", str(game.number))["checkout"], str(self.house.rooms["room-2"].checkout.folder))
        listed = self.ask("games")
        self.assertEqual([(room["room"], room["players"]) for room in listed["rooms"]], [("home", [1]), ("room-2", [2])])
        self.assertNotIn("checkout", listed, "there is more than one")
        os.environ["NOKOMON_LIVE_ROOM"] = "room-2"
        self.addCleanup(os.environ.pop, "NOKOMON_LIVE_ROOM")
        self.door("set", "puddle", "attack", "3")
        self.assertEqual(len(self.house.rooms["room-2"].changes), 1)

    def test_an_agent_hears_all_rooms_or_only_its_own(self):
        first, second = self.alone()
        first.say("from home")
        self.until(lambda: self.room.said)
        second.say("from the other room")
        self.until(lambda: self.house.rooms["room-2"].said)
        heard = self.door("listen", "--room", "room-2")
        self.assertEqual((heard["said"], heard["room"], heard["checkout"]),
                         ("from the other room", "room-2", str(self.house.rooms["room-2"].checkout.folder)))
        self.assertIsNone(self.ask("listen", "--room", "room-2", "--wait", "0")["said"])
        self.assertEqual(self.ask("listen")["said"], "from home")

    def test_a_player_goes_and_comes_back_and_nothing_is_lost(self):
        self.ask("invite")
        game = self.player(2, room="2.home")
        self.ask("set", "puddle", "attack", "14")
        game.say("/apart")
        game.wait(lambda _: not game.is_open)
        self.assertEqual(game.line.closed_with, (rooms.ANOTHER_PAGE, "2"))
        # A game that still holds the changes of the old room is not let in.
        stale = self.game(self.house.codes()[2], room="2.home")
        stale.wait(lambda _: not stale.is_open)
        self.assertEqual((stale.line.closed_with, stale.told), ((rooms.ANOTHER_PAGE, "2"), []))
        game = self.player(2, room="2.room-2")
        game.wait(lambda _: self.said_to(game))
        self.assertEqual([message["do"] for message in game.told], ["say"], "none of the changes from home")
        self.assertIn("alone now", self.said_to(game)[0])
        self.ask("set", "puddle", "attack", "99", "--room", "room-2")
        self.ask("together", "--player", "2")
        game = self.player(2, room="2.home")
        game.wait(lambda _: self.said_to(game))
        self.assertEqual([message["value"] for message in game.told if message["do"] == "set"], [14])
        self.ask("apart", "--player", "2")
        self.assertEqual([change["value"] for change in self.house.room_of(2).changes], [99])
        self.assertIn("which player", self.ask("apart", code=1)["why"])

    def test_no_name_or_number_of_a_player_is_in_a_branch_or_pull_request(self):
        self.alone()
        self.ask("set", "puddle", "attack", "14", "--room", "room-2")
        self.assertRegex(self.house.rooms["room-2"].checkout.branch, r"^live/[\d-]+-[0-9a-f]{4}$")
        self.assertEqual(self.ask("keep", "--room", "room-2", "--wait", "40")["keep"]["state"], "done")
        request, = self.requests
        self.assertNotRegex(request["branch"] + request["title"] + request["body"] + git(request["checkout"].folder, "log", "-3"), r"(?i)player|room-2")


class Words(unittest.TestCase):
    def test_nothing_is_a_number_too(self):
        self.assertEqual(commands.parse("go", ["farms", "--hour", "0"]), {"place": "farms", "hour": 0.0})
        self.assertEqual(commands.parse("listen", ["--wait", "0"]), {"wait": 0.0})


class Pages(RoomsCase):
    def test_every_player_has_an_own_page_and_the_device_remembers_it(self):
        self.ask("invite")
        self.assertIn("<!--/live/live_link.gd-->", self.page()[0])
        page, cookie = self.page("/?player=2")
        self.assertIn("<!--/live/2/live_link.gd-->", page)
        self.assertRegex(cookie, r"^nokomon_player=2; .*SameSite=Strict; HttpOnly")
        self.assertIn("/live/2/", self.page(cookie="nokomon_player=2")[0])
        self.assertNotIn("/live/2/", self.page("/?player=1", cookie="nokomon_player=2")[0])
        for wrong in ("/?player=9", "/?player=../2", "/?player="):
            self.assertIn("<!--/live/live_link.gd-->", self.page(wrong)[0])

    def test_the_code_of_somebody_else_leads_to_their_page(self):
        self.ask("invite")
        code = self.house.codes()[2]
        game = self.game(code, room="1.home")
        game.wait(lambda _: not game.is_open)
        self.assertEqual(game.line.closed_with, (rooms.ANOTHER_PAGE, "2"))
        # A game that is no page is told where it is.
        game = self.player(2, room="")
        game.wait(lambda told: told)
        self.assertEqual({key: game.told[0][key] for key in ("do", "room")}, {"do": "room", "room": "2.home"})

    def test_guessing_is_slow_for_all_codes_together(self):
        self.ask("invite")
        wrong = next(f"{number:04}" for number in range(10) if f"{number:04}" not in self.house.codes().values())
        for _ in range(workshop.WRONG_CODES):
            self.assertEqual(self.server.gate.let_in(wrong), (None, "wrong code"))
        self.assertIn("wait a minute", self.server.gate.let_in(self.house.codes()[2])[1])


class Device:
    """A browser: it remembers its cookie, and its game says hello as its page was made."""

    def __init__(self, case, keeps_cookies=True):
        self.case, self.cookie, self.keeps_cookies = case, None, keeps_cookies

    def load(self, path="/"):
        page, remember = self.case.page(path, self.cookie)
        if self.keeps_cookies:
            self.cookie = remember.split(";")[0]
        self.number = int(re.search(r"<!--/live/(?:(\d+)/)?live_link", page)[1] or 1)
        return self

    def play(self, code="", room=None, **more):
        """The number of the player who is let in, and how the game was closed if it was."""
        room = room or self.case.house.page_of(self.number)
        before = {id(game) for number in range(50) for game in self.case.house.games_of(number)}
        self.game = self.case.game(code, room=room, cookie=self.cookie, origin=f"http://127.0.0.1:{self.case.port}", **more)
        new = lambda: [game for number in range(50) for game in self.case.house.games_of(number) if id(game) not in before]
        self.case.until(lambda: new() or not self.game.is_open)
        return new()[0].player if new() else self.game.line.closed_with


class WithoutACode(RoomsCase):
    def setUp(self):
        super().setUp()
        self.server.proxy, self.house.no_code = "127.0.0.1", True

    def numbers(self):
        return [player["player"] for player in self.house.players]

    def test_every_new_device_is_a_player_of_its_own_and_is_asked_nothing(self):
        first, second = Device(self).load(), Device(self).load()
        self.assertEqual((first.play(), second.play()), (1, (rooms.ANOTHER_PAGE, "2")), "both pages were made for the first one")
        second.load("/?player=2")
        self.assertEqual((second.number, second.play()), (2, 2))
        third = Device(self).load()
        self.assertEqual((third.number, third.play()), (3, 3), "nobody has to begin anew if they come one after the other")
        self.ask("set", "puddle", "attack", "14")
        for device in (first, second, third):
            device.game.wait(lambda told: any(message["do"] == "set" for message in told))
            self.assertNotIn("choose", [message["do"] for message in device.game.told])
            self.assertEqual(self.house.room_of(device.number).name, "home", "they play together")
        self.assertEqual(self.numbers(), [1, 2, 3])
        second.game.say("/apart")
        second.game.wait(lambda _: not second.game.is_open)
        self.assertEqual(second.load("/?player=2").play(), 2)
        self.assertEqual(self.house.room_of(2).name, "room-2")

    def test_a_device_is_the_same_player_later_and_after_a_new_start(self):
        devices = [Device(self).load() for _ in range(2)]
        devices[0].play()
        devices[1].load()
        self.assertEqual(devices[1].play(), 2)
        for device, number in zip(devices, (1, 2)):
            self.assertEqual((device.load().number, device.play()), (number, number))
        again = rooms.House(self.open_room(), self.server.gate.code, workshop.Answer, workshop.Refusal)
        self.assertEqual([again.player_of(device.cookie.split("=")[1]) for device in devices], [1, 2])
        self.server.house = self.house = again
        self.house.no_code = True
        self.assertEqual([device.load().play() for device in devices], [1, 2])
        self.assertEqual(self.numbers(), [1, 2])

    def test_whoever_was_here_before_stays_who_they_are(self):
        # As it is in a workshop that asked for the code until now.
        del self.house.players[0]["free"]
        old, new = Device(self), Device(self)
        old.cookie = "nokomon_player=1"
        self.assertEqual((old.load().play(), new.load().play()), (1, 2))

    def test_looking_at_the_page_makes_no_player(self):
        for _ in range(3):
            self.assertEqual(Device(self).load().number, 1)
        self.assertEqual((self.numbers(), self.house.players[0]["free"]), ([1], True))

    def test_a_number_behind_the_address_goes_on_working(self):
        first, second = Device(self).load(), Device(self)
        first.play()
        second.load().play()
        own = second.cookie
        self.assertEqual(second.load("/?player=2").cookie, own, "that is who it is")
        # Two pages of different players in one browser: each stays with its own.
        tab = second.number
        self.assertEqual((second.load("/?player=1").number, second.play()), (1, 1))
        second.number = tab
        self.assertEqual(second.play(), 2)
        self.assertEqual(second.load("/?player=9").number, 1, "who does not exist is nobody")

    def test_codes_go_on_working(self):
        answer = self.house.do("invite", {"apart": True})
        invited = answer.data
        self.assertIn(f"#code={invited['code']} behind it", answer.short)
        device = Device(self).load()
        self.assertEqual(device.play(invited["code"]), (rooms.ANOTHER_PAGE, "2"))
        self.assertEqual(device.load("/?player=2").play(invited["code"]), 2)
        self.assertEqual((device.load().number, device.play()), (2, 2), "and the device is known from then on")
        # A page still holds the code of long ago. Nobody is asked for a new one.
        wrong = next(f"{number:04}" for number in range(10) if f"{number:04}" not in self.house.codes().values())
        self.assertEqual(device.play(wrong), 2)
        self.assertNotIn(None, self.house.codes().values())
        self.assertEqual(self.server.gate.let_in("None"), (None, "wrong code"))

    def test_there_are_only_so_many_new_players_in_an_hour(self):
        with unittest.mock.patch.object(rooms, "NEW_PLAYERS", 2):
            devices = [Device(self, keeps_cookies=False) for _ in range(4)]
            self.assertEqual([device.load().play() for device in devices], [1, 2, 3, 1], "then they are guests of the first")
            self.assertEqual(devices[1].play(), 2, "one that looks for the workshop again is no new one")
            late = Device(self).load()
            self.assertEqual((late.cookie, late.play()), ("nokomon_player=1", 1))
            self.assertEqual(self.numbers(), [1, 2, 3])
            with unittest.mock.patch.object(rooms, "NEW_SECONDS", 0):
                self.assertEqual(Device(self).load().play(), 4)
            self.assertEqual(late.load().play(), 1, "a guest does not lose the save an hour later")

    def test_a_game_that_is_no_page_has_a_name_of_its_own(self):
        name, other = "a" * 32, "b" * 32
        for device, number in ((name, 1), (other, 2), (name, 1)):
            game = self.game("", room="", device=device)
            game.wait(lambda told: told)
            self.assertEqual(game.told[0]["room"], f"{number}.home")
        wrong = next(f"{number:04}" for number in range(10) if f"{number:04}" not in self.house.codes().values())
        game = self.game(wrong, room="", device=name)
        game.wait(lambda _: not game.is_open)
        self.assertEqual(game.line.closed_with, (4001, "wrong code"))
        self.assertNotIn(name, str(self.house.do("games", {}).data))

    def test_what_is_guarded_stays_guarded(self):
        self.assertEqual(self.game("", origin="https://example.com").status, 403)
        with self.assertRaises(urllib.request.HTTPError) as refused:
            urllib.request.urlopen(urllib.request.Request(f"http://127.0.0.1:{self.port}/agent/games", data=b"{}"), timeout=20)
        self.addCleanup(refused.exception.close)
        self.assertEqual(refused.exception.code, 403)
        # From the computer itself, past the proxy, the code is needed as ever.
        self.server.proxy = "127.0.0.2"
        device = Device(self).load()
        self.assertEqual((device.cookie, device.play()), ("nokomon_player=1", (4001, "wrong code")))
        self.assertEqual(device.play(self.server.gate.code), 1)

    def test_the_cookie_comes_along_when_somebody_follows_a_link(self):
        self.assertRegex(self.page()[1], r"^nokomon_player=[0-9a-f]{32}; .*SameSite=Lax; HttpOnly")

    def test_with_the_option_off_everything_is_as_before(self):
        self.house.no_code = False
        device = Device(self).load()
        self.assertEqual((device.cookie, device.play()), ("nokomon_player=1", (4001, "wrong code")))
        self.assertEqual(device.play(self.server.gate.code), 1)

    def test_only_behind_a_proxy(self):
        for program in (["tools/live/workshop.py"], ["tools/live/nokomon-live", "start"]):
            for more in ([], ["--home-network"]):
                done = subprocess.run([sys.executable, *program, "--no-code", *more, "--home", str(self.work / "none")], cwd=ROOT, capture_output=True, text=True, timeout=60)
                self.assertEqual(done.returncode, 2, done.stdout)
                self.assertIn("--no-code needs --proxy", done.stderr)
        self.assertFalse((self.work / "none").exists())
        with self.assertRaises(ValueError):
            workshop.make_server(self.room, port=0, no_code=True)
        server = workshop.make_server(self.room, port=0, no_code=True, proxy="127.0.0.1")
        self.addCleanup(server.server_close)
        self.assertTrue(server.asks_no_code(("127.0.0.1", 1)))


class Wishes(RoomsCase):
    PICTURE = pixels.write(1, 1, [b"\7\7\7\xff"])

    def test_with_no_agent_the_player_is_told_and_it_waits_with_its_picture(self):
        game = self.player(1)
        game.say("the pond should be deeper")
        game.wait(lambda _: self.said_to(game))
        self.assertIn("written it down as wish 1", self.said_to(game)[0])
        game.close()
        self.until(lambda: not self.room.games)
        # The workshop ends and begins again.
        again = rooms.House(self.open_room(), self.server.gate.code, workshop.Answer, workshop.Refusal)
        self.assertEqual(again.do("wishes", {}).data["wishes"][0]["words"], "the pond should be deeper")
        heard = self.ask("listen")
        self.assertEqual((heard["said"], heard["wish"], heard["state"]), ("the pond should be deeper", 1, {"place": "pool"}))
        self.assertEqual(heard["pictures"][0], self.PICTURE)
        self.assertIn("answer 1", heard["next"])
        self.assertEqual(self.ask("listen", "--wait", "0")["open_wishes"], 1)
        self.assertFalse(self.ask("answer", "1", "it", "is", "deeper", "now")["told_now"])
        self.assertEqual(self.ask("wishes")["wishes"], [])
        game = self.player(1)
        game.wait(lambda _: self.said_to(game))
        self.assertEqual(self.said_to(game), ['Your wish "the pond should be deeper": it is deeper now'])
        game = self.player(1)
        self.ask("say", "hello")
        self.assertEqual(self.said_to(game), ["hello"], "once is enough")

    def test_what_is_too_large_is_written_down_and_answered_later(self):
        game = self.player(1)
        with_agent = threading.Thread(target=lambda: self.ask("listen", "--wait", "20"))
        with_agent.start()
        self.until(lambda: self.house.wishes._seen)
        game.say("a new town")
        with_agent.join()
        self.ask("say", "Understood.")
        self.assertEqual(self.ask("later", "--why", "it needs new drawings")["wish"], 1)
        self.assertIn("written it down as wish 1: it needs new drawings", self.said_to(game)[-1])
        shown = self.ask("wishes", "1")
        self.assertEqual((shown["words"], shown["why"], shown["state"]), ("a new town", "it needs new drawings", {"place": "pool"}))
        self.assertEqual(shown["pictures"][0], self.PICTURE)
        self.assertTrue(self.ask("answer", "1", "it", "is", "begun")["told_now"])
        self.assertIn("it is begun", self.said_to(game)[-1])
        self.assertIn("answered already", self.ask("later", "1", code=1)["why"])
        self.assertIn("no wish 7", self.ask("answer", "7", "x", code=1)["why"])

    def test_what_an_agent_heard_and_then_left_is_given_to_the_next(self):
        game = self.player(1)
        self.house.wishes.agent_is_in(["home"])
        for words in ("first", "second"):
            game.say(words)
            self.until(lambda: self.room.said and self.room.said[-1]["words"] == words)
        self.assertEqual(self.do("listen", wait=0).data["said"], "first")
        self.do("say", words="yes")
        self.assertEqual(self.do("listen", wait=0).data["said"], "second")
        self.assertIsNone(self.do("listen", wait=0).data["said"], "it may still be at work")
        wishes.AGAIN_SECONDS, seconds = -1, wishes.AGAIN_SECONDS
        self.addCleanup(setattr, wishes, "AGAIN_SECONDS", seconds)
        self.assertEqual(self.do("listen", wait=0).data["said"], "second")
        self.assertIsNone(self.do("listen", wait=0).data["said"])
        self.assertEqual([said["words"] for said in self.house.wishes.open()], ["second"], "twice for nothing: it is a wish")

    def test_an_agent_that_falls_silent_is_noticed(self):
        game = self.player(1)
        wishes.AWAY_SECONDS, seconds = 0.6, wishes.AWAY_SECONDS
        self.addCleanup(setattr, wishes, "AWAY_SECONDS", seconds)
        self.do("changes")
        game.say("anybody?")
        time.sleep(0.2)
        self.assertEqual(self.said_to(game), [])
        game.wait(lambda _: self.said_to(game))
        self.assertIn("Nobody is here", self.said_to(game)[0])

    def test_an_agent_on_the_way_is_waited_for(self):
        game = self.player(1)
        self.assertIsNone(self.house.do("games", {}).data["agent_away"])
        self.house.do("coming", {"answer": "yes"})
        self.assertIsNone(self.house.do("games", {}).data["agent_away"], "whoever brings one is none")
        game.say("anybody?")
        game.wait(lambda _: self.said_to(game))
        self.assertIn("Someone is coming", self.said_to(game)[0])
        self.assertEqual(self.house.do("games", {}).data["unheard"], 1)
        self.assertEqual(self.house.wishes.open(), [], "it is no wish yet, but the next thing to hear")
        self.assertEqual(self.do("listen", wait=0).data["said"], "anybody?")
        self.assertLess(self.house.do("games", {}).data["agent_away"], 5)
        self.assertNotIn("unheard", self.house.do("games", {}).data)
        wishes.AWAY_SECONDS, seconds = 0, wishes.AWAY_SECONDS
        self.addCleanup(setattr, wishes, "AWAY_SECONDS", seconds)
        self.house.do("coming", {"answer": "no"})
        game.say("and now?")
        game.wait(lambda _: any("Nobody is here" in words for words in self.said_to(game)))
        self.assertEqual([one["words"] for one in self.house.wishes.open()], ["and now?"])

    def test_what_is_said_is_private_and_a_broken_picture_does_not_lose_it(self):
        game = self.player(1)
        self.house.wishes.agent_is_in(["home"])
        game.send({"said": {"words": "quietly said"}, "png": "x", "state": {}})
        self.until(lambda: self.room.said)
        game.say("another one")
        self.until(lambda: len(self.room.said) == 2)
        for path in (self.work / "home/said.json", *(self.work / "home/said").iterdir()):
            self.assertEqual(path.stat().st_mode & 0o77, 0, path)
        self.assertIn("quietly said", (self.work / "home/said.json").read_text())
        self.do("set", file="puddle", property="attack", value="5")
        self.assertNotIn("quietly", git(self.checkout, "log", "--format=%B") + git(self.checkout, "status", "--porcelain"))


if __name__ == "__main__":
    unittest.main()
