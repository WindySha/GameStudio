#!/usr/bin/env python3
"""The list of games, and what has to be built.

A game is any folder at the top of the repository with a game.json in it. Everything else
(the build matrix, the releases, the website, the table in README.md) follows from that, so
adding a game never means editing a workflow.

    ci/games.py list                 the games, one per line
    ci/games.py check                is every game set up correctly?
    ci/games.py get <folder> <key>   one value: name, title, version or build
    ci/games.py readme               rewrite the table of games in README.md
    ci/games.py plan [...]           what the workflow should build, as JSON

The version of a game is config/version in its project.godot, and nowhere else. The build
number is the number of commits that touched the game: it only ever goes up, so Android
accepts every new package as an update.
"""
import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PRESETS = ("Android", "macOS", "Linux", "Web")
# What export.sh leaves in the output folder for every game: <name><suffix>.
PACKAGES = ("-android.apk", "-macos.zip", "-linux-x86_64.tar.gz", "-web.zip")

# A change in one of these changes the packages of every game.
SHARED = ("ci/godot_version", "ci/export.sh", "ci/install_godot.sh", "ci/signing_cert.sha256")
# These parts of a game's folder do not end up in its packages.
NOT_PACKAGED = ("docs", "tools", "README.md", "game.json", ".gitignore")

README_BEGIN = "<!-- games:begin (ci/games.py readme) -->"
README_END = "<!-- games:end -->"


class Problem(Exception):
    pass


def git(*args):
    return subprocess.run(
        ("git", "-C", str(ROOT)) + args, check=True, stdout=subprocess.PIPE
    ).stdout.decode().strip()


def godot_value(text, key):
    """The value of a quoted setting in project.godot or export_presets.cfg."""
    found = re.search(r'^%s="(.*)"\s*$' % re.escape(key), text, re.M)
    return found.group(1) if found else ""


class Game:
    def __init__(self, folder):
        self.path = ROOT / folder
        self.folder = folder
        try:
            self.info = json.loads((self.path / "game.json").read_text(encoding="utf-8"))
        except ValueError as error:
            raise Problem("%s/game.json: %s" % (folder, error))
        project = self.path / "project.godot"
        text = project.read_text(encoding="utf-8") if project.is_file() else ""
        self.name = self.info.get("name", "")
        self.title = godot_value(text, "config/name")
        self.version = godot_value(text, "config/version")

    def problems(self):
        found = []
        if not re.fullmatch(r"[A-Za-z][A-Za-z0-9]*", self.name):
            found.append('game.json: "name" must be letters and digits, like StarCatcher')
        for key in ("age", "summary", "story", "controls", "screenshot", "screenshot_alt"):
            if not isinstance(self.info.get(key), str) or not self.info[key].strip():
                found.append('game.json: "%s" is missing' % key)
        if not isinstance(self.info.get("order"), int):
            found.append('game.json: "order" must be a number')
        if not isinstance(self.info.get("tags"), list) or not self.info["tags"]:
            found.append('game.json: "tags" must be a list of short texts')
        button = self.info.get("button")
        if not isinstance(button, dict):
            button = {}
        for key in ("color", "hover", "text"):
            if not re.fullmatch(r"#[0-9a-fA-F]{6}", str(button.get(key, ""))):
                found.append('game.json: "button" needs "%s", a color like #35b46a' % key)
        if self.info.get("screenshot") and not (self.path / self.info["screenshot"]).is_file():
            found.append("game.json: there is no picture %s" % self.info["screenshot"])
        if not self.title:
            found.append("project.godot: config/name (the title of the game) is missing")
        if not re.fullmatch(r"\d+(\.\d+){1,3}", self.version):
            found.append("project.godot: config/version must look like 1.0.0")
        presets = self.presets()
        for preset in PRESETS:
            if preset not in presets:
                found.append('export_presets.cfg: there is no preset named "%s"' % preset)
        if not self.android_id():
            found.append("export_presets.cfg: package/unique_name is missing")
        # Left empty, they follow config/version. Filled in, they would disagree sooner or later.
        for key in ("version/name", "application/short_version", "application/version"):
            if godot_value(self.presets_text(), key):
                found.append("export_presets.cfg: leave %s empty, it follows config/version" % key)
        return ["%s/%s" % (self.folder, problem) for problem in found]

    def presets_text(self):
        file = self.path / "export_presets.cfg"
        return file.read_text(encoding="utf-8") if file.is_file() else ""

    def presets(self):
        return re.findall(r'^name="(.*)"\s*$', self.presets_text(), re.M)

    def android_id(self):
        return godot_value(self.presets_text(), "package/unique_name")

    def inputs(self):
        """Git paths of everything that ends up in the packages of this game."""
        skipped = [":(exclude)%s/%s" % (self.folder, part) for part in NOT_PACKAGED]
        return [self.folder, *SHARED, *skipped]

    def commit_count(self):
        return int(git("rev-list", "--count", "HEAD", "--", *self.inputs()))

    def changed_since(self, commit):
        done = subprocess.run(
            ("git", "-C", str(ROOT), "diff", "--quiet", commit, "HEAD", "--", *self.inputs()))
        if done.returncode > 1:
            raise Problem("git cannot compare %s with HEAD" % commit)
        return done.returncode == 1

    def packages(self):
        return [self.name + suffix for suffix in PACKAGES]


def all_games():
    games = [Game(file.parent.name) for file in ROOT.glob("*/game.json")]
    return sorted(games, key=lambda game: (game.info.get("order", 0), game.folder))


def check(games):
    found = [problem for game in games for problem in game.problems()]
    for label, value in (("name", lambda g: g.name.lower()), ("package/unique_name", Game.android_id)):
        seen = {}
        for game in games:
            other = seen.setdefault(value(game), game.folder)
            if other != game.folder:
                found.append("%s and %s have the same %s" % (other, game.folder, label))
    if not games:
        found.append("no games: no folder has a game.json")
    if found:
        raise Problem("\n".join(found))


# --- releases -----------------------------------------------------------------------------

def release_tag(name, version, build):
    return "%s-v%s-build%d" % (name, version, build)


def fetch_releases(repository):
    """Every published release, newest first."""
    lines = subprocess.run(
        ("gh", "api", "--paginate", "repos/%s/releases?per_page=100" % repository, "--jq",
         ".[] | select(.draft | not) | {tag: .tag_name, body, published_at, "
         "assets: [.assets[] | {name, size, digest, updated_at}]}"),
        check=True, stdout=subprocess.PIPE).stdout.decode().splitlines()
    return [json.loads(line) for line in lines if line.strip()]


def newest_release(name, releases):
    """The release of this game with the highest build number, or None."""
    best = None
    for release in releases:
        found = re.fullmatch(r"%s-v([\d.]+)-build(\d+)" % re.escape(name), release["tag"])
        if found and (best is None or int(found.group(2)) > best["build"]):
            best = dict(release, version=found.group(1), build=int(found.group(2)))
    return best


# --- plan ---------------------------------------------------------------------------------

def tag_commit(tag):
    done = subprocess.run(
        ("git", "-C", str(ROOT), "rev-parse", "--verify", "--quiet", "refs/tags/%s^{commit}" % tag),
        stdout=subprocess.PIPE)
    return done.stdout.decode().strip()


def plan(games, base, releases, wanted):
    """Which games to build, and why.

    With base (a pull request): the games that differ from that commit; all of them if the
    build scripts differ, because then the scripts are what needs trying out.
    Otherwise: the games that differ from their own newest release. A build that failed or was
    cancelled leaves no release behind, so the next run picks that game up again.
    """
    by_folder = {game.folder: game for game in games}
    forced = set(by_folder) if wanted == ["all"] else set(wanted)
    unknown = forced - set(by_folder)
    if unknown:
        raise Problem("no such game: %s (there are: %s)"
                      % (", ".join(sorted(unknown)), ", ".join(by_folder)))
    scripts_changed = bool(base) and bool(
        git("diff", "--name-only", base, "HEAD", "--", "ci", ".github/workflows/build.yml"))

    result = []
    for game in games:
        build, reason = game.commit_count(), ""
        last = newest_release(game.name, releases)
        if base:
            if scripts_changed:
                reason = "打包脚本有改动"
            elif game.changed_since(base):
                reason = "游戏有改动"
        else:
            commit = tag_commit(last["tag"]) if last else ""
            if not last:
                reason = "还没有发布过"
            elif not commit or game.changed_since(commit):
                reason = "%s 之后有改动" % last["tag"]
                build = max(build, last["build"] + 1)
            else:
                build = last["build"]
                if game.folder in forced:
                    reason = "手动要求重新打包"
        note = reason or "没有改动，不用重新打包"
        print("%s（%s）：%s" % (game.title, game.folder, note), file=sys.stderr)
        if reason:
            result.append({
                "folder": game.folder, "name": game.name, "title": game.title,
                "version": game.version, "build": build,
                "tag": release_tag(game.name, game.version, build),
                "previous": last["tag"] if last else "",
            })
    return result


# --- README -------------------------------------------------------------------------------

def readme_text(games, repository):
    owner, repo = repository.split("/")
    site = "https://%s.github.io/%s" % (owner.lower(), repo)
    latest = "https://github.com/%s/releases/latest/download" % repository
    lines = [README_BEGIN, "", "| | 游戏 | 玩法 | 在线玩和下载 |", "| --- | --- | --- | --- |"]
    for game in games:
        lines.append(
            '| <img src="%s/%s" width="240" alt="%s"> | **[%s](%s/)**<br>%s | %s '
            "| [在线玩](%s/%s/)<br>[Android](%s/%s)<br>[Mac](%s/%s)<br>[Linux](%s/%s) |" % (
                game.folder, game.info["screenshot"], game.title, game.title, game.folder,
                game.info["age"], game.info["summary"], site, game.name,
                latest, game.packages()[0], latest, game.packages()[1], latest, game.packages()[2]))
    lines += ["", README_END]
    text = (ROOT / "README.md").read_text(encoding="utf-8")
    start, end = text.find(README_BEGIN), text.find(README_END)
    if start < 0 or end < start:
        raise Problem("README.md: the games:begin / games:end marks are missing")
    return text[:start] + "\n".join(lines) + text[end + len(README_END):]


def main():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("list")
    commands.add_parser("check")
    get = commands.add_parser("get")
    get.add_argument("folder")
    get.add_argument("key", choices=("name", "title", "version", "build"))
    readme = commands.add_parser("readme")
    readme.add_argument("--check", action="store_true", help="only tell whether it is up to date")
    planner = commands.add_parser("plan")
    planner.add_argument("--base", default="", help="compare with this commit, not with releases")
    planner.add_argument("--games", default="", help='folders to build in any case, or "all"')
    planner.add_argument("--releases", help="read the releases from this JSON file, not from GitHub")
    args = parser.parse_args()
    repository = os.environ.get("GITHUB_REPOSITORY", "WindySha/GameStudio")

    if args.command == "get":
        if not (ROOT / args.folder / "game.json").is_file():
            raise Problem("no game in %s (game.json is missing)" % args.folder)
        game = Game(args.folder)
        print(game.commit_count() if args.key == "build" else getattr(game, args.key))
        return

    games = all_games()
    if args.command == "list":
        for game in games:
            print("%-16s %-16s %-8s %s" % (game.folder, game.name, game.version, game.title))
        return
    check(games)
    if args.command == "check":
        print("%d games, all set up correctly" % len(games))
    elif args.command == "readme":
        text = readme_text(games, repository)
        file = ROOT / "README.md"
        if text == file.read_text(encoding="utf-8"):
            print("README.md is up to date")
        elif args.check:
            raise Problem("the table in README.md is out of date: run ci/games.py readme")
        else:
            file.write_text(text, encoding="utf-8")
            print("README.md updated")
    elif args.command == "plan":
        if args.base:
            releases = []
        elif args.releases:
            releases = json.loads(Path(args.releases).read_text(encoding="utf-8"))
        else:
            releases = fetch_releases(repository)
        print(json.dumps(plan(games, args.base, releases, args.games.split()), ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except Problem as problem:
        sys.exit(str(problem))
