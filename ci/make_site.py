#!/usr/bin/env python3
"""Puts the website together: the landing page from site/ plus the Web version of every game.

    ci/make_site.py <folder with the packages> <output folder>
    ci/make_site.py dist _site

The first folder holds <name>-web.zip for every game, as ci/export.sh makes them. A game
without one is left out. Each game ends up in <output>/<name>/, so it is played at
https://<user>.github.io/<repository>/<name>/.

The cards on the landing page are made from each game's game.json: in site/index.html, the
part between the two "card" marks is repeated for every game.
"""
import html
import json
import os
import re
import shutil
import sys
import zipfile
from pathlib import Path

import games as registry

NEEDED = ("index.html", "index.js", "index.wasm", "index.pck", "index.icon.png", "version.json")


def fill(template, values):
    """Replaces every {{key}}. A key that does not exist is a mistake in the template."""
    return re.sub(r"\{\{(\w+)\}\}", lambda found: html.escape(values[found.group(1)]), template)


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: ci/make_site.py <folder with the packages> <output folder>")
    packages, out = Path(sys.argv[1]), Path(sys.argv[2])
    repository = os.environ.get("GITHUB_REPOSITORY", "WindySha/GameStudio")
    games = registry.all_games()
    registry.check(games)

    if out.exists():
        if not (out / ".nojekyll").is_file():
            sys.exit("%s exists and is not a website made by this script" % out)
        shutil.rmtree(out)
    shutil.copytree(registry.ROOT / "site", out)
    (out / "img").mkdir(exist_ok=True)
    # Serve the files as they are (no Jekyll processing on GitHub Pages).
    (out / ".nojekyll").touch()

    page = (out / "index.html").read_text(encoding="utf-8")
    before, card, after = re.split(r"<!-- card(?: end)? -->\n", page)
    cards, shown = [], []
    for game in games:
        archive = packages / (game.name + "-web.zip")
        if not archive.is_file():
            print("::warning::%s 没有网页版，网站上先不放它" % game.title)
            continue
        folder = out / game.name
        with zipfile.ZipFile(archive) as web:
            web.extractall(folder)
        for name in NEEDED:
            if not (folder / name).is_file() or (folder / name).stat().st_size == 0:
                sys.exit("%s is not a complete Web export: %s is missing" % (archive, name))
        # The picture on the card is the game's own screenshot.
        picture = "img/%s%s" % (game.name, Path(game.info["screenshot"]).suffix)
        shutil.copyfile(game.path / game.info["screenshot"], out / picture)
        apk, mac, linux, _ = game.packages()
        values = dict(
            name=game.name, title=game.title, picture=picture,
            version=json.loads((folder / "version.json").read_text(encoding="utf-8"))["version"],
            story=game.info["story"], controls=game.info["controls"],
            screenshot_alt=game.info["screenshot_alt"],
            color=game.info["button"]["color"], hover=game.info["button"]["hover"],
            text=game.info["button"]["text"],
            android=apk, macos=mac, linux=linux, repository=repository)
        tags = "".join("<li>%s</li>" % html.escape(tag) for tag in game.info["tags"])
        cards.append(fill(card, values).replace("<!-- tags -->", tags))
        shown.append(game)
    if not cards:
        sys.exit("no Web versions found in %s" % packages)
    titles = "、".join(game.title for game in shown)
    values = dict(titles=titles, first=shown[0].name, repository=repository)
    (out / "index.html").write_text(
        fill(before, values) + "\n".join(cards) + fill(after, values), encoding="utf-8")
    print("%s: %d games: %s" % (out, len(shown), titles))


if __name__ == "__main__":
    try:
        main()
    except registry.Problem as problem:
        sys.exit(str(problem))
