"""Headless browser checks that need neither a desktop nor a web export."""
import ast
import queue
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

TOOLS = Path(__file__).resolve().parent / "tools"
sys.path.insert(0, str(TOOLS))
import smoke_build  # noqa: E402


class Chrome(unittest.TestCase):
    def test_every_chrome_launch_uses_a_disposable_password_store(self):
        # Inspect individual argument lists, so one correct launch cannot hide another.
        found = set()
        for path in TOOLS.rglob("*.py"):
            tree = ast.parse(path.read_text(encoding="utf-8"))
            for node in ast.walk(tree):
                if isinstance(node, (ast.List, ast.Tuple)):
                    words = {part.value for part in ast.walk(node) if isinstance(part, ast.Constant)}
                    if not words.intersection({"CHROME", "google-chrome", "chromium", "--remote-debugging-pipe"}):
                        continue
                    found.add("command")
                elif isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute) and node.func.attr == "launch":
                    if isinstance(node.func.value, ast.Name) and node.func.value.id == "self":
                        continue  # Native game builds.
                    args = next((kw.value for kw in node.keywords if kw.arg == "args"), None)
                    if isinstance(args, ast.IfExp):
                        args = args.body
                    words = ast.literal_eval(args) if args else []
                    found.add("playwright")
                else:
                    continue
                with self.subTest(tool=path.name, line=node.lineno):
                    self.assertIn("--password-store=basic", words)
        self.assertEqual(found, {"command", "playwright"})

    def test_navigation_timeout_reports_only_the_current_navigation(self):
        game = smoke_build.WebGame.__new__(smoke_build.WebGame)
        game.next_id = 0
        game.session = game.commands = None
        game.results = queue.Queue()

        def events(*_):
            for name in ("Network.requestWillBeSent", "Network.responseReceived", "Page.frameStartedLoading"):
                game._receive({"method": name, "params": {}})

        with patch.object(smoke_build, "TIMEOUT", 0), patch.object(smoke_build.os, "write") as write:
            write.side_effect = events
            with self.assertRaisesRegex(smoke_build.Failure, "last network event: Network.responseReceived"):
                game._send("Page.navigate")
            write.side_effect = None
            with self.assertRaisesRegex(smoke_build.Failure, "no network event.*password store"):
                game._send("Page.navigate")


if __name__ == "__main__":
    unittest.main()
