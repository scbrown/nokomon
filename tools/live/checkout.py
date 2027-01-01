"""The checkout of the workshop: a git worktree on a branch of its own, one commit for each change."""
import io
import itertools
import os
from pathlib import Path
import re
import subprocess
import tarfile

GEN = "assets/gen/"
# Whoever has the workshop may pass its patches on, so these name nobody. The environment wins over every configuration,
# also over that of the project.
NOBODY = {f"GIT_{who}_{what}": value for who in ("AUTHOR", "COMMITTER")
          for what, value in (("NAME", "Nokomon workshop"), ("EMAIL", "workshop@localhost"))}
# Nothing of the computer or of its owner is read, and no program of theirs runs.
NO_CONFIGURATION = {"GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_SYSTEM": "/dev/null"}
NO_PROGRAMS = {"core.hooksPath": "/dev/null", "commit.gpgsign": "false"}
# Git reads these two of the owner without any configuration, and a third one of the computer.
NO_HABITS = {"core.excludesFile": "/dev/null", "core.attributesFile": "/dev/null"}
# Where the workshop has its checkouts, in its own folder.
OWN = ("checkout", "keep", "rooms/*/checkout", "rooms/*/keep", "isolated/*/checkout")


class GitError(Exception):
    pass


class GitFailed(GitError):
    """What git itself says when it does not do something."""


class Checkout:
    """An agent may write in the folder, and nothing that it writes there may lead git or the workshop out of it."""

    def __init__(self, folder, store=None):
        # `store` is where git keeps what belongs to the folder. It is not looked up in the folder again.
        self.folder, self.store = Path(folder).resolve(), store

    def git(self, *arguments, ok=(0,), raw=False, index=None, given=None, far=False):
        """`far` is for what reaches the project on another computer. Only that reads the configuration of whoever runs the
        workshop: their passwords, proxies and short names of addresses are there."""
        environment = os.environ | NOBODY | {"GIT_ATTR_NOSYSTEM": "1"} | ({} if far else NO_CONFIGURATION) | ({"GIT_INDEX_FILE": str(index)} if index else {})
        for name in ("GIT_DIR", "GIT_WORK_TREE", *(() if index else ("GIT_INDEX_FILE",))):
            environment.pop(name, None)
        if self.store:
            environment |= {"GIT_DIR": str(self.store), "GIT_WORK_TREE": str(self.folder)}
        # That the project may belong to another user stands in the configuration, too. The workshop itself comes from there.
        settings, count = NO_PROGRAMS | NO_HABITS | {"safe.directory": self.folder.as_posix()}, int(environment.get("GIT_CONFIG_COUNT") or 0)
        for number, (name, value) in enumerate(settings.items(), count):
            environment |= {f"GIT_CONFIG_KEY_{number}": name, f"GIT_CONFIG_VALUE_{number}": value}
        environment["GIT_CONFIG_COUNT"] = str(count + len(settings))
        done = subprocess.run(["git", "-C", str(self.folder), *arguments], capture_output=True, env=environment,
                              **({"stdin": subprocess.DEVNULL} if given is None else {"input": given}))
        if done.returncode not in ok:
            said = (done.stderr or done.stdout).decode(errors="replace").strip()
            raise GitFailed(f"git {arguments[0]}: {said[-600:]}")
        return done.stdout if raw else done.stdout.decode().strip()

    @classmethod
    def beside(cls, project, folder, branch, base, without=()):
        """The worktree in this folder. It is made anew only if there is none, and then without the files of the
        folders in `without`: git knows of them, but they take neither time nor room. `branch` is a new one, or None."""
        folder = Path(folder)
        if not (folder / ".git").exists():
            project.git("worktree", "prune")
            folder.parent.mkdir(parents=True, exist_ok=True)
            project.git("worktree", "add", *(["--no-checkout"] if without else []), *(["-b", branch] if branch else ["--detach"]), str(folder), base)
        store = Path((folder / ".git").read_text().strip().removeprefix("gitdir: ")).resolve()
        shared = Path(project.git("rev-parse", "--path-format=absolute", "--git-common-dir")).resolve()
        if store.parent != shared / "worktrees":
            raise GitError(f"{folder} is no worktree of {project.folder}")
        checkout = cls(folder, store)
        if without and not (store / "index").exists():
            checkout.git("read-tree", "HEAD")
            if left_out := checkout.git("ls-files", "-z", "--", *without).split("\0")[:-1]:
                checkout.git("update-index", "--skip-worktree", "-z", "--stdin", given="\0".join(left_out).encode())
            checkout.git("checkout-index", "--all", "--quiet")
        return checkout

    def take_along(self, home):
        """Once the folder of the workshop was moved, git takes the checkouts in it for gone, and forgets all of them as soon as
        one room is closed. So it is told where they are now. Only the note of git on such a checkout is written: `git worktree
        repair` would change every other worktree of the project as well, and what is now in the place of one."""
        home = Path(home).resolve()
        worktrees = Path(self.git("rev-parse", "--path-format=absolute", "--git-common-dir")).resolve() / "worktrees"
        for link in (link for own in OWN for link in sorted(home.glob(f"{own}/.git"))):
            try:
                store = self._store_of(link)
                if link.resolve() != link or store.parent != worktrees:
                    continue
                inside, note = link.relative_to(home).parts, store / "gitdir"
                known = store / note.read_text(encoding="utf-8").strip()
                # It has the same place in the folder as before, or it is not the one that git means.
                if known.parts[-len(inside):] != inside or self._is_at(known, store):
                    continue
                new = store / "gitdir.new"
                new.write_text(f"{link.as_posix()}\n", encoding="utf-8")
                new.replace(note)
            except (OSError, ValueError):
                pass  # Whoever opens it says what is wrong with it.

    @staticmethod
    def _store_of(link):
        return (link.parent / link.read_text(encoding="utf-8").strip().removeprefix("gitdir: ")).resolve()

    @classmethod
    def _is_at(cls, link, store):
        """Whether the worktree that belongs to this store is still there. Something else may be in its place by now."""
        try:
            return cls._store_of(link) == store
        except (FileNotFoundError, NotADirectoryError, IsADirectoryError, ValueError):
            return False

    def new_branch(self, name, commit):
        """A branch that nobody has yet, with this name or a number behind it: two rooms may ask in the same second."""
        for number in itertools.count(1):
            branch = name if number == 1 else f"{name}-{number}"
            try:
                self.git("branch", "--no-track", branch, commit)
                return branch
            except GitError:
                if not self.git("branch", "--list", branch):
                    raise

    @property
    def head(self):
        return self.git("rev-parse", "HEAD")

    @property
    def branch(self):
        return self.git("rev-parse", "--abbrev-ref", "HEAD")

    def dirty(self, *paths):
        """What is changed in the folder, or in these parts of it, and not committed, as paths from its root. The
        first time git reads every file of a new checkout for it, which can take long."""
        lines = self.git("status", "--porcelain", "-z", "--no-renames", "--untracked-files=all", "--", *paths, raw=True).decode().split("\0")
        return [line[3:] for line in lines if line]

    def text_at(self, commit, path):
        """The bytes of a file in a commit, or None."""
        try:
            return self.git("cat-file", "blob", f"{commit}:{path}", raw=True)
        except GitError:
            return None

    def texts_at(self, commit, paths):
        """{path: bytes or None} of several files in a commit, with one call of git."""
        paths, result, place = list(paths), {}, 0
        packed = self.git("cat-file", "--batch", raw=True, given="".join(f"{commit}:{path}\n" for path in paths).encode())
        for path in paths:
            line, place = packed[place:packed.index(b"\n", place)], packed.index(b"\n", place) + 1
            if line.endswith(b" missing"):
                result[path] = None
                continue
            size = int(line.rsplit(b" ", 1)[1])
            result[path], place = packed[place:place + size], place + size + 1
        return result

    def find(self, name, folder, ending, fits=lambda path: True):
        """A file by its path, by the end of its path, or by its name alone; never outside `folder`.
        Of several with this name the ones count that `fits` says yes to."""
        name = name.removeprefix("res://")
        path = Path(name) if os.path.isabs(name) else self.folder / name
        if not path.is_file() and not os.path.isabs(name) and ".." not in Path(name).parts:
            wanted = "/" + (name if name.endswith(ending) else name + ending)
            found = [one.relative_to(self.folder).as_posix() for one in sorted((self.folder / folder).rglob("*" + ending))]
            found = [one for one in found if one.endswith(wanted)]
            if len(found) > 1:
                found = [one for one in found if fits(one)] or found
            if len(found) > 1:
                raise GitError(f"{name} can be {' or '.join(found)}")
            path = self.folder / found[0] if found else path
        path = path.resolve()
        if not path.is_relative_to(self.folder):
            raise GitError(f"{name} is not in the checkout of the workshop. Change the file in {self.folder}")
        inside = path.relative_to(self.folder).as_posix()
        if not path.is_file():
            raise GitError(f"there is no {inside}")
        if not inside.startswith(folder + "/") or not inside.endswith(ending):
            raise GitError(f"{inside} is not a {ending} file in {folder}/")
        return inside

    def write(self, files):
        for path, data in files.items():
            target = self.folder / path
            if not target.parent.resolve().is_relative_to(self.folder):
                raise GitError(f"{path} leads out of the checkout")
            if data is None or target.is_symlink():
                target.unlink(missing_ok=True)
            if data is not None:
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(data)

    def commit(self, paths, message):
        """Commit these paths and nothing else that lies changed in the folder."""
        self.git("add", "--all", "--", *paths)
        self.git("commit", "--quiet", "--message", message, "--only", "--", *paths)
        return self.head

    def with_change(self, commit, back=False):
        """What the files are with one commit taken back, or taken over: {path: bytes or None}.

        Nothing in the folder is touched. Generated files on which two changes meet are left
        to be drawn anew; anything else on which they meet is refused.
        """
        base, other = (commit, f"{commit}^") if back else (f"{commit}^", commit)
        words = self.git("merge-tree", "--write-tree", "--name-only", "-z", "--no-messages", f"--merge-base={base}", "HEAD", other, ok=(0, 1))
        tree, *meet = [word for word in words.split("\0") if word]
        meet = [path for path in meet if not path.startswith(GEN)]
        if meet:
            raise GitError(f"another change touches the same place in {', '.join(sorted(set(meet)))}")
        paths = self.git("diff", "--name-only", "--no-renames", "-z", "HEAD", tree).split("\0")
        return {path: self.text_at(tree, path) for path in paths if path}

    def copy_of(self, paths, folder, commit="HEAD"):
        """Write these paths, as they are in a commit, into a folder."""
        packed = self.git("archive", "--format=tar", commit, "--", *paths, raw=True)
        with tarfile.open(fileobj=io.BytesIO(packed)) as files:
            files.extractall(folder, filter="data")

    def repository(self):
        """"owner/name" on GitHub, or None."""
        address = self.git("remote", "get-url", "origin", ok=(0, 2, 128), far=True)
        found = re.search(r"github\.com[:/]([\w.-]+/[\w.-]+?)(?:\.git)?$", address)
        return found[1] if found else None
