# LibreWolf auf macOS

Dieses Stow-Paket enthält ausschließlich CSS und einen Link-Helper. Browserprofil,
Passwörter, Lesezeichen und Erweiterungsdaten bleiben unter
`~/Library/Application Support/LibreWolf/` außerhalb des Repositories. Das
Nord-Farbschema wird sparsam für Akzente verwendet.

## Installation und Profil

LibreWolf ist auf diesem Mac als Homebrew-Cask installiert. Auf einem neuen Mac:

```sh
brew install --cask librewolf
```

LibreWolf einmal starten und unter `about:profiles` das **gerade verwendete**
Profil prüfen. Auf diesem Mac verweist der `Install...`-Abschnitt in
`~/Library/Application Support/LibreWolf/profiles.ini` auf `default-release`.
Der zufällige Verzeichnisname steht absichtlich in keiner Dotfile. Vor dem
Verlinken LibreWolf beenden.

Das Repository verwendet GNU Stow mit dem Home-Verzeichnis als Ziel. Zuerst
prüfen, dann verlinken:

```sh
cd ~/dotfiles
stow -n -v -d . -t "$HOME" librewolf
stow -v -d . -t "$HOME" librewolf
python3 librewolf/.config/librewolf/link-profile.py --dry-run
python3 librewolf/.config/librewolf/link-profile.py
```

Stow erstellt `~/.config/librewolf` als Link zum Paket. Der Helper ermittelt
das Installationsprofil aus `profiles.ini` und verlinkt **nur** `userChrome.css`,
`userContent.css` und deren `styles`-Ordner in dessen `chrome`-Verzeichnis. Bereits passende Links
bleiben unverändert. Bei vorhandenen anderen Dateien bricht er ab: diese erst
bei geschlossenem Browser prüfen und außerhalb des Repositories sichern. Es
werden keine Datenbanken oder Profileinstellungen ersetzt.

Unter `about:config` die Einstellung
`toolkit.legacyUserProfileCustomizations.stylesheets` auf `true` setzen.
Sie wird bewusst nur dort gesetzt; eine `user.js` oder
`librewolf.overrides.cfg` ist für diese Anpassung nicht erforderlich.
LibreWolf anschließend vollständig beenden und neu starten. Zum Prüfen kann
man in `styles/tabs.css` vorübergehend die Akzentfarbe des aktiven Tabs ändern
und in `styles/pages.css` die Überschriftenfarbe von `about:profiles`. Beide
Änderungen müssen nach einem Neustart sichtbar sein. Die Module werden über
`userChrome.css` bzw. `userContent.css` importiert. Die Standard-Startseite
bleibt bewusst unverändert; `styles/pages.css` färbt nur Überschriften auf
`about:profiles`. CSS für Webseiten ist
nicht enthalten.

## Bedienung mit Tridactyl

Die [stabile Tridactyl-Erweiterung](https://addons.mozilla.org/en-US/firefox/addon/tridactyl-vim/)
in LibreWolf installieren und die angefragten Zugriffsrechte auf Webseiten
prüfen. Zuerst die Browser- und macOS-Kürzel sowie
AeroSpace-Konflikte auf einer normalen Webseite prüfen. Tridactyl funktioniert
für Scrollen, Link-Hints, Verlauf und Tabs ohne Native Messenger. Interne
`about:`-Seiten und der Add-on-Store sind durch Firefox-Einschränkungen nicht
vollständig steuerbar. Der optionale Native Messenger ist hier nicht
installiert; er erhält weitreichenden Zugriff auf lokale Dateien und Programme.

Die gewünschten Tasten entsprechen weitgehend Tridactyl-Standards:

| Taste | Funktion |
| --- | --- |
| `j` / `k` | nach unten / oben scrollen |
| `h` / `l` | horizontal scrollen |
| `gg` / `G` | Anfang / Ende |
| `f` | Link-Hints |
| `H` / `L` | zurück / vorwärts |
| `/` | Seitensuche |

Tridactyl belegt `J` standardmäßig mit *vorheriger* und `K` mit *nächster*
Tab. Für die hier gewünschte umgekehrte Reihenfolge nach der Installation
auf einer normalen Webseite in der Tridactyl-Befehlszeile ausführen:

```text
:bind J tabnext
:bind K tabprev
```

Diese beiden Bindings speichert die Erweiterung selbst. Eine
`~/.config/tridactyl/tridactylrc` wäre nur mit Native Messenger nutzbar und
wird deshalb nicht angelegt. [Tridactyl-Dokumentation](https://github.com/tridactyl/tridactyl)

## Datenschutzeinstellungen und Zen-Migration

Die [LibreWolf-Standardeinstellungen](https://librewolf.net/docs/features/)
einschließlich der vorhandenen Schutzfunktionen bleiben erhalten. Es gibt
keine `user.js`, kein Hardening-Paket und keine Änderung des Standardbrowsers.
Die [Overrides-Datei](https://librewolf.net/docs/settings/) wird nicht
benötigt. Zen bleibt unverändert.

Laut LibreWolf-Dokumentation gehören zu den wichtigen Standards uBlock Origin,
strenger Tracking-Schutz, Anti-Fingerprinting (RFP), HTTPS-only und das
Löschen von Cookies und Websitedaten beim Beenden. Diese Einstellungen wurden
für die CSS-Anpassung nicht deaktiviert. Details im jeweiligen Profil unter
`about:preferences` und `about:config` prüfen.

Lesezeichen in Zen über **Lesezeichen verwalten → Importieren und Sichern →
Lesezeichen als HTML exportieren** sichern. In LibreWolf über dieselbe
Verwaltung **Lesezeichen aus HTML importieren** wählen. Danach Ordnerstruktur
und Stichproben prüfen; ein erneuter Import kann Duplikate erzeugen.
[Export-Anleitung](https://support.mozilla.org/en-US/kb/export-firefox-bookmarks-to-backup-or-transfer),
[Import-Anleitung](https://support.mozilla.org/en-US/kb/import-bookmarks-html-file)

Passwörter ausschließlich selbst in Zen über `about:logins` und dessen
Drei-Punkte-Menü als CSV exportieren. In LibreWolf über `about:logins` →
Drei-Punkte-Menü → **Aus Datei importieren** die CSV manuell importieren und
Anzahl sowie Stichproben prüfen. Menübezeichnungen können je nach Version
abweichen. Die CSV enthält Passwörter im Klartext: nur kurzzeitig an einem
privaten Ort außerhalb dieses Repositories ablegen, nicht synchronisieren,
versenden oder an Codex übergeben. Nach erfolgreicher Kontrolle selbst sicher
entfernen. Es erfolgt keine automatische Übernahme von Login-Datenbanken.
[Export-Anleitung](https://support.mozilla.org/en-US/kb/export-login-data-firefox),
[Import-Anleitung](https://support.mozilla.org/en-US/kb/import-login-data-file)

## Test und Rückbau

Nach dem Neustart auf einer normalen Webseite Light und Dark Mode,
Tab-Leiste, Adressleiste, Sidebar und Tridactyl testen. Zusätzlich Vollbild,
mehrere Monitore, Links per `f`, AeroSpace-Workspace B und Zen separat prüfen.
Die LibreWolf-Regel in `config/aerospace/aerospace.toml` greift erst nach
einem manuellen `aerospace reload-config`; dabei werden auch andere lokale
Änderungen an dieser Datei wirksam.
Die CSS-Selektoren sind browserintern und können sich nach LibreWolf-Updates
ändern. Bei Problemen zuerst die CSS-Dateien bzw. `about:config` prüfen.

Vor Änderungen am Browserprofil LibreWolf beenden. Für ein privates Backup
das Profil aus `about:profiles` an einen Ort außerhalb von `~/dotfiles`
kopieren. Für den Rückbau die drei vom Helper erzeugten Links im aktiven
Profil nur nach Prüfung ihres Ziels entfernen und anschließend aus
`~/dotfiles` `stow -n -v -D -t "$HOME" librewolf` und danach
`stow -v -D -t "$HOME" librewolf` ausführen. Die Einstellung unter
`about:config` bei Bedarf zurücksetzen. Profil und Erweiterungsdaten nicht
löschen.
