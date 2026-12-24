# TODO: Native macOS MailViewer.app für nvim-mail

## Ziel und Geltungsbereich

Eine kleine, schnell startende, native macOS-Anwendung zur grafischen Darstellung von E-Mails aus der bestehenden Notmuch-/Neovim-Mail-Umgebung entwickeln. `notmuch.nvim` bleibt die primäre Oberfläche für Lesen, Verfassen, Suche und Organisation; der MailViewer ist ausschließlich ein Renderer und kein zweiter Mailclient oder allgemeiner Browser.

Die Anwendung soll empfangene HTML-Mails, die finale HTML-Versandvorschau und – sofern mit der vorhandenen Infrastruktur sinnvoll vereinbar – die Live-Markdown-Vorschau anzeigen. Der normale Standardbrowser bleibt unverändert und wird nur für bewusst geöffnete externe Links verwendet.

## 0. Bestandsaufnahme und verbindliche Einschränkungen

- [x] `AGENTS.md` und die bestehende Dotfiles-/GNU-Stow-Struktur beachten.
- [x] Vorhandenes `nvim-mail`-Profil, Notmuch-Integration, HTML-Extraktion, MIME-Verarbeitung, Versandvorschau, Live-Markdown-Plugin, Kitty- und AeroSpace-Konfiguration sowie bestehende TODO-Dateien prüfen. Insbesondere `todo-notmuch-workflow.md` berücksichtigen, falls vorhanden.
- [x] Bereits implementierte Funktionen wiederverwenden. Keine zweite MIME-, Versand-, Kontakt- oder Synchronisationsinfrastruktur aufbauen.
- [x] Änderungen ausschließlich auf die in dieser Datei beschriebenen Aufgaben begrenzen. Nur notwendige Dateien und Codeabschnitte ändern. Keine nebenläufigen Refactorings, Plugin-Updates oder sonstigen Optimierungen.
- [x] Normale Neovim-Konfiguration, allgemeine Browser-Einstellungen und bestehende Keybindings unverändert lassen. Bei Auswirkungen auf andere Funktionen oder bei Konflikten vorher Rücksprache halten.
- [x] Keine installierten Plugin-Dateien direkt patchen. Falls ein Fork oder eine Änderung außerhalb des Auftrags erforderlich wäre, vorher Rücksprache halten.
- [x] Keine Git-Commits, Pushes, Installation großer zusätzlicher Entwicklungsumgebungen oder Änderungen an Sicherheits-/Systemeinstellungen ohne ausdrückliche Zustimmung. Gatekeeper nicht deaktivieren.
- [x] Keine echten E-Mails versenden, produktive Nachrichten verändern oder deren Inhalte in Logs, Tests oder Git übernehmen. Ausschließlich synthetische Testnachrichten verwenden.

## 1. Native Anwendung

- [x] `MailViewer.app` als native Swift-/AppKit-Anwendung mit `WKWebView` entwickeln. Vorhandene Swift-/Xcode-Command-Line-Tools und die macOS-Version prüfen. SwiftUI nur verwenden, falls es die Umsetzung vereinfacht.
- [x] Keine Electron-, Chromium-, Node.js- oder Qt-Laufzeit für den MailViewer einführen. Keinen dauerhaft laufenden eigenen Webserver voraussetzen.
- [x] Eigenständiges App-Bundle mit stabiler, eindeutiger Bundle-ID, App-Name und sinnvollem Fenstertitel erstellen. Bundle-ID und Installationspfad an die vorhandene Umgebung anpassen.
- [x] Schlanke Oberfläche ohne Tabs, Adressleiste, Browser-Historie, Lesezeichen oder allgemeine Browsernavigation. Nachrichteninhalt soll möglichst viel Platz erhalten.
- [x] Kleine native Kopf-/Statusleiste für Betreff bzw. Vorschautyp, Sicherheitsstatus und gegebenenfalls Ladefehler. E-Mail-Metadaten aus strukturierten Daten übernehmen, nicht als unescaped HTML einfügen. Fenstertitel ohne vertrauliche Betreffzeilen als Standard.
- [ ] Native Fenstergrößenänderung, Textauswahl und Kopieren unterstützen. Light/Dark-Mode mit Nordfox-orientierter dunkler UI; das originale HTML nicht durch erzwungene Farbinvertierung unlesbar machen.
- [x] Dokumentierte, reproduzierbare Build-/Installationsroutine für Apple Silicon bereitstellen. Quellcode und Skripte versionieren, Build-Produkte nicht committen. Signierung passend zur lokalen Umgebung prüfen; keine kostenpflichtige Entwickler-Mitgliedschaft voraussetzen.

## 2. HTML-Mails aus Notmuch anzeigen

- [x] Vorhandene HTML-/MIME-Extraktion des Mailprofils wiederverwenden. Falls nicht vorhanden, Notmuch-CLI und eine etablierte MIME-Bibliothek verwenden, statt MIME selbst zu parsen.
- [x] Immer die konkret ausgewählte Nachricht anhand ihrer Message-ID öffnen, nicht ungewollt den gesamten Thread. Keine Nachrichten als gelesen markieren, keine Tags oder Maildir-Dateien verändern.
- [x] `text/html` bevorzugen, bei fehlendem HTML auf sicher escaptes `text/plain` zurückfallen. MIME-Alternativen, Unicode, unterschiedliche Zeichensätze, Transfer-Encoding und verschachtelte Multipart-Nachrichten korrekt behandeln.
- [x] Tabellen, Formatierungen, Links und zulässige eingebettete Bilder anzeigen. CID-Bilder aus dem zugehörigen MIME-Teil lokal auflösen, beispielsweise über kontrollierte interne Ressourcen-URLs. Keine pauschale Freigabe des Maildir oder Dateisystems für WebKit.
- [x] Fehlende oder nicht unterstützte Ressourcen verständlich anzeigen; bei beschädigten MIME-Nachrichten ohne Absturz einen Text-Fallback oder Fehler anbieten.
- [x] Eine dokumentierte lokale Schnittstelle für den Aufruf aus Neovim bereitstellen, z. B. einen Launcher `mailviewer` oder `open -a MailViewer <lokales-dokument>`. Argumente sicher als Argumentliste übergeben, keine Shell-Interpolation von Mailinhalten oder Message-IDs.
- [x] Das bestehende Keybinding für die Browseransicht wiederverwenden; falls noch keines vorhanden ist, `O` vorschlagen und vorher Konflikte prüfen. Keine parallele Browseransicht erzwingen.

## 3. Sicherheit und Datenschutz (verbindlich)

Empfangene HTML-Mails und deren Anhänge sind grundsätzlich nicht vertrauenswürdig. Die folgenden Schutzmaßnahmen gelten unabhängig davon, ob der Inhalt lokal oder aus einem Entwurf geladen wird.

- [x] `WKWebsiteDataStore.nonPersistent()` verwenden. Keine persistente Browser-Historie, Cookies, Website-Daten oder Telemetrie für Mailinhalte erzeugen. Beachten, dass dies allein keine Netzwerkverbindungen verhindert.
- [x] JavaScript aus Nachrichten mit den geeigneten WebKit-Einstellungen deaktivieren. Keine Skripte, Inline-Eventhandler, Formulare, Iframes, Objekte, aktive SVG-Inhalte, Meta-Refresh, Downloads oder Pop-ups aus fremdem HTML zulassen. Keine native Script-Message-Bridge für untrusted Content verfügbar machen.
- [x] HTML und CSS vor dem Rendern mit geeigneten, geprüften Bibliotheken bzw. einer restriktiven Allowlist aufbereiten. Keine reine Regex-basierte HTML-Sanitization. Unbekannte oder nicht sicher auflösbare Ressourcen blockieren.
- [x] Externe Netzwerkzugriffe standardmäßig für sämtliche Ressourcen blockieren (Bilder, Tracking-Pixel, Fonts, CSS-Imports, CSS-URLs, srcset, Medien, Frames, Prefetch etc.). Mehrschichtige Absicherung durch Sanitization, restriktive CSP und geeignete WebKit-Content-Blocking-Regeln. Navigation-Delegate allein reicht für Subressourcen nicht aus. Falls Schutzregeln nicht verfügbar sind oder nicht geladen werden können, kein ungeschütztes HTML rendern; sicherer Text-Fallback.
- [x] Lokale Ressourcen auf den aktuellen Nachrichtenkontext begrenzen. Keine beliebigen `file://`-Zugriffe, Pfadtraversierung, Symlink-Flucht oder Zugriff auf andere Mail-/Benutzerdaten. Falls ein eigener URL-Scheme-Handler verwendet wird, nur explizit registrierte Ressourcen ausliefern und MIME-Typen prüfen.
- [ ] Externe HTTP(S)-Links niemals automatisch laden. Bei expliziter Auswahl die tatsächliche Ziel-URL bzw. Domain anzeigen und erst nach Bestätigung im normalen Standardbrowser öffnen. Andere URL-Schemes standardmäßig blockieren; keine ungefragte Übergabe an externe Anwendungen.
- [ ] Optionales Laden externer Bilder ausschließlich nach ausdrücklicher Bestätigung für die aktuelle Nachricht (`i`). Vorher darauf hinweisen, dass Absender dadurch IP-Adresse und Öffnungszeitpunkt erfahren können. Nur benötigte HTTP(S)-Bildressourcen erlauben; keine Skripte, sonstigen Remote-Ressourcen, Cookies oder Zugangsdaten freigeben. Keine lokalen/privaten Netzwerkziele, unsicheren Redirects oder unkontrollierten Downloads zulassen. Bei nicht zuverlässig realisierbarer Freigabe diese Funktion deaktiviert lassen und offen dokumentieren.
- [x] Beim Nachrichtenwechsel Remote-Freigaben, laufende Requests und alte Ressourcen verwerfen. Der sichere Standard muss für jede neu geöffnete Nachricht gelten.
- [x] Für unvermeidbare temporäre HTML-/Bilddateien private Verzeichnisse (0700) und Dateien (0600) verwenden; nach Wechsel/Schließen sowie beim nächsten Start verwaiste eigene Dateien aufräumen. Keine Mailinhalte, URLs mit Tokens oder Zugangsdaten loggen. Keine Persistenz privater Mailinhalte außerhalb der bestehenden Mail-Infrastruktur.
- [x] Falls für Vim-Navigation oder Link-Hints eigener JavaScript-Code erforderlich ist, nur fest eingebauten vertrauenswürdigen Code in einer isolierten Content World verwenden, ohne JavaScript aus der E-Mail zu aktivieren. Keine Maildaten in ausführbaren Code interpolieren. Ist das nicht sicher umsetzbar, native Alternativen verwenden oder Funktion als offen dokumentieren.

## 4. Bedienung und Keybindings

- [x] Vim-artige Navigation implementieren. Bestehende Bedienkonventionen des Mailprofils berücksichtigen; die folgenden Belegungen sind Vorschläge für den eigenständigen Viewer, keine globalen Shortcuts.

| Taste | Funktion |
| --- | --- |
| `j` / `k` | Nach unten / oben scrollen |
| `h` / `l` | Horizontal scrollen, falls erforderlich |
| `gg` / `G` | Anfang / Ende der Nachricht |
| `Ctrl+d` / `Ctrl+u` | Halbe Seite abwärts / aufwärts |
| `/` | Textsuche öffnen |
| `n` / `N` | Nächster / vorheriger Treffer |
| `f` | Link-Hints zur bewussten Auswahl externer Links |
| `+` / `-` / `0` | Zoom erhöhen / verringern / zurücksetzen |
| `i` | Externe Bilder für aktuelle Nachricht nach Bestätigung laden (optional, siehe Sicherheit) |
| `q` | Viewer schließen und nach Möglichkeit Fokus an Neovim zurückgeben |
| `Esc` | Suche, Link-Hints oder Dialog abbrechen |

- [ ] Normale macOS-Shortcuts wie `Cmd+c`, `Cmd+f`, `Cmd+w` und `Cmd+q` unterstützen. Keine Vim-Keybindings in aktiven Such- oder Texteingabefeldern abfangen.
- [x] Link-Hints dürfen weder Links automatisch öffnen noch Inhalte nachladen. Links eindeutig darstellen und die Ziel-URL vor dem Öffnen anzeigen.
- [x] Keine globalen Event-Taps, Accessibility-Rechte oder dauerhaften Hintergrunddienste nur für Viewer-Shortcuts einführen. Rückkehr zum Mailfenster über vorhandene native Fenster-/Workspace-Mechanismen lösen; falls nicht zuverlässig möglich, dokumentieren.
- [x] Kurze Keybinding-Hilfe integrieren (z. B. `?`).

## 5. Fensterverwaltung und Performance

- [x] Beim ersten Aufruf ein Viewer-Fenster öffnen; bei weiteren Aufrufen möglichst dieselbe App-Instanz und dasselbe Fenster wiederverwenden. Neue Nachricht ersetzt die alte; keine Ansammlung von Fenstern, Tabs oder Prozessen.
- [x] Nachrichtenwechsel asynchron und ohne Blockieren von Neovim. Veraltete Ladeergebnisse dürfen neuere Inhalte nicht überschreiben. Fehler verständlich an den Benutzer melden.
- [x] Beim expliziten Öffnen Viewer fokussieren. Bei automatischer Vorschauaktualisierung und Live-Preview keinen Fokus stehlen. Geschlossene Viewer-Fenster nicht ungefragt wieder öffnen.
- [x] Bestehenden AeroSpace-Mail-Workspace ermitteln und die App über ihre stabile Bundle-ID demselben Workspace zuordnen. Nur dafür notwendige spezifische Regel ergänzen; keine allgemeine Workspace-Konfiguration verändern. Workspace `M` nur verwenden, falls dies tatsächlich der bestehende Mail-Workspace ist.
- [ ] Schnelle Cold- und Warm-Startzeiten sowie Nachrichtenwechsel anstreben. Messung mit synthetischen lokalen Nachrichten dokumentieren (bis zum sichtbaren Inhalt, nicht nur Prozessstart). Kein garantiertes Zeitlimit ohne Messung behaupten.
- [x] Keine dauerhafte Hintergrundinstanz erzwingen; Wiederverwendung des geöffneten Fensters genügt. Verhalten bei Schließen/erneutem Öffnen testen.

## 6. Finale HTML-Versandvorschau

- [x] MailViewer als optionalen Renderer für die bestehende Versandvorschau integrieren. Vorhandenen Compose-/Review-Dialog und Markdown-zu-HTML-Renderer beibehalten.
- [x] Exakt denselben erzeugten HTML-Body anzeigen, der für den Versand vorgesehen ist (bis auf notwendige lokale Sicherheitsaufbereitung). Keine separate Markdown-Konvertierung für die finale Vorschau einführen.
- [x] Falls vorhandene Versandvorschau strukturierte Metadaten/Anhänge zeigt, diese getrennt vom HTML-Body belassen. Keine Bcc-Adressen oder privaten Dateipfade in den versendbaren HTML-Body übernehmen.
- [x] Vorschau eindeutig als Entwurf bzw. Versandvorschau kennzeichnen. Öffnen/Schließen darf weder Versand noch Speicherung noch eine Änderung des Entwurfs auslösen.
- [x] Dokumentieren, dass WebKit-Vorschau nicht exakt die Darstellung aller Empfänger-Mailclients (z. B. Outlook) garantieren kann.

## 7. Live-Markdown-Preview

- [ ] Tatsächlich vorhandenes Live-Markdown-Preview-Plugin in der normalen Neovim-Konfiguration ermitteln. Name und Konfiguration nicht voraussetzen. Bereits in `nvim-mail` übernommene Konfiguration weiterverwenden.
- [x] Prüfen, ob das Plugin einen eigenen Browser-/Launcher-Aufruf, lokale HTML-Ausgabe oder eine sichere lokale Live-Preview-Schnittstelle anbietet. Wenn möglich den MailViewer gezielt nur im Mailprofil als Viewer hinterlegen.
- [x] Empfangene HTML-Mails und interaktive Markdown-Preview strikt voneinander isolieren. Falls das vorhandene Plugin einen lokalen Server und eigenes JavaScript erfordert, nur einen getrennten, ausdrücklich gestarteten vertrauenswürdigen Preview-Kontext mit separater WebKit-Konfiguration verwenden; niemals Mail-JavaScript freischalten. Server nur an Loopback binden, Zugriffe auf andere lokale Dienste und externe Ressourcen blockieren, keine Mail-Header/Secrets veröffentlichen. Bei nicht sicherer oder nicht unterstützter Integration bestehende Preview unverändert lassen und Rücksprache halten.
- [x] Alternativ, wenn bereits eine geeignete lokale HTML-Ausgabe existiert: bei Textänderung mit Debounce aktualisieren und dieselbe Renderer-Pipeline wie beim Versand verwenden. Keine zusätzliche Markdown-Preview-Infrastruktur ohne Notwendigkeit schaffen.
- [x] Nur den eigentlichen Nachrichtentext rendern, nicht To/Cc/Bcc/From oder sonstige MIME-Header. Fokus bleibt beim Schreiben in Neovim; keine neuen Fenster bei jeder Aktualisierung. Live-Preview beim Schließen des Entwurfs sauber beenden.

## 8. Abnahmetests und Dokumentation

- [x] Build und Start auf dem vorhandenen macOS/Apple-Silicon-System prüfen.
- [ ] Synthetische Plain-Text-, Multipart-, HTML-, Unicode-, CID-Bild-, Newsletter- und Tabellen-Nachrichten darstellen; auch defekte oder große Nachrichten testen.
- [ ] Sicherheitstests: Skripte/Events, Formulare, Iframes, Meta-Refresh, externe Bilder inklusive Tracking-Pixel, CSS-URLs/Imports, srcset, externe Fonts, SVG, Weiterleitungen, nicht erlaubte URL-Schemes, Pfadtraversierung und Symlinks. Mit kontrolliertem lokalem Test-Endpunkt und geeigneter Netzwerkbeobachtung prüfen, dass vor expliziter Freigabe keine unerlaubten Requests stattfinden. Keine echten Tracker verwenden.
- [x] Falls optionale Bildfreigabe implementiert: kontrollierter Test der Freigabe, Redirect- und Zielvalidierung, Ressourcenbegrenzung sowie Reset beim Nachrichtenwechsel. Bei fehlender Verifikation deaktiviert lassen.
- [ ] Externe Links, Bestätigung, Vim-Keybindings, Suche, Zoom, Fensterwiederverwendung, schneller Nachrichtenwechsel, Fokus und AeroSpace-Zuordnung prüfen.
- [x] Sicherstellen, dass Anzeigen keine Tags, Read-Flags, Maildir-Dateien oder IMAP-Daten ändert.
- [x] Versandvorschau und Live-Markdown-Preview mit synthetischen Entwürfen prüfen. Keine echten E-Mails versenden. Prüfen, dass ein Preview-Update den Editor nicht unterbricht.
- [x] Prüfen, dass die normale Neovim-Konfiguration und der Standardbrowser unverändert sind und bestehende Mailfunktionen weiter funktionieren. Git-Diff kontrollieren.
- [ ] Installations-, Update-, Deinstallations- und Aufrufanleitung, Keybindings, Schnittstelle, Sicherheitsmodell, bekannte Einschränkungen und Messergebnisse dokumentieren.
- [x] Nur tatsächlich implementierte und getestete TODOs abhaken. Nicht getestete Punkte offen lassen; Blocker, notwendige Rückfragen, geänderte Dateien, Testresultate und eigenständig getroffene technische Entscheidungen im Abschlussbericht nennen.

## Stand 03.12.2026

Die abgehakten Punkte wurden mit Swift-Build/Signaturprüfung, isolierten Neovim- und MIME-Tests sowie sichtbaren Tests mit synthetischen Dokumenten geprüft. Der lokale HTTP-Test-Endpunkt registrierte bei absichtlich unsanitisierter Testdatei mit Bild, CSS, Frame, Meta-Refresh und Skript null Requests. Ein Symlink als Eingabedatei wurde sichtbar abgewiesen. `O`, `p`, Body-only-Live-Updates, der Wechsel mit verspäteten Ladeergebnissen, Link-Bestätigung mit Abbruch, Suche, Fensterwiederverwendung und Bereinigung wurden geprüft; keine produktive Mail wurde geöffnet oder versendet. Nach dem letzten Build wurden `Cmd+f`, normale Texteingabe im Suchfeld und `Cmd+w` an der installierten App geprüft. Details stehen in `config/mailviewer/README.md`.

Offen bleiben insbesondere vollständige macOS-Shortcut-/Light-Dark-Tests, der Sichttest einer großen Nachricht, die übrigen Sicherheitsvektoren, positive Standardbrowser-Übergabe und eine Messung bis zum sichtbaren Inhalt. Vim-Scrollen, Suche, Trefferwechsel, Zoom und Hilfe wurden sichtbar geprüft. Ein aus synthetischem MIME aufgelöstes CID-PNG und der Platzhalter für ein fehlendes Bild wurden im WebKit-Fenster angezeigt; beschädigte MIME-Daten wurden ebenfalls geprüft. Nach freigegebenem AeroSpace-Reload stand der Viewer in `M`; der ergänzte Launcher wechselte beim expliziten Kaltstart nach `M` und fokussierte den Viewer. Ein `--background`-Aufruf erhielt den zuvor fokussierten Workspace und das Fenster. Über 20 MiB wird eine verständliche Größenwarnung ausgegeben. Die optionale Freigabe externer Bilder ist bewusst deaktiviert. Das normale `markdown-preview.nvim` bleibt unverändert; die zuvor freigegebene private Mail-Vorschau nutzt dessen Server nicht.

## Nicht Bestandteil dieser Aufgabe

Kein allgemeiner Webbrowser, kein neuer Mailclient, keine eigene IMAP-/SMTP-/MIME-Infrastruktur, kein neues Adressbuch, keine Änderung der allgemeinen Neovim-Konfiguration, keine neue Telescope-Mailsuche, keine zusätzlichen Mailfunktionen außerhalb dieser TODO. Bestehende Workflow-TODOs nicht pauschal abarbeiten.

## Technische Referenzen

- https://developer.apple.com/documentation/webkit/wkwebview
- https://developer.apple.com/documentation/webkit/wkwebviewconfiguration
- https://developer.apple.com/documentation/webkit/wkwebpagepreferences/allowscontentjavascript
- https://developer.apple.com/documentation/webkit/wkwebsitedatastore/nonpersistent()
- https://developer.apple.com/documentation/webkit/wkcontentruleliststore
- https://developer.apple.com/documentation/webkit/wkcontentworld
- https://notmuchmail.org/manpages/notmuch-show-1/

Die konkrete Implementierung und Verfügbarkeit der APIs anhand des installierten SDK und der vorhandenen Plugins prüfen. Sicherheitsanforderungen nicht aus Bequemlichkeit abschwächen.
