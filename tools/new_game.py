#!/usr/bin/env python3
"""Starts a new game: a small Godot project that runs, exports and gets published as it is.

    tools/new_game.py <folder> <Name> <title>
    tools/new_game.py star_catcher StarCatcher 接星星

folder   the folder of the project: lower case letters, digits and _
Name     the name of the packages and the address of the web version: letters and digits.
         Do not change it later: the links to the game would break.
title    the title the players see
"""
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TEMPLATE = ROOT / "tools" / "game_template"
sys.path.insert(0, str(ROOT / "ci"))
sys.dont_write_bytecode = True
import games as registry  # noqa: E402


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    folder, name, title = sys.argv[1:]
    if not re.fullmatch(r"[a-z][a-z0-9_]*", folder):
        sys.exit("the folder must be lower case letters, digits and _, like star_catcher")
    if not re.fullmatch(r"[A-Z][A-Za-z0-9]*", name):
        sys.exit("the name must be letters and digits, starting with a capital, like StarCatcher")
    if not title.strip() or re.search(r'["\\<>&\n]', title):
        sys.exit('the title must not be empty or contain " \\ < > &')
    target = ROOT / folder
    if target.exists():
        sys.exit("%s exists already" % folder)
    games = registry.all_games()
    if name.lower() in [game.name.lower() for game in games]:
        sys.exit("there is a game named %s already" % name)

    values = {
        "__FOLDER__": folder, "__NAME__": name, "__TITLE__": title,
        "__ID__": "com.tangyuan." + name.lower(),
        "__ORDER__": str(max([game.info["order"] for game in games] or [0]) + 1),
    }
    shutil.copytree(TEMPLATE, target, ignore=shutil.ignore_patterns(".godot", ".DS_Store"))
    for file in target.rglob("*"):
        if file.is_file() and file.suffix != ".ttf":
            text = file.read_text(encoding="utf-8")
            for key, value in values.items():
                text = text.replace(key, value)
            file.write_text(text, encoding="utf-8")
    registry.check(registry.all_games())
    subprocess.run([str(ROOT / "ci" / "games.py"), "readme"], check=True)
    print("""
%s is ready in %s/

  1. Open the folder in Godot 4.7 and make your game. Commit the .import and .uid files
     Godot creates, too.
  2. Fill in %s/game.json: it makes the card on the website and the row in README.md.
     Put a screenshot (1280 x 720) into docs/ and name it there.
  3. Run ci/games.py readme and push to main. GitHub packages and publishes the game.""" % (
        title, folder, folder))


if __name__ == "__main__":
    try:
        main()
    except registry.Problem as problem:
        sys.exit(str(problem))
