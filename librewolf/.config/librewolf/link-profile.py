#!/usr/bin/env python3
"""Link only LibreWolf CSS entry points into the active macOS profile."""

import argparse
import configparser
import os
from pathlib import Path
import sys


ENTRIES = ("userChrome.css", "userContent.css", "styles")
PROFILE_ROOT = Path.home() / "Library/Application Support/LibreWolf"
SOURCE = Path.home() / ".config/librewolf/chrome"


def active_profile():
    config = configparser.ConfigParser()
    if not config.read(PROFILE_ROOT / "profiles.ini"):
        raise RuntimeError("LibreWolf profiles.ini fehlt; Browser zuerst einmal starten")
    installs = [section for section in config if section.startswith("Install")]
    if len(installs) != 1 or not config[installs[0]].get("Default"):
        raise RuntimeError("aktives Installationsprofil nicht eindeutig; about:profiles prüfen")
    relative = Path(config[installs[0]]["Default"])
    if relative.is_absolute() or ".." in relative.parts:
        raise RuntimeError("unsicherer Profilpfad in profiles.ini")
    profile = (PROFILE_ROOT / relative).resolve()
    if not profile.is_dir() or not profile.is_relative_to(PROFILE_ROOT.resolve()):
        raise RuntimeError("Profilverzeichnis fehlt oder liegt außerhalb von LibreWolf")
    return profile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true", help="nur prüfen und Zielpfade anzeigen")
    args = parser.parse_args()
    if not SOURCE.parent.is_symlink() or SOURCE.parent.resolve() != Path(__file__).resolve().parent:
        raise RuntimeError("zuerst das Stow-Paket librewolf nach ~/.config verlinken")
    for name in ENTRIES:
        source = SOURCE / name
        if not (source.is_dir() if name == "styles" else source.is_file()):
            raise RuntimeError(f"Quelle fehlt: {source}")
    chrome = active_profile() / "chrome"
    if chrome.exists() and not chrome.is_dir():
        raise RuntimeError("chrome-Pfad ist kein Verzeichnis; manuell prüfen")
    pending = []
    for name in ENTRIES:
        target = chrome / name
        source = SOURCE / name
        if target.is_symlink() and os.readlink(target) == str(source):
            print(f"bereits verlinkt: {target}")
        elif target.exists() or target.is_symlink():
            raise RuntimeError(f"vorhandene Datei nicht verändert: {target}; zuerst manuell sichern")
        else:
            pending.append((source, target))
    for source, target in pending:
        print(f"verlinke: {target} -> {source}")
    if not args.dry_run:
        chrome.mkdir(mode=0o700, exist_ok=True)
        for source, target in pending:
            target.symlink_to(source)


if __name__ == "__main__":
    try:
        main()
    except RuntimeError as error:
        print(f"Fehler: {error}", file=sys.stderr)
        sys.exit(1)
