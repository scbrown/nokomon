#!/usr/bin/env python3
"""Several players in the live workshop: rooms, codes, saves and wishes (standard library only)."""
import base64
import json
import os
from pathlib import Path
import re
import sys
import threading
import time
import unittest
import urllib.request

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / "tests"), str(ROOT / "tests/live"), str(ROOT / "tools/live")]
from stand_ins import git  # noqa: E402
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

    def player(self, number, **more):
        """The game of this player, once it is in its room."""
        before = len(self.house.games_of(number))
        game = self.game(self.house.codes()[number], **more)
        self.until(lambda: len(self.house.games_of(number)) > before)
        return game

    def alone(self):
        """Two players, each in a room of their own."""
        self.door("invite", "--apart")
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
        invited = self.door("invite")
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
        self.assertEqual([one["took"] for one in self.door("draw", "puddle")["shown"]], [4, 4])
        first.take()
        second.say("/keep")
        self.until(lambda: self.requests)

    def test_the_answer_goes_to_whoever_was_heard(self):
        self.door("invite")
        first, second = self.player(1), self.player(2)
        self.house.wishes.agent_is_in(["home"])
        first.say("shorter ears")
        self.until(lambda: self.room.said)
        second.say("a green hat")
        self.until(lambda: len(self.room.said) == 2)
        for game, words, number in ((first, "shorter ears", 1), (second, "a green hat", 2)):
            heard = self.door("listen")
            self.assertEqual((heard["said"], heard["player"]), (words, number))
            self.door("say", f"for {number}")
            game.wait(lambda _: self.said_to(game) == [f"for {number}"])
        second.take()
        first.take()
        second.say("/go farms")
        second.wait(lambda told: any(message["do"] == "go" for message in told))
        self.assertEqual(first.told, [])

    def test_players_are_still_known_after_a_new_start(self):
        code = self.door("invite", "--apart")["code"]
        self.door("set", "puddle", "attack", "14", "--room", "room-2")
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
            self.door("draw", "puddle", "--room", room)
            self.write(room, drops, RAIN, "40")
            workshop.CODE_SECONDS, seconds = 0.2, workshop.CODE_SECONDS
            self.addCleanup(setattr, workshop, "CODE_SECONDS", seconds)
            self.door("code", "rain", "--room", room)
            self.door("set", "puddle", "attack", attack, "--room", room)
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
        self.door("drop", "--room", "home")
        self.assertEqual(second.take(), [])
        self.assertEqual({change["state"] for change in two.changes}, {"open"})
        # What is said is in the list of the own room only.
        second.say("/wishes")
        second.wait(lambda told: told)
        self.assertEqual(self.said_to(second), ["no wish is open"])

    def test_a_command_has_to_name_the_room_when_there_are_several(self):
        self.alone()
        self.assertIn("several rooms: home, room-2", self.door("set", "puddle", "attack", "3", code=1)["why"])
        self.assertIn("no room moon", self.door("changes", "--room", "moon", code=1)["why"])
        self.assertEqual(self.house.rooms["home"].changes + self.house.rooms["room-2"].changes, [])
        game, = self.house.games_of(2)
        self.assertEqual(self.door("state", "--game", str(game.number))["checkout"], str(self.house.rooms["room-2"].checkout.folder))
        listed = self.door("games")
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
        self.assertIsNone(self.door("listen", "--room", "room-2", "--wait", "0")["said"])
        self.assertEqual(self.door("listen")["said"], "from home")

    def test_a_player_goes_and_comes_back_and_nothing_is_lost(self):
        self.door("invite")
        game = self.player(2, room="2.home")
        self.door("set", "puddle", "attack", "14")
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
        self.door("set", "puddle", "attack", "99", "--room", "room-2")
        self.door("together", "--player", "2")
        game = self.player(2, room="2.home")
        game.wait(lambda _: self.said_to(game))
        self.assertEqual([message["value"] for message in game.told if message["do"] == "set"], [14])
        self.door("apart", "--player", "2")
        self.assertEqual([change["value"] for change in self.house.room_of(2).changes], [99])
        self.assertIn("which player", self.door("apart", code=1)["why"])

    def test_no_name_or_number_of_a_player_is_in_a_branch_or_pull_request(self):
        self.alone()
        self.door("set", "puddle", "attack", "14", "--room", "room-2")
        self.assertRegex(self.house.rooms["room-2"].checkout.branch, r"^live/[\d-]+-[0-9a-f]{4}$")
        self.assertEqual(self.door("keep", "--room", "room-2", "--wait", "40")["keep"]["state"], "done")
        request, = self.requests
        self.assertNotRegex(request["branch"] + request["title"] + request["body"] + git(request["checkout"].folder, "log", "-3"), r"(?i)player|room-2")


class Pages(RoomsCase):
    def test_every_player_has_an_own_page_and_the_device_remembers_it(self):
        self.door("invite")
        self.assertIn("<!--/live/live_link.gd-->", self.page()[0])
        page, cookie = self.page("/?player=2")
        self.assertIn("<!--/live/2/live_link.gd-->", page)
        self.assertRegex(cookie, r"^nokomon_player=2; .*SameSite=Strict; HttpOnly")
        self.assertIn("/live/2/", self.page(cookie="nokomon_player=2")[0])
        self.assertNotIn("/live/2/", self.page("/?player=1", cookie="nokomon_player=2")[0])
        for wrong in ("/?player=9", "/?player=../2", "/?player="):
            self.assertIn("<!--/live/live_link.gd-->", self.page(wrong)[0])

    def test_the_code_of_somebody_else_leads_to_their_page(self):
        self.door("invite")
        code = self.house.codes()[2]
        game = self.game(code, room="1.home")
        game.wait(lambda _: not game.is_open)
        self.assertEqual(game.line.closed_with, (rooms.ANOTHER_PAGE, "2"))
        # A game that is no page is told where it is.
        game = self.player(2, room="")
        game.wait(lambda told: told)
        self.assertEqual({key: game.told[0][key] for key in ("do", "room")}, {"do": "room", "room": "2.home"})

    def test_guessing_is_slow_for_all_codes_together(self):
        self.door("invite")
        wrong = next(f"{number:04}" for number in range(10) if f"{number:04}" not in self.house.codes().values())
        for _ in range(workshop.WRONG_CODES):
            self.assertEqual(self.server.gate.let_in(wrong), (None, "wrong code"))
        self.assertIn("wait a minute", self.server.gate.let_in(self.house.codes()[2])[1])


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
        heard = self.door("listen")
        self.assertEqual((heard["said"], heard["wish"], heard["state"]), ("the pond should be deeper", 1, {"place": "pool"}))
        self.assertEqual(Path(heard["look_at"][0]).read_bytes(), self.PICTURE)
        self.assertIn("answer 1", heard["next"])
        self.assertEqual(self.door("listen", "--wait", "0")["open_wishes"], 1)
        self.assertFalse(self.door("answer", "1", "it", "is", "deeper", "now")["told_now"])
        self.assertEqual(self.door("wishes")["wishes"], [])
        game = self.player(1)
        game.wait(lambda _: self.said_to(game))
        self.assertEqual(self.said_to(game), ['Your wish "the pond should be deeper": it is deeper now'])
        game = self.player(1)
        self.door("say", "hello")
        self.assertEqual(self.said_to(game), ["hello"], "once is enough")

    def test_what_is_too_large_is_written_down_and_answered_later(self):
        game = self.player(1)
        with_agent = threading.Thread(target=lambda: self.door("listen", "--wait", "20"))
        with_agent.start()
        self.until(lambda: self.house.wishes._seen)
        game.say("a new town")
        with_agent.join()
        self.door("say", "Understood.")
        self.assertEqual(self.door("later", "--why", "it needs new drawings")["wish"], 1)
        self.assertIn("written it down as wish 1: it needs new drawings", self.said_to(game)[-1])
        shown = self.door("wishes", "1")
        self.assertEqual((shown["words"], shown["why"], shown["state"]), ("a new town", "it needs new drawings", {"place": "pool"}))
        self.assertEqual(Path(shown["look_at"][0]).read_bytes(), self.PICTURE)
        self.assertTrue(self.door("answer", "1", "it", "is", "begun")["told_now"])
        self.assertIn("it is begun", self.said_to(game)[-1])
        self.assertIn("answered already", self.door("later", "1", code=1)["why"])
        self.assertIn("no wish 7", self.door("answer", "7", "x", code=1)["why"])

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
