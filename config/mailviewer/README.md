# MailViewer für nvim-mail

`MailViewer.app` ist ein kleiner AppKit-/WKWebView-Renderer für das separate Mailprofil. `O` öffnet die konkret ausgewählte Nachricht, `p` im Versanddialog die finale MIME-Vorschau. Die Live-Vorschau wird mit den vorhandenen Mailprofil-Tasten gestartet. Der Standardbrowser bleibt für bestätigte externe HTTP(S)-Links zuständig. MailViewer führt weder Notmuch-Abfragen noch Versand- oder Sync-Aktionen aus.

## Bauen und installieren

Voraussetzung: macOS 15 oder neuer auf Apple Silicon sowie die vorhandenen Apple Command Line Tools mit Swift. Das Skript baut ein App-Bundle in einem privaten temporären Verzeichnis, signiert es lokal ad hoc und prüft die Signatur. Der Quellcode liegt hier; Bundle und private Vorschau-Dokumente liegen außerhalb des Repositories. Die installierten Command Line Tools enthalten eine doppelte Swift-Moduldefinition; das Build-Skript blendet nur die zusätzliche Definition für diesen Build per VFS-Overlay aus.

```sh
zsh config/mailviewer/build.sh
zsh config/mailviewer/build.sh "$HOME/.local/share/nmail/MailViewer.app" --install
stow -n -v -d /Users/g/dotfiles -t "$HOME" home  # Stow-Ziele prüfen
ln -s ../../dotfiles/home/.local/bin/mailviewer "$HOME/.local/bin/mailviewer"
```

Der gezielte Symlink ist nötig, weil der derzeitige Stow-Dry-Run für das ganze `home`-Paket an zwei fremden Zielen abbricht. Vor `ln -s` prüfen, dass `~/.local/bin/mailviewer` noch nicht existiert. Für ein Update denselben Installationsbefehl nach dem Beenden von MailViewer erneut ausführen. Zum Entfernen nur `~/.local/share/nmail/MailViewer.app` und den gezielt angelegten Link `~/.local/bin/mailviewer` entfernen; private Entwürfe und Maildaten gehören nicht zum App-Bundle. Die spezifische AeroSpace-Regel für den vorhandenen Mail-Workspace `M` wurde nach Freigabe mit `aerospace reload-config --warnings-as-errors` geladen und getestet.

## Übergabe und Verhalten

Das Mailprofil übergibt ausschließlich einen Pfad zu einem privaten `.nmailview`-Dokument als Argumentliste an `~/.local/bin/mailviewer`. Das Dokument enthält JSON mit `version`, `kind` (`received`, `draft`, `live`), `subject`, sicher aufbereitetem `html` und einem Text-Fallback `plain`. Betreff und Status erscheinen in nativen Textfeldern; der Fenstertitel enthält keine Betreffzeile. Der Launcher nutzt `open -a` und wechselt bei bewusstem Öffnen mit AeroSpace nach `M`; für Live-Vorschau nutzt er `open -g -a` ohne Workspace-Wechsel. Ein gestarteter Viewer verwendet ein Fenster; eine neue Nachricht ersetzt dessen Inhalt. Das Mailprofil schreibt mit `0700`/`0600` unter `~/.cache/nvim-mail/nmail-html` bzw. `nmail-live`. Die App akzeptiert nur eigene Dateien dort, ohne Symlinks und mit Größenlimit. Empfangs- und Versandvorschauen werden beim Wechsel oder Schließen aus dem Cache entfernt; das Mailprofil entfernt sie zusätzlich beim Beenden und räumt über 24 Stunden alte Reste beim nächsten Öffnen auf. Live-Dateien entfernt das Mailprofil beim Stoppen oder Entwurfswechsel.

Die Live-Vorschau verwendet denselben Pandoc-/Bleach-Renderer wie der HTML-Versand, nur für den Body nach der Header-Trennzeile. Änderungen werden im Mailprofil nach 180 ms Ruhe geschrieben; die App prüft die private Datei alle 350 ms. Sie startet keinen Webserver und aktualisiert im bestehenden Fenster. Wenn während des Schreibens eine andere Nachricht bewusst im Viewer geöffnet wird, endet die Live-Anzeige dort; im Editor kann sie erneut gestartet werden. Die finale Vorschau rendert den bereits gebauten MIME-HTML-Teil und ist als „Versandvorschau“ gekennzeichnet. Die WebKit-Darstellung kann von Outlook oder anderen Empfängerprogrammen abweichen.

## Sicherheit und Grenzen

Das bestehende Python-Modul dekodiert MIME mit der Standardbibliothek und bereitet HTML mit Bleach auf. Es lässt nur passive Tags und syntaktisch HTTP(S)- bzw. `mailto:`-Links zu, entfernt aktive Inhalte und fremde Ressourcen, löst bekannte CID-Bilder als begrenzte `data:`-Bilder auf und setzt eine restriktive CSP. Fehlende oder entfernte Bilder erscheinen als Textplatzhalter. Beschädigtes MIME erhält einen Text-Hinweis oder einen Fehler im Mailprofil; Dokumente über 20 MiB werden abgewiesen. WKWebView nutzt einen nicht persistenten Datenspeicher, deaktiviert Nachrichten-JavaScript und Pop-ups und installiert vor dem HTML-Rendern eine Content-Blocker-Regel für HTTP(S)-Ressourcen. Falls diese Regel fehlt, zeigt die App nur Text. `file:`-Zugriffe werden nicht freigegeben. Externe HTTP(S)-Links zeigen vor der Übergabe an den Standardbrowser eine Bestätigung mit Zieladresse. `mailto:` und andere Schemes bleiben im Viewer gesperrt.

Externe Bilder bleiben auch nach `i` gesperrt; eine sichere, auf die aktuelle Nachricht begrenzte Freigabe mit Redirect-Prüfung ist nicht implementiert. Die Taste zeigt den Status. Link-Hints und Scrollen verwenden ausschließlich fest eingebauten Code in WebKits isolierter Client-Content-World; Mail-JavaScript bleibt abgeschaltet. Es gibt keinen Script-Message-Handler. Unterbrochene App-Prozesse können temporäre Dokumente bis zur nächsten Bereinigung hinterlassen. Mailinhalte und Linkziele werden nicht protokolliert.

## Tasten

| Taste | Wirkung |
| --- | --- |
| `j`/`k`, `h`/`l`, `gg`/`G`, `Ctrl+d`/`Ctrl+u` | scrollen |
| `/`, `n`/`N`, `Esc` | Suche, Treffer, Abbruch |
| `f`, `1`–`9` | sichtbare Link-Hints und Auswahl mit Bestätigung |
| `+`/`-`/`0` | Zoom |
| `i` | Hinweis auf gesperrte externe Bilder |
| `q`, `?` | Fenster schließen, Hilfe |
| `Cmd+c`, `Cmd+f`, `Cmd+w`, `Cmd+q` | Kopieren, Suchen, Fenster schließen, App beenden |

Alle Vim-Tasten gelten nur bei Fokus im Inhalt, nicht im Suchfeld. Für den Rückweg zum Mailfenster den vorhandenen Workspace-Wechsel `alt-m` verwenden. Die App fordert keine Accessibility-Rechte und installiert keine globalen Tasten.

## Prüfung am 03.12.2026

Swift 6.1.2 aus den Command Line Tools baute das App-Bundle auf macOS 15.7.4/Apple Silicon; die ad-hoc-Signatur wurde vor und nach der Installation geprüft. Lua-, Zsh-, Python-, Plist- und TOML-Syntax waren gültig. Ein isolierter Neovim-Test öffnete `O` aus der rechten Vorschau ohne `E21`, prüfte `0600` der Übergabedatei, Body-only-Live-Updates ohne zweiten Launcher-Aufruf und den unveränderten Editorfokus. Ein gezielter Rennen-Test ließ alte Notmuch- und Renderer-Ergebnisse nach neueren eintreffen; nur die jüngere Nachricht wurde an den Viewer übergeben. Ein weiterer isolierter Test löste `p` im Versanddialog aus und bestätigte dieselbe finale MIME-Erzeugung sowie den Dokumenttyp `draft`. Die MIME-Tests nutzten Plain Text, Multipart, Unicode, Tabellen, synthetische Bcc-Daten, CID und schädliches HTML; es wurde nichts versendet.

Sichtbar geprüft wurden Start, Inhalt, finale Versandvorschau, Live-Update und Leeren nach Entwurfsende, Link-Hints mit abgebrochener Zielbestätigung, Suche/`Esc`, `i`, `q`, ein Fenster bei erneutem Aufruf, Entfernen alter Übergabedateien und Ablehnung eines Symlinks. Eine lange Testnachricht prüfte `j/k`, `gg/G`, `Ctrl+d/u`, Trefferwechsel mit `n/N`, Zoom `+`/`-`/`0` und die Hilfe `?`; nach erfolgloser Suche setzte ein Treffer den Sicherheitsstatus wieder korrekt. Eine absichtlich unsanitisierte Testdatei enthielt HTTP-Bild, `srcset`, CSS-Import/-URL, Frame, Meta-Refresh und Skript. Ein nur auf `127.0.0.1` gebundener Test-Endpunkt registrierte **0 Requests**. Danach wurden App und Test-Endpunkt beendet; die synthetischen Cache-Dokumente wurden entfernt.

Nach der Korrektur für den Nachrichtenwechsel wurde die installierte App erneut gebaut, signaturgeprüft und mit einer synthetischen Nachricht gestartet. `Cmd+f` öffnete das Suchfeld, `j` blieb bei dessen Fokus normale Texteingabe und `Cmd+w` schloss das Fenster samt App; die private Testdatei wurde dabei entfernt. Die alte Ansicht wird beim Wechsel sofort geleert, und ein verspätetes Live-Leseergebnis wird nach dem Beenden verworfen.

Zusätzlich wurden ein aus synthetischem MIME aufgelöstes CID-PNG und der Platzhalter für ein fehlendes Bild im WebKit-Fenster angezeigt. Beschädigte MIME-Daten, die Warnung für über 20 MiB und das Entfernen eines über 24 Stunden alten privaten Testdokuments wurden synthetisch geprüft; der bestehende `render-received`-Pfad blieb dabei unverändert. Nach Freigabe wurde AeroSpace trocken geprüft und neu geladen. Das Viewer-Fenster stand in `M`; beim expliziten Kaltstart wechselte der Launcher nach `M` und fokussierte MailViewer. Ein erneuter `--background`-Aufruf beließ den zuvor fokussierten Workspace und das Fenster unverändert. Die synthetischen Testdateien wurden entfernt. Offen sind eine belastbare Messung bis zum sichtbaren Inhalt, ein positiver Test der Übergabe eines bestätigten Links an den Standardbrowser sowie vollständige macOS-Shortcut- und Light-/Dark-Mode-Prüfungen. Externe Bilder bleiben deaktiviert. Reale Mailkonten, SMTP/IMAP und produktive Daten wurden nicht berührt.
