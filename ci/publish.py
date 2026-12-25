#!/usr/bin/env python3
"""Puts the packages on the GitHub releases page.

    ci/publish.py <plan.json> <folder with the packages>        (--dry-run to only look)

There are two kinds of releases:

  <name>-v<version>-build<n>   one game, one version. Made whenever that game was built, and
                               kept forever: this is where old versions can be found.
  all-games-<date>             the newest packages of every game in one place. This is the
                               release GitHub shows as "Latest", so its address never changes:
                               https://github.com/<owner>/<repository>/releases/latest
                               There is only one at a time; it is put together again from the
                               releases of the games whenever one of them changes.

The plan is what "ci/games.py plan" printed. The packages of a game that failed to build are
simply not there: the other games are published all the same.
"""
import argparse
import datetime
import hashlib
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

import games as registry

CHINA = datetime.timezone(datetime.timedelta(hours=8))
SUMMARY = "all-games-"
HOW_TO = """\
| 文件 | 平台 | 怎么用 |
| --- | --- | --- |
| `-android.apk` | Android 7.0 以上的手机和平板 | 下载后点开安装，需要允许"安装未知来源的应用" |
| `-macos.zip` | Mac（Intel 和 Apple 芯片通用） | 解压后双击。第一次会被系统拦住：到"系统设置 → 隐私与安全性"里点"仍要打开" |
| `-linux-x86_64.tar.gz` | Linux（x86_64） | 解压后运行里面的 `.x86_64` 文件 |
| `-web.zip` | 网页 | 解压后放到任意静态网站上 |
"""


def gh(*args, dry_run=False):
    print("+ gh " + " ".join(args), flush=True)
    if not dry_run:
        subprocess.run(("gh",) + args, check=True)


def notes_file(folder, text):
    file = Path(folder) / "notes.md"
    file.write_text(text, encoding="utf-8")
    return str(file)


def changes(game, previous):
    """The commits that went into this build, newest first."""
    commits = previous + "..HEAD" if previous else "HEAD"
    lines = registry.git(
        "log", "--no-merges", "--format=- %s", "-n", "20", commits, "--", *game.inputs())
    return lines or "- 重新打包，内容没有变化"


def game_notes(game, item, repository):
    owner, repo = repository.split("/")
    return "\n".join([
        game.info["summary"], "",
        "**[在线玩](https://%s.github.io/%s/%s/)** · [所有游戏的最新版本](https://github.com/%s/releases/latest)"
        % (owner.lower(), repo, game.name, repository), "",
        "## 改动", "", changes(game, item["previous"]), "", "## 怎么安装", "", HOW_TO])


def publish_game(game, item, files, repository, commit, existing, dry_run):
    if item["tag"] in existing:
        # Only after "build it again" by hand: the same source, so the same release.
        gh("release", "upload", item["tag"], *files, "--clobber", "-R", repository, dry_run=dry_run)
        return
    title = "%s %s（build %d）" % (game.title, item["version"], item["build"])
    with tempfile.TemporaryDirectory() as folder:
        gh("release", "create", item["tag"], *files, "-R", repository, "--target", commit,
           "--title", title, "--latest=false",
           "--notes-file", notes_file(folder, game_notes(game, item, repository)), dry_run=dry_run)


def summary_notes(rows, repository):
    """The text of the all-games release. Same games, same packages: same text."""
    owner, repo = repository.split("/")
    site = "https://%s.github.io/%s" % (owner.lower(), repo)
    latest = "https://github.com/%s/releases/latest/download" % repository
    lines = ["每款游戏的最新版本都在这里。不想安装的话，可以[直接在网页上玩](%s/)。" % site, "",
             "| 游戏 | 版本 | 更新日期 | 下载 | 在线玩 |", "| --- | --- | --- | --- | --- |"]
    digest = hashlib.sha256()
    for game, release in rows:
        apk, mac, linux, _ = game.packages()
        day = datetime.datetime.strptime(release["published_at"], "%Y-%m-%dT%H:%M:%SZ")
        day = day.replace(tzinfo=datetime.timezone.utc).astimezone(CHINA)
        lines.append(
            "| **%s** | [%s（build %d）](https://github.com/%s/releases/tag/%s) | %s "
            "| [Android](%s/%s) · [Mac](%s/%s) · [Linux](%s/%s) | [开始玩](%s/%s/) |" % (
                game.title, release["version"], release["build"], repository, release["tag"],
                day.strftime("%Y-%m-%d"), latest, apk, latest, mac, latest, linux, site, game.name))
        for asset in sorted(release["assets"], key=lambda asset: asset["name"]):
            mark = asset["digest"] or asset["updated_at"]
            digest.update(("%s %s\n" % (asset["name"], mark)).encode())
    lines += ["", "点版本号可以看这一版改了什么。", "", "## 怎么安装", "", HOW_TO,
              "<!-- packages: %s -->" % digest.hexdigest()]
    return "\n".join(lines)


def publish_summary(all_games, repository, commit, dry_run):
    """Makes the all-games release if anything in it changed. Returns its tag."""
    releases = registry.fetch_releases(repository)
    rows = []
    for game in all_games:
        release = registry.newest_release(game.name, releases)
        if release:
            rows.append((game, release))
        else:
            print("::warning::%s 还没有发布过，汇总里先不放它" % game.title)
    if not rows:
        print("nothing published yet")
        return ""
    notes = summary_notes(rows, repository)
    old = [release for release in releases if release["tag"].startswith(SUMMARY)]
    if len(old) == 1 and (old[0]["body"] or "").replace("\r\n", "\n").strip() == notes.strip():
        print("%s is up to date" % old[0]["tag"])
        return old[0]["tag"]

    now = datetime.datetime.now(CHINA)
    tag = SUMMARY + now.strftime("%Y%m%d-%H%M%S")
    with tempfile.TemporaryDirectory() as folder:
        packages = Path(folder) / "packages"
        packages.mkdir()
        for _, release in rows:
            gh("release", "download", release["tag"], "-R", repository, "-D", str(packages),
               dry_run=dry_run)
        # The new one first, then away with the old one: "latest" always leads somewhere.
        gh("release", "create", tag, *sorted(str(file) for file in packages.iterdir()),
           "-R", repository, "--target", commit, "--latest",
           "--title", "所有游戏的最新版本（%s）" % now.strftime("%Y-%m-%d"),
           "--notes-file", notes_file(folder, notes), dry_run=dry_run)
    for release in old:
        gh("release", "delete", release["tag"], "-R", repository, "--cleanup-tag", "--yes",
           dry_run=dry_run)
    if dry_run:
        print(notes)
    return tag


def main():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("plan")
    parser.add_argument("packages")
    parser.add_argument("--dry-run", action="store_true", help="print the commands, change nothing")
    args = parser.parse_args()
    repository = os.environ.get("GITHUB_REPOSITORY", "WindySha/GameStudio")
    commit = registry.git("rev-parse", "HEAD")
    all_games = registry.all_games()
    by_folder = {game.folder: game for game in all_games}
    existing = {release["tag"] for release in registry.fetch_releases(repository)}

    for item in json.loads(Path(args.plan).read_text(encoding="utf-8")):
        game = by_folder[item["folder"]]
        files = [Path(args.packages) / name for name in game.packages()]
        missing = [file.name for file in files if not file.is_file()]
        if missing:
            print("::warning::%s 没有打包成功，这次不发布（缺少 %s）" % (game.title, "、".join(missing)))
            continue
        publish_game(game, item, [str(file) for file in files], repository, commit, existing,
                     args.dry_run)

    tag = publish_summary(all_games, repository, commit, args.dry_run)
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output:
            output.write("summary=%s\n" % tag)


if __name__ == "__main__":
    try:
        main()
    except (registry.Problem, subprocess.CalledProcessError) as problem:
        sys.exit(str(problem))
