# TODO: Notmuch.nvim – Mail-Workflow erweitern

## Ziel

Die bestehende separate Neovim-Mail-Anwendung zu einem zuverlässigen, schnellen Mailclient für fünf IMAP-/SMTP-Konten erweitern. Neovim bleibt die primäre Oberfläche zum Lesen, Suchen, Organisieren und Schreiben von E-Mails. Der Browser dient ausschließlich als ergänzender HTML-Renderer und als Live-Vorschau beim Schreiben.

Als Inspiration dienen die Compose- und MIME-Funktionen von NeoMutt sowie der Workflow von Ben Vallack. Es soll jedoch weder NeoMutt als zusätzliches Backend noch eine zweite Mail-Anwendung entwickelt werden.

## Verbindliche Vorgaben

- Die `AGENTS.md` des Repositories beachten.
- Änderungen ausschließlich auf die in dieser Datei beschriebenen TODO-Aufgaben begrenzen. Keine zusätzlichen Features, Refactorings, allgemeinen Plugin-Updates oder sonstigen Optimierungen durchführen.
- Nur Dateien und Codeabschnitte ändern, deren Anpassung zur Erfüllung der TODOs erforderlich ist. Bei notwendigen Auswirkungen auf andere Funktionen oder Konfigurationen vor der Umsetzung Rücksprache halten.
- Die bestehende Mail-Konfiguration, ihre Infrastruktur, das Nordfox-Farbschema, das Look and Feel, vorhandene Keybindings sowie allgemeine Bedienungsplugins (z. B. Flash, Surround) erhalten. Ausschließlich ausdrücklich beauftragte Keybindings ändern. Bei Konflikten nachfragen.
- Die normale Neovim-Konfiguration unverändert lassen. Vorhandene Plugin-Spezifikationen, Optionen und Keybindings daraus in das separate Mail-Profil übernehmen, sofern sie für diese Aufgaben benötigt werden. Bestehende GNU-Stow-Struktur respektieren.
- Vorhandene Funktionen von `notmuch.nvim` und `notmuch-sidebar.nvim` sowie bestehende lokale Erweiterungen bevorzugt verwenden. Nur tatsächlich fehlende Funktionen implementieren. Keine installierten Plugin-Dateien direkt verändern. Falls ein Fork oder eine Anpassung außerhalb der vorhandenen Schnittstellen erforderlich ist, vorher Rücksprache halten.
- Keine zweite IMAP-/SMTP-Infrastruktur, keine neue Mail-Datenbank, keinen vollständigen Browser-Mailclient und keinen Wechsel zu NeoMutt, Himalaya oder aerc einrichten.
- Zugangsdaten weiterhin ausschließlich über die vorhandene sichere Infrastruktur (z. B. macOS-Schlüsselbund) beziehen. Keine Secrets, privaten Mailinhalte, Adressbuchdaten oder aussagekräftigen Mail-Logs im Repository ablegen.
- Keine echten Testmails versenden, keine produktiven Nachrichten ungefragt verändern oder löschen. Tests mit isolierten Fixtures, einer temporären Maildir/Notmuch-Datenbank und einem SMTP-Test-Stub ausführen. Keine Git-Commits oder Pushes ohne ausdrückliche Aufforderung.
- Erledigte TODOs erst nach erfolgreicher Implementierung und geeigneter Prüfung abhaken. Nicht ausführbare Tests und verbleibende Einschränkungen ausdrücklich dokumentieren.

## 0. Bestandsaufnahme

- [x] Tatsächliche Repository-Struktur, `NVIM_APPNAME`, Mail-Startbefehl, Plugin-Versionen und verfügbare APIs prüfen. Vorhandene `todo-notmuch.md` und `todo-notmuch-layout.md` berücksichtigen, sofern vorhanden. Bereits umgesetzte Funktionen nicht erneut implementieren.
- [x] Bestehende Compose-, Reply-, Draft-, Attachment-, SMTP-, Sync-, Tagging- und Kontenlogik nachvollziehen; vorhandene Mappings und Sidebar-/Preview-Module erfassen.
- [x] Die normale Neovim-Konfiguration auf das bereits verwendete Live-Markdown-Preview-Plugin, Telescope, Completion, LuaSnip und Template-Infrastruktur prüfen. Tatsächlichen Pluginnamen und Optionen ermitteln, nicht aus dem Namen der Aufgabe ableiten.
- [x] Für jede nachfolgende Aufgabe feststellen, ob sie bereits vollständig implementiert ist, lediglich Konfiguration benötigt oder eine lokale Erweiterung erfordert. Bereits vorhandene Funktionen nur prüfen und bei nachgewiesenen Defiziten gezielt korrigieren.

# Phase 1 – Grundfunktionen und Zuverlässigkeit

## 1. Reply, Reply All und Forward

- [x] `r`: Antwort nur an den Absender. `notmuch reply --reply-to=sender` verwenden, sofern mit dem vorhandenen Compose-Workflow kompatibel. `Reply-To` korrekt berücksichtigen.
- [x] `R`: Allen antworten (`notmuch reply --reply-to=all`). Eigene Adressen und Aliase entsprechend der konfigurierten Identitäten behandeln; keine versehentlichen Duplikate oder Übernahme fremder Bcc-Empfänger.
- [x] `f`: Inline-Weiterleitung mit leerem Empfängerfeld, `Fwd:`-Betreff, ursprünglichem Absender, Empfänger, Datum, Betreff und Nachrichteninhalt. Normale Dateianhänge übernehmen; eingebettete MIME-Bestandteile konsistent behandeln. Keine Anhänge aus anderen Nachrichten eines Threads übernehmen.
- [x] `F`: Weiterleitung der unveränderten ausgewählten Originalnachricht als `.eml`-Anhang vom MIME-Typ `message/rfc822`. Originaldaten nicht unnötig neu serialisieren. Empfängerfeld leer lassen.
- [x] In Threads die konkret ausgewählte Nachricht anhand ihrer Message-ID verwenden. Keine gesamte Konversation versehentlich zitieren oder weiterleiten.
- [x] Vorhandene Compose-, Draft-, Attachment- und Versandfunktionen wiederverwenden. Reply-, Reply-All- und Forward-Entwürfe eindeutig voneinander unterscheiden und persistente Entwürfe korrekt wiederherstellen.
- [x] Absenderkonto entsprechend Abschnitt 4 bestimmen. Vorhandene which-key-Beschreibungen für die beauftragten Mappings ergänzen.
- [x] Mit lokalen Testnachrichten Reply-To, mehrere To-/Cc-Empfänger, eigene Aliase, Unicode, HTML-only-Mails, mehrere Anhänge und Weiterleitung als `.eml` prüfen.

Technischer Ausgangspunkt: Notmuch unterstützt `notmuch reply --reply-to=sender`, `notmuch reply --reply-to=all` sowie `notmuch show --format=raw`. Die tatsächlich installierte Version und lokale Plugin-Implementierung sind maßgeblich.

## 2. Verschieben, Archivieren, Löschen und IMAP-Synchronisation

Notmuch-Tags sind nicht automatisch identisch mit IMAP-Ordnern. Die gewünschte Wirkung jeder Aktion muss anhand der bestehenden Maildir-, mbsync- und Notmuch-Konfiguration geprüft werden.

- [ ] Die vorhandene Zuordnung der fünf Konten zu Maildir-Pfaden und serverseitigen Ordnern (Inbox, Sent, Drafts, Archive, Trash, Spam und individuelle Unterordner) prüfen. Bereits konfigurierte Ordnernamen übernehmen; keine globalen Ordnernamen voraussetzen.
- [ ] Sicherstellen, dass Lesen/Ungelesen, Archivieren, Verschieben und Löschen konsistent zwischen lokaler Oberfläche, Maildir, Notmuch-Index und IMAP-Server abgebildet werden. Ein bloßes Tag-Update darf nicht fälschlich als serverseitige Verschiebung gelten.
- [ ] Archivierung und Verschieben auf das korrekte Konto begrenzen. Bei mehrfach vorhandener Message-ID die betroffene Maildir-Kopie bzw. den betreffenden Kontokontext eindeutig bestimmen. Keine anderen Konten oder Kopien unbeabsichtigt verändern.
- [ ] Löschen standardmäßig als Verschieben in den kontospezifischen Papierkorb behandeln. Endgültiges Löschen nur nach expliziter Bestätigung; keine automatische produktive Expunge-/Delete-Aktion neu aktivieren. Vorhandene Synchronisations- und Löschoptionen analysieren und bei destruktiven Änderungen vorher Rücksprache halten.
- [ ] Bestehende Synchronisationsjobs beibehalten. Überlappende Sync-/Index-Läufe vermeiden, Fehler erkennbar machen und die UI nach erfolgreicher Synchronisation aktualisieren. Keine vollständige Neuindizierung bei jedem Cursorwechsel oder Programmstart erzwingen.
- [ ] Bei fehlender Verbindung oder fehlgeschlagener Synchronisation keine erfolgreich ausgeführte serverseitige Aktion vortäuschen. Fehlgeschlagene Aktionen und Wiederholungsmöglichkeiten nachvollziehbar darstellen.
- [ ] Lokale Tests mit separater Test-Maildir durchführen. Synchronisationsrichtung, Verschiebungen, UID-Zuordnung, Flags, doppelte Message-IDs, Papierkorb und Wiederholbarkeit prüfen. Soweit ein serverseitiger Test erforderlich ist, einen isolierten Testserver oder ein ausdrücklich freigegebenes Testkonto verwenden. Dry-run bzw. rein lesende Prüfung vor potenziell destruktiven Sync-Schritten; keine Produktionsdaten für Tests ändern.

## 3. Dreispaltenansicht

Die vorhandene Sidebar-/Layout-Erweiterung weiterverwenden bzw. nur fehlende Funktionen ergänzen:

```text
+------------------+---------------------------+--------------------------------+
| MAILBOXES        | MESSAGES                  | MESSAGE / THREAD               |
| All Inboxes      | Absender | Betreff        | From / To / Cc / Date          |
| Unread           | Absender | Betreff        | Subject                        |
| Konto 1          | Absender | Betreff        |                                |
|   Inbox          | ...                       | Nachrichtentext                |
|   Sent           |                           |                                |
|   Drafts         |                           | Attachments                    |
|   Archive        |                           |                                |
| Konto 2 ...      |                           |                                |
+------------------+---------------------------+--------------------------------+
```

- [x] `notmuch-sidebar.nvim` und vorhandene lokale Sidebar-Module prüfen. Links Unified Inbox, individuelle Konten, relevante Ordner und ungelesene Nachrichten anzeigen. Vorhandene Auf-/Zuklappfunktionen und Ordnerzuordnungen nutzen bzw. ergänzen, sofern erforderlich.
- [x] Mittig die vorhandene Nachrichtenliste anzeigen. Beim Wechsel des Ordners/Kontos die zugehörige Suchabfrage ausführen und den Kontokontext erhalten.
- [x] Rechts eine dauerhafte, schreibgeschützte Nachrichtenvorschau anzeigen. Vorschau asynchron aktualisieren, mit ca. 150 ms Debounce nach Cursorbewegungen (konfigurierbar). Veraltete Ergebnisse verwerfen; keine zusätzlichen Fenster pro Nachricht erzeugen.
- [x] Die passive Vorschau darf Nachrichten nicht als gelesen markieren. Die Markierung erfolgt erst beim expliziten Öffnen bzw. einer bestehenden ausdrücklichen Read-Aktion. Preview und bewusstes Öffnen logisch trennen.
- [x] Beim Wechsel zwischen Ordnern, leeren Ergebnissen, Resize, Schließen/Öffnen von Sidebar oder Preview und nach Sync-Updates konsistentes Layout und Fokus erhalten. Bestehende Neovim-Fensternavigation nutzen.
- [ ] Beim Start des Mail-Profils die vorhandene Dreispaltenansicht mit Unified Inbox öffnen, sofern dies nicht bereits funktioniert. Compose- und Draft-Fenster dürfen das Layout nicht dauerhaft beschädigen.
- [ ] Bei schnellen Cursorbewegungen, leeren Ordnern, Threads, langen Nachrichten und mehreren Konten testen. Look and Feel und vorhandene Keybindings beibehalten.

## 4. Absenderkonto und SMTP-Zuordnung

- [x] Bei Reply und Reply All das ursprüngliche Empfangskonto anhand des Maildir-Kontexts und konfigurierter Identitäten/Aliase ermitteln. Bei Bcc, Mailinglisten, weitergeleiteten Nachrichten und mehreren Kopien keine alleinige Heuristik über den To-Header verwenden.
- [x] Bei Forward nach Möglichkeit dasselbe Konto vorauswählen. Bei neuen Nachrichten aus einer Kontenansicht das betreffende Konto als Standard verwenden. Aus der Unified Inbox die bestehende Standardidentität oder eine explizite Auswahl verwenden; bei Mehrdeutigkeit nachfragen bzw. eine Kontoauswahl anbieten.
- [x] From-Identität, SMTP-Konto, Envelope-Sender und kontospezifischen Sent-Ordner konsistent verknüpfen. Konfigurierte Aliase berücksichtigen.
- [x] Absenderkonto vor Versand eindeutig sichtbar und änderbar machen. Bei nicht auflösbarer oder widersprüchlicher Zuordnung den Versand blockieren, bis eine gültige Identität gewählt wurde.
- [x] Nach erfolgreichem Versand vorhandene Sent-Ablage nutzen. Versandfehler dürfen keinen Entwurf löschen. Falls der Versand erfolgreich war, aber die Sent-Ablage fehlschlägt, getrennt melden und keinen automatischen erneuten SMTP-Versand auslösen.
- [x] Mit mehreren Testidentitäten und einem SMTP-Stub korrekte Zuordnung und Fehlerbehandlung prüfen.

## 5. macOS-Adressbuch und Adressvervollständigung

- [x] Vorhandene Kontakte-Integration (z. B. `contacts-cli`, nvim-cmp, eigene Skripte) prüfen und bevorzugt weiterverwenden. Zugriff auf macOS-Kontakte einschließlich notwendiger macOS-Datenschutzfreigabe prüfen; keine Berechtigungsschutzmechanismen umgehen.
- [x] Im Compose-Buffer Autovervollständigung für To, Cc und Bcc anbieten, vorzugsweise über das bereits verwendete Completion-Plugin. Namen und E-Mail-Adressen suchbar machen, Kontakte mit mehreren Adressen getrennt anzeigen und gültige RFC-konforme Mailbox-Header erzeugen.
- [ ] Bereits bekannte Adressen aus dem Notmuch-Index optional als ergänzende Quelle verwenden, falls vorhandene Infrastruktur dies unterstützt. Duplikate vermeiden.
- [ ] Falls für die Kontaktauswahl sinnvoll, das bereits vorhandene Telescope-Plugin wiederverwenden. Keine neue allgemeine Telescope-Mailsuche implementieren.
- [x] Kontaktabfragen asynchron bzw. ohne spürbare Verzögerung im Insert Mode durchführen. Keine vollständigen Adressbuchdaten in Git, Debug-Logs oder persistente öffentliche Dateien schreiben.
- [x] Bei verweigertem Kontaktzugriff verständlichen Hinweis geben; manuelle Adresseingabe muss weiterhin funktionieren. Mit Testkontakten, Umlauten, Mehrfachadressen und fehlenden Berechtigungen prüfen.

# Phase 2 – Darstellung, Compose und Versand

## 6. HTML-E-Mails im Browser öffnen

Die normale Textansicht in Neovim bleibt Standard. Bei Bedarf soll die ausgewählte Nachricht über ein konfliktfreies Mapping (z. B. `O`, sofern frei) im bestehenden Browser geöffnet werden.

- [x] Vorhandene HTML-/Browser-Funktion prüfen. MIME-Struktur der ausgewählten Nachricht auslesen, HTML-Teil korrekt dekodieren (Charset, Transfer-Encoding, `multipart/alternative`, `multipart/related`). Falls kein HTML vorhanden ist, eine sicher HTML-escaped Textansicht verwenden.
- [x] Inline-Bilder über `cid:` auf lokal extrahierte, zulässige MIME-Bestandteile abbilden. Keine beliebigen Dateipfade aus der E-Mail verwenden. Bei fehlenden/ungültigen Referenzen einen sicheren Fallback anzeigen.
- [x] HTML mit einer etablierten Bibliothek sanitizen. Skripte, Event-Handler, Formulare, iframes, aktive Inhalte, Meta-Refresh, externe Stylesheets/Fonts, CSS-Netzwerkzugriffe und sonstige automatische externe Ressourcen standardmäßig blockieren. Keine Remote-Bilder oder Tracking-Pixel automatisch nachladen.
- [ ] Eine restriktive Content Security Policy als zusätzliche Schutzschicht einsetzen, soweit im gewählten Renderer wirksam. Unvertrauenswürdiges HTML nicht direkt als ungeschützte lokale Datei öffnen. Externe Links nur nach bewusstem Anklicken; gefährliche URL-Schemata blockieren. Keine fremden lokalen Dateien aus dem Mail-HTML zugänglich machen.
- [x] Temporäre HTML-Dateien und extrahierte Ressourcen in einem privaten Verzeichnis mit restriktiven Berechtigungen speichern. Lebensdauer, sichere Bereinigung und Aufräumen nach Abstürzen berücksichtigen. Dateinamen und IDs gegen Pfad-Traversal absichern. Keine Nachrichtendaten in öffentliche Web-Verzeichnisse kopieren.
- [x] Falls eine lokale Vorschau über HTTP notwendig ist, nur an Loopback binden und unberechtigte Zugriffe auf Nachrichtendaten verhindern; keine LAN-Freigabe. Den vorhandenen Browser-/Preview-Workflow bevorzugen. Keine vollständige Weboberfläche erstellen.
- [ ] Mit HTML-only, Text-only, CID-Bildern, Tracking-Pixeln, Unicode, manipuliertem HTML und bösartigen Dateinamen testen. Prüfen, dass das Öffnen keine Remote-Ressourcen abruft.

## 7. Markdown schreiben und als HTML versenden

- [x] Die vorhandene Compose-Oberfläche so erweitern, dass der Nachrichtentext in Markdown geschrieben werden kann. Mail-Header und interne Compose-Metadaten nicht als Markdown rendern.
- [x] Vorhandenen geeigneten Markdown-Renderer bevorzugen; andernfalls Pandoc oder eine etablierte Bibliothek verwenden. Keine eigene Markdown- oder MIME-Implementierung von Grund auf entwickeln. Neue Abhängigkeiten nur soweit für diese Aufgabe notwendig einführen und dokumentieren.
- [x] Einen klar sichtbaren Nachrichtenformat-Modus anbieten: Plain Text oder Plain Text + HTML (Markdown). Den bisherigen Standardversand nicht stillschweigend verändern; den gewählten Modus pro Entwurf speichern. Für Markdown-Nachrichten die formatierte HTML- und eine lesbare Textalternative erzeugen.
- [x] Markdown-Funktionen wie Überschriften, Listen, Hervorhebungen, Links, Tabellen, Blockzitate und Codeblöcke unterstützen. Keine JavaScript-Inhalte oder automatischen Remote-Assets in generiertem HTML. E-Mail-taugliches, zurückhaltendes Styling verwenden, nicht das dunkle Editor-Farbschema des Absenders aufzwingen.
- [x] Über die bestehende Versandlogik und eine standardkonforme MIME-Bibliothek `multipart/alternative` mit `text/plain` und `text/html` (UTF-8) erzeugen. Bei Dateianhängen den alternativen Body korrekt in `multipart/mixed` einbetten; erforderliche `multipart/related`-Strukturen für eingebettete Ressourcen erhalten. Encoding, MIME-Grenzen und Dateinamen der Bibliothek überlassen.
- [x] Bcc-Empfänger korrekt an SMTP übergeben, ohne Bcc-Adressen im zugestellten Nachrichtenheader preiszugeben. In-Reply-To/References, Message-ID, Datum, Absenderidentität und Anhangslogik erhalten.
- [x] Beim Speichern von Entwürfen den editierbaren Markdown-Quelltext und das gewählte Format erhalten. Beim Wiederöffnen keine HTML-Rückkonvertierung erzwingen. Reply-/Forward-Zitate und Signaturen korrekt behandeln.
- [x] Tests mit MIME-Parser durchführen: Plain Text, Markdown, Unicode, Tabellen, Zitate, Anhänge, Bcc, Reply-Header und Entwurfs-Roundtrip. Nur SMTP-Stub verwenden.

## 8. Versanddialog / Review before sending

Analog zum Compose-Menü von NeoMutt soll vor dem Versand eine kompakte Neovim-Ansicht die wesentlichen Versandinformationen darstellen. Vorhandene Compose- und Attachment-Fenster wiederverwenden, statt sie neu zu entwickeln.

- [x] Vor jedem tatsächlichen Versand anzeigen: From (inkl. Konto), To, Cc, Bcc, Subject, Nachrichtenformat, ausgewähltes SMTP-Konto sowie alle Anhänge mit Dateiname und möglichst Größe.
- [x] Felder korrigieren, zum Entwurf zurückkehren, Anhänge hinzufügen/entfernen, finale Vorschau öffnen und den Entwurf speichern können. Bestehende Mappings und Auswahlfunktionen (ggf. Telescope) nutzen.
- [x] Vor dem Versand Empfänger, gültiges Absender-/SMTP-Mapping und Lesbarkeit der Anhänge prüfen. Header-Injection verhindern. Fehlende Pflichtangaben blockieren; leerer Betreff und ungewöhnliche Absenderwahl können eine explizite Warnung auslösen.
- [x] Bei typischen Anhangshinweisen im selbst geschriebenen Text (z. B. `anbei`, `im Anhang`, `attached`, `attachment`) und fehlenden Anhängen warnen. Zitierten Text, Signatur und vorhandene Inline-Ressourcen bei der Prüfung berücksichtigen. Warnung muss bewusst übergehbar sein, wenn tatsächlich kein Dateianhang gewünscht ist.
- [x] Finale HTML-/Text-Vorschau mit demselben Renderer und denselben Versandoptionen wie die tatsächlich versendete Nachricht erzeugen. Abweichungen durch das Rendering des Empfänger-Mailclients sind möglich und dürfen nicht als vollständig vermeidbar dargestellt werden.
- [x] Versand ausschließlich nach expliziter Bestätigung. Abbrechen führt zurück zum Entwurf; kein automatischer Versand beim Schließen eines Fensters oder Browsers. Doppeltes Auslösen während laufenden Versands verhindern. Bei Fehler Entwurf und Anhänge erhalten.
- [x] Tests für Abbruch, Empfängerwechsel, fehlende Anhänge, falsches Konto, SMTP-Fehler, doppeltes Auslösen und erfolgreiche Übergabe an den Test-Stub ausführen.

## 9. Quick Look für Anhänge

- [x] In der vorhandenen Attachment-Ansicht die markierte Datei per macOS Quick Look (`qlmanage -p`) anzeigen können, z. B. PDFs und Bilder. Bestehendes Öffnen/Herunterladen weiterhin ermöglichen.
- [x] Falls Anhänge zunächst aus einer E-Mail extrahiert werden müssen, sichere private temporäre Dateien verwenden. Dateinamen sanitizen, keine Shell-Interpolation untrusted Dateinamen; Argumentlisten statt dynamischer Shell-Befehle verwenden.
- [x] Vorschau nur nach ausdrücklicher Benutzeraktion öffnen. Keine Anhänge automatisch ausführen. Temporäre Dateien nicht vor Ende der Vorschau löschen; Bereinigung vorsehen.
- [x] Mit PDF, Bild, Unicode-Dateinamen und fehlender Datei testen. Verhalten bei nicht unterstützten Dateiformaten sauber abfangen.

# Phase 3 – Nur ausgewählte Komfortfunktionen

## 10. Live-Markdown-Preview beim Schreiben

Das Live-Markdown-Preview-Plugin ist bereits in der normalen Neovim-Konfiguration installiert. Es soll ausdrücklich wiederverwendet und nicht durch ein neues Plugin ersetzt werden, sofern technisch möglich.

- [ ] Den tatsächlichen Plugin-Namen, seine Konfiguration, Start-/Stop-Kommandos und Abhängigkeiten aus dem normalen Neovim-Profil ermitteln. Die benötigte Spezifikation und relevante Einstellungen in das separate Mail-Profil übernehmen. Normales Profil unverändert lassen.
- [x] Live-Preview für den Nachrichtenbody im Compose-Buffer bereitstellen; From/To/Cc/Bcc, interne Draft-Metadaten und sonstige Mail-Header nicht in die Markdown-Vorschau übernehmen. Keine persistente zweite Nachrichtendatei als unkontrollierte Kopie erzeugen.
- [x] Bestehende Preview-Keybindings beibehalten bzw. konfliktfrei im Mail-Profil verfügbar machen. Vorschau bewusst start-/stoppbar gestalten. Beim Wechsel zwischen Entwürfen richtige Zuordnung sicherstellen; Hintergrundprozesse und temporäre Dateien aufräumen.
- [x] Live-Vorschau nur lokal betreiben, keine öffentliche/LAN-Freigabe und keine Übertragung privater Mailinhalte an externe Dienste. Externe Inhalte nicht automatisch laden. Falls das vorhandene Plugin keine angemessen private Vorschau erlaubt, vor Einführung einer anderen Lösung Rücksprache halten.
- [x] Möglichst denselben Markdown-Renderer bzw. dieselben Formatierungsregeln wie beim HTML-Versand nutzen. Wenn das vorhandene Plugin technisch einen anderen Renderer nutzt, diese Abweichung dokumentieren und die finale Versandvorschau aus Abschnitt 8 als maßgebliche Kontrolle beibehalten.
- [x] Testen, dass Bearbeitungen im Body aktualisiert werden, Header nicht erscheinen, mehrere Entwürfe nicht verwechselt werden und Stop/Close keine sensiblen Dateien oder laufenden Dienste zurücklässt.

## 11. Kontospezifische Signaturen und Templates

- [x] Vorhandene Signaturkonfiguration prüfen und pro Absenderidentität bzw. Konto eine Signatur hinterlegen können. Tatsächliche Signaturinhalte nicht erfinden. Konfiguration und Speicherort so wählen, dass sensible Inhalte nicht ungewollt in Git gelangen.
- [x] Signaturen bei neuen Nachrichten, Antworten und Weiterleitungen entsprechend konfigurierbaren Regeln einfügen. Bei Replies die Signatur vor dem zitierten Verlauf platzieren, sofern dies zum bisherigen Workflow passt. Standardmäßigen Plain-Text-Signaturtrenner (`-- `) bei Bedarf unterstützen.
- [x] Signatur im Compose-Buffer editierbar und entfernbar halten. Bei erneutem Öffnen eines Entwurfs keine zweite Signatur einfügen. Beim Kontowechsel eine bereits automatisch eingefügte, unveränderte Signatur kontrolliert ersetzen; manuell geänderte Signaturen nicht ungefragt überschreiben.
- [x] Templates für wiederkehrende Nachrichten bereitstellen: global oder kontospezifisch, mit optionalem Betreff und Body. Vorhandene LuaSnip-/Template-Infrastruktur bevorzugt verwenden. Platzhalter editierbar halten, keine unaufgefordert versandfertigen Empfänger oder Anhänge übernehmen.
- [x] Template-Auswahl bei Bedarf mit dem bereits vorhandenen Telescope-Plugin umsetzen; keine zusätzliche Picker-Infrastruktur einführen. Auswahl fügt Inhalt in den aktuellen Entwurf ein und versendet nichts. Bei bereits vorhandenem Body vor einer Überschreibung warnen.
- [x] Signaturen und Templates müssen sowohl mit Plain Text als auch Markdown-/HTML-Versand sowie Live-Vorschau und persistenten Entwürfen funktionieren.
- [x] Tests für neue Nachricht, Reply, Forward, Kontowechsel, Wiederöffnen eines Drafts, manuelle Bearbeitung und Template-Auswahl durchführen.

# Abnahme und Abschluss

## 12. Integrationsprüfung

- [x] Separate Neovim-Mail-Anwendung startet wie bisher; normale Neovim-Konfiguration ist unverändert. Vorhandene Plugins, Farbschema, eigene Navigation und allgemeine Keybindings funktionieren weiter.
- [x] Alle fünf Konten bzw. vorhandene Testrepräsentationen lassen sich korrekt unterscheiden. Unified Inbox, Sidebar, Nachrichtenliste und Vorschau arbeiten zusammen.
- [x] Reply, Reply All, Forward und Forward as Attachment verwenden die richtige Nachricht und Absenderidentität.
- [ ] Archivieren/Verschieben/Löschen und gelesen/ungelesen sind mit der vorhandenen Sync-Architektur konsistent. Nicht verifizierte serverseitige Wirkungen ausdrücklich kennzeichnen.
- [ ] Kontakte, Markdown-Compose, Live-Preview, HTML-Browseransicht, Versanddialog, Quick Look, Signaturen und Templates funktionieren ohne unerwünschte Änderungen an bestehenden Features.
- [x] Keine privaten Daten in Test-Fixtures, Versionskontrolle oder Diagnoseausgaben. Keine unbeabsichtigten SMTP-/IMAP-Aktionen. Bei Fehlern bleiben Entwürfe erhalten.
- [ ] Syntax- und geeignete Headless-Neovim-Tests sowie interaktive Prüfungen durchführen, soweit die Umgebung dies zulässt. Keine erfolgreichen macOS-/Browser-/Server-Tests behaupten, wenn sie nicht tatsächlich ausgeführt wurden.

## 13. Dokumentation

- [x] Die vorhandene Dokumentation der Mail-Anwendung gezielt um neue Funktionen, Mappings, notwendige Abhängigkeiten, Konfigurationsoptionen und Testhinweise ergänzen. Keine allgemeine Dokumentationsumstrukturierung.
- [x] Abschlussbericht: geänderte Dateien, pro Aufgabe verwendete vorhandene bzw. neue Funktionen, tatsächliche Testergebnisse, offene TODOs, notwendige manuelle Schritte und Entscheidungen, die der Nutzer prüfen muss.
- [x] Diff auf Änderungen außerhalb des Auftrags prüfen. Unbeteiligte Dateien und bestehende Nutzeränderungen unangetastet lassen. Nur erfolgreich umgesetzte und geprüfte Aufgaben abhaken.

## Stand der offenen Punkte (29.11.2026)

- Abschnitt 2 bleibt offen. Produktiv ist nur ein Konto eingerichtet. Auf Wunsch bleiben `Sync PullNew PullFlags`, `Remove None` und `Expunge None` unverändert; damit wäre eine serverseitige Verschiebung oder Papierkorb-Aktion nicht zuverlässig. `PushNew` allein würde nur eine Zielkopie erzeugen. Kein produktiver Move, Delete oder Expunge wurde aktiviert oder getestet. Auch neue lokale Sent-Kopien werden so nicht automatisch auf den IMAP-Server übertragen.
- Für Abschnitt 3 fehlen sichtbare Prüfungen mit langen Nachrichten, Resize sowie Schließen und Wiederöffnen von Compose-/Draft-Fenstern. Die bestehende Layout-Logik wurde mit zwei und fünf synthetischen Konten headless geprüft.
- Die optionalen Notmuch-Adressvorschläge und eine separate Telescope-Kontaktauswahl wurden nicht ergänzt; die vorhandene asynchrone nvim-cmp-Kontaktquelle erfüllt die benötigte Eingabe bereits.
- Für Abschnitt 6 fehlen ein sichtbarer Browser-Test und eine Beobachtung tatsächlicher Netzwerkrequests. Sanitizer, CID-Daten, Dateirechte und CSP wurden mit synthetischem HTML und gestubbtem Browser geprüft.
- Bei Abschnitt 10 wurde die Plugin-Übernahme nach Prüfung und ausdrücklicher Freigabe durch eine private lokale Vorschau ersetzt: `markdown-preview.nvim` bietet keinen Zugriffsschutz für seinen lokalen HTTP-Server und kann externe Ressourcen laden. Der erste Checkbox-Text bleibt deshalb unmarkiert.
- Für die Integrationsprüfung fehlen echte IMAP-/SMTP-Konten, fünf reale Identitäten, ein interaktiver macOS-Browser-/Quick-Look-/Kontakte-Test und serverseitige Sent-/Move-/Delete-Prüfungen. SMTP und Bcc wurden ausschließlich mit einem lokalen Stub auf `127.0.0.1` geprüft. Eine `.eml`-Weiterleitung wird sicher blockiert, falls eine ungewöhnliche Originaldatei nicht bytegetreu als `message/rfc822` eingebettet werden kann.

## Explizit nicht Bestandteil dieser Aufgabe

- Neue allgemeine Telescope-Mailsuche, Link-Picker, Mehrfachauswahl/Bulk-Actions, Wiedervorlage/Snooze oder zusätzliche Smart Mailboxes.
- Neue globale Keybindings, Themes, allgemeine Neovim-Optimierung oder Umbau der Dotfiles.
- Vollständiger Browser-Mailclient, neue IMAP-/SMTP-Infrastruktur oder Wechsel des Mailclients.
- Weitere Features aus NeoMutt, Neomd oder Ben Vallacks Workflow, die hier nicht ausdrücklich als TODO genannt sind.

## Referenzen zur technischen Orientierung

Die tatsächlichen Versionen und lokalen APIs vor der Implementierung prüfen. Die Links sind Ausgangspunkte, keine Vorgabe, zusätzlichen Code oder neue Plugins zu installieren.

- https://github.com/yousefakbar/notmuch.nvim
- https://github.com/miksa234/notmuch-sidebar.nvim
- https://notmuchmail.org/manpages/notmuch-reply-1/
- https://notmuchmail.org/manpages/notmuch-show-1/
- https://notmuchmail.org/manpages/notmuch-tag-1/
- https://pandoc.org/MANUAL.html
- https://neomutt.org/guide/
- https://www.youtube.com/watch?v=jhd_AhwR7V0
