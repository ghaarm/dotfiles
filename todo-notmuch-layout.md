# TODO: Notmuch – Sidebar und Three-Pane-View

## 1. Ziel und Rahmenbedingungen

Die bestehende Notmuch-Integration im separaten Neovim-Mailprofil (`NVIM_APPNAME`, tatsächlichen Namen im Repository prüfen) soll zu einem Mailclient mit dauerhaft verfügbarer Dreispaltenansicht erweitert werden. Die vorhandene `AGENTS.md` ist verbindlich zu beachten.

- [x] Zunächst die bestehende Konfiguration, Startskripte, installierten Plugin-Versionen, Keybindings und Maildir-/Kontenstruktur analysieren.
- [x] Nur die für diese Aufgabe erforderlichen Dateien des Mailprofils ändern. Das normale Neovim-Profil, Kitty-/AeroSpace-Konfiguration, IMAP-/SMTP-Einstellungen, Synchronisation und Adressbuchintegration unverändert lassen, sofern keine ausdrücklich genehmigte Änderung nötig ist.
- [x] Nordfox, Lualine, Flash, Surround, vorhandene Vim-Optionen und persönliche Keybindings beibehalten. Bei Konflikten vor Änderungen an bestehenden Belegungen nachfragen.
- [x] Keine Änderungen an installierten Plugin-Dateien, keine ungefragten Updates anderer Plugins, keine Zugangsdaten oder realen Mailinhalte in Git, keine Commits oder Pushes ohne Aufforderung.

## 2. Gewünschte Ansicht

```text
+----------------------+------------------------------+----------------------------------+
| MAILBOXES            | MESSAGES                     | MESSAGE                          |
|                      |                              |                                  |
| All Inboxes (12)     | 18:42 Müller   Besprechung   | Subject: Besprechung             |
| Unread (8)           | 16:15 Schmidt  Rückmeldung   | From: Martin Müller              |
|                      | 14:07 GitHub   Pull request  | To: ...                          |
| v Konto 1           | 12:30 Weber    Unterlagen    | Date: ...                        |
|   Inbox              |                              |                                  |
|   Sent               |                              | Hallo,                           |
|   Drafts             |                              | ...                              |
|   Archive            |                              |                                  |
| > Konto 2           |                              | Attachments: Unterlagen.pdf      |
| > Konto 3           |                              |                                  |
| > Konto 4           |                              |                                  |
| > Konto 5           |                              |                                  |
+----------------------+------------------------------+----------------------------------+
```

- [x] Drei vertikale, nebeneinanderliegende Neovim-Fenster im selben Tab: links Ordner/Konten, mittig Nachrichten bzw. Threads, rechts Vorschau.
- [x] Beim bestehenden Mail-Startbefehl direkt den gemeinsamen Posteingang in dieser Ansicht öffnen; Fokus initial in der Nachrichtenliste.
- [x] Startwerte: Sidebar ca. 24 Zeichen, Rest etwa 40 % Nachrichtenliste und 60 % Vorschau. Größen konfigurierbar; bei kleinen Fenstern sinnvoll verkleinern oder Vorschau ausblenden.
- [x] Fenster wiederverwenden; keine neuen Splits pro Nachricht oder Ordnerwechsel erzeugen. Normale Neovim-Fensternavigation erhalten.

## 3. Sidebar installieren und konfigurieren

- [x] `miksa234/notmuch-sidebar.nvim` über die bestehende Pluginverwaltung (Lazy.nvim, sofern weiterhin verwendet) ausschließlich im Mailprofil integrieren. Abhängigkeit: `yousefakbar/notmuch.nvim`; vorhandene Notmuch-Konfiguration nicht duplizieren oder überschreiben.
- [x] Tatsächlich installierte Version und API prüfen. Dokumentation: https://github.com/miksa234/notmuch-sidebar.nvim und https://github.com/yousefakbar/notmuch.nvim.
- [x] Vorhandene Konten und lokale Maildir-Pfade übernehmen. Keine fiktiven Accountnamen oder Pfade einsetzen. Die dokumentierten Sidebar-Optionen `accounts`, `views`, `sidebar`, `unread`, `keymaps` anhand des installierten Stands konfigurieren.
- [x] Gemeinsamen Posteingang sowie globale Ungelesen-Ansicht anbieten. Darunter alle eingerichteten Konten mit ihren tatsächlich vorhandenen Ordnern: Inbox, Sent, Drafts, Archive, Trash, Spam/Junk und weitere Unterordner, soweit vorhanden.
- [x] Ordnernamen und Notmuch-Abfragen pro Konto korrekt zuordnen; keine Vermischung gleichnamiger Ordner verschiedener Konten. Gemeinsamer Posteingang soll die tatsächlichen Inbox-Ordner erfassen und keine archivierten Nachrichten enthalten.
- [x] Ungelesene Nachrichten pro Konto/Ordner anzeigen; nach Synchronisation und expliziten Statusänderungen aktualisieren, ohne blockierende Abfragen bei jeder Cursorbewegung.
- [x] Konten und Unterordner auf-/zuklappbar machen; Zustand bei Ordnerwechsel und Refresh erhalten. Bestehende Plugin-Funktionen bevorzugen, fehlende Funktionen lokal ergänzen. Keine nicht vorhandenen API-Optionen erfinden.

## 4. Nachrichtenliste und permanente Vorschau

- [x] Vorhandene Notmuch-Such-/Inbox- und Thread-Ansichten wiederverwenden. Ordnerauswahl per Enter aktualisiert nur die mittlere Liste und die dazugehörige Vorschau.
- [ ] Nachrichtenliste zeigt nach Möglichkeit Datum, Absender, Betreff, Ungelesen-Status und im Unified Inbox die Kontozugehörigkeit. Bestehendes Format soweit sinnvoll übernehmen.
- [x] Automatische Vorschau beim Navigieren durch die mittlere Liste (z. B. `j`/`k`) mit konfigurierbarem Debounce, initial ca. 150 ms.
- [x] Vorschau asynchron aus lokalem Notmuch-Index laden; schnelle Cursorbewegungen dürfen nicht blockieren. Veraltete Requests abbrechen oder deren Ergebnisse verwerfen. Leere Ordner, Fehler und gelöschte Nachrichten sauber behandeln.
- [x] Stabile Message-/Thread-IDs und Kontokontext aus den tatsächlichen Plugin-Daten verwenden, nicht Betreff oder sichtbare Zeilennummer als Identität. Thread-Ansicht erhalten; bei mehreren Nachrichten eine nachvollziehbare Auswahl der aktuell gezeigten Nachricht/Thread-Inhalte gewährleisten.
- [x] Rechts Betreff, Absender, Empfänger, Datum, Mailtext und vorhandene Anhänge anzeigen. Vorhandene MIME-/HTML-Textdarstellung nach Möglichkeit wiederverwenden; kein automatisches Laden externer Bilder, Tracking-URLs oder aktiver Inhalte.
- [x] Passive Vorschau ist strikt lesend: weder `unread` entfernen noch Maildir-Flags, Tags, Ordner oder Serverzustand verändern. Falls der vorhandene Thread-Viewer beim Öffnen Status ändert, für die passive Vorschau einen separaten read-only Renderer verwenden, z. B. mit `notmuch show --format=json` und geeigneter ID-Abfrage. `notmuch show` ist dokumentiert unter https://notmuchmail.org/doc/latest/man1/notmuch-show.html.
- [x] Erst explizites Öffnen per Enter verwendet die normale Lesefunktion bzw. markiert nach bestehender Semantik die ausgewählte Nachricht als gelesen. Keine unbeabsichtigte Markierung aller Nachrichten eines Threads durch die Vorschau. Fokus beim automatischen Aktualisieren in der Liste belassen; explizites Öffnen erlaubt Navigation in der rechten Ansicht.
- [ ] Bestehende Funktionen für Antworten, Allen antworten, Weiterleiten, Anhänge, Löschen, Archivieren, Verschieben und Schreiben weiterverwenden. Keine neue Synchronisations- oder Versandlogik implementieren. Aktionen müssen sich auf die richtige Nachricht und das richtige Konto beziehen; keine destruktiven Aktionen allein durch Navigation.

## 5. Bedienung und technische Umsetzung

- [x] Bestehende Belegungen prüfen und bevorzugt weiterverwenden. Vorschläge für buffer-lokale Mappings, nur sofern konfliktfrei:

| Taste | Funktion |
| --- | --- |
| `j` / `k` | Ordner- bzw. Nachrichtenliste navigieren |
| `Ctrl-w h` / `Ctrl-w l` | Zwischen Fenstern wechseln (vorhandene Colemak-Belegungen bevorzugen) |
| `Enter` | Ordner auswählen / Nachricht explizit öffnen |
| `Space` | Konto oder Ordner in der Sidebar auf-/zuklappen (nur falls konfliktfrei) |
| `r` / `R` / `f` | Antworten / Allen antworten / Weiterleiten (falls bestehende Mail-Mappings dies vorsehen) |
| `p` | Vorschau ein-/ausblenden (falls frei) |

- [x] Eigenes Lua-Modul für fehlende Layout-/Preview-Funktionen anlegen, z. B. `lua/mail/layout.lua` und `lua/mail/preview.lua`, angepasst an die tatsächliche Repository-Struktur. Öffentliche Plugin-Schnittstellen bevorzugen; unvermeidbare interne Schnittstellen in einem kleinen Adapter kapseln und dokumentieren. Falls Plugin-Fork oder größere Architekturänderung nötig wird, vorher nachfragen.
- [x] Autocommands auf relevante Mailbuffer beschränken; Timer, Jobs und Autocommands bei Schließen bereinigen. Wiederholte Initialisierung darf keine Duplikate erzeugen.
- [ ] Sidebar und Vorschau einzeln ein-/ausblendbar, über dokumentierte Befehle wiederherstellbar. Entwürfe, Telescope, Oil und sonstige Popups dürfen nicht durch automatische Layout-Wiederherstellung gestört werden.

## 6. Tests und Abschluss

- [x] Mit synthetischen Maildaten oder einem isolierten Test-Maildir prüfen: drei Fenster beim Start, alle vorhandenen Konten, gemeinsame Inbox, individuelle Ordner, Refresh, Expand/Collapse und leere Ansichten.
- [x] Schnelles Navigieren und Wechseln zwischen Ordnern testen: rechts stets passende Vorschau, keine veralteten Ergebnisse, keine zusätzlichen Splits, kein Fokusverlust.
- [ ] Vor und nach passiver Vorschau `unread`-Status prüfen; explizites Öffnen separat testen. Kontozuordnung, Antwort, Weiterleitung, Entwürfe und Anhänge mit Testdaten prüfen. Keine echten Mails versenden, löschen, verschieben oder ungelesene Nachrichten testweise als gelesen markieren ohne Zustimmung.
- [ ] Normales Neovim-Profil auf unveränderte Konfiguration prüfen; bestehende Mail-Funktionen nicht regressieren lassen. Syntax-/Startup-Tests im Mailprofil ausführen; echte Laufzeit- und UI-Tests, soweit möglich, getrennt dokumentieren.
- [x] Erledigte Punkte in dieser Datei abhaken. Abschließend geänderte Dateien, tatsächliche Mappings, Startbefehl, verwendete APIs, Testergebnisse und offene Punkte nennen. Nicht ausgeführte Tests ausdrücklich kennzeichnen.

## Offene Nachweise und Grenzen (28.11.2026)

- Die bestehende Threadliste zeigt Datum, Absender, Betreff und Tags, aber keine Konto-ID direkt in der Unified Inbox. Eine Kontoanzeige in der Liste erfordert zusätzliche Abfragen pro Thread und bleibt offen.
- Fehlerfälle, HTML-Rendering und ein Thread mit zwei Nachrichten wurden isoliert geprüft; eine sichtbare GUI-Prüfung steht noch aus.
- `notmuch.nvim` v0.5.0 bietet mit `R` eine Antwort über `notmuch reply`; dessen Standard ist „an alle“. Eine eigene Aktion „nur dem Absender antworten“ und eine Weiterleiten-Aktion sind nicht vorhanden. Antwort, Entwürfe und Versand wurden im Layout-Test nicht durchgespielt; produktive Mailaktionen blieben unangetastet.
- Entwürfe, Telescope und Oil wurden nicht in einer sichtbaren UI gegen automatische Layout-Wiederherstellung geprüft. Das lokale Modul stellt Fenster nur über explizite Befehle wieder her.
- Ein sichtbarer Kitty-Lauf mit echten Mails und ein Sync während geöffneter Dreispaltenansicht stehen noch aus. Das normale Neovim-Profil wurde nicht editiert; ein vollständiger Regressionstest aller Mailfunktionen steht aus.
