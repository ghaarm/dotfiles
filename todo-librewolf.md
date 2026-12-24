# TODO: LibreWolf auf macOS einrichten

## Ziel

LibreWolf als schlanken, weitgehend tastaturgesteuerten Browser
auf meinem MacBook Pro M1 mit macOS einrichten.

Die Konfiguration soll über meine bestehenden Dotfiles und
GNU Stow verwaltet werden.

Wichtig:
- Zen Browser bleibt vorerst installiert und unverändert.
- Keine bestehende Konfiguration überschreiben.
- Bestehende Dotfiles-Struktur respektieren.
- Änderungen möglichst klein und modular halten.
- Keine sensiblen Browserdaten in Git speichern.

## Phase 1: Bestehende Umgebung untersuchen

- [x] Bestehende Dotfiles-Struktur untersuchen.
- [x] Prüfen, wie GNU Stow aktuell verwendet wird.
- [x] Vorhandene Browserkonfigurationen identifizieren.
- [x] Prüfen, ob LibreWolf bereits installiert ist.
- [x] Prüfen, ob ein Brewfile existiert.
- [x] Bestehende Gitignore-Regeln prüfen.
- [x] Vorhandene Farb- und Designkonventionen berücksichtigen.

Nicht ohne Prüfung eine zweite Stow-Struktur anlegen.

## Phase 2: LibreWolf installieren

- [x] LibreWolf über Homebrew installieren, falls noch nicht vorhanden. Bereits installiert: 161.0.1.

    brew install --cask librewolf

- [x] Vorhandenes Brewfile gegebenenfalls ergänzen. Keines vorhanden.
- [x] LibreWolf einmal starten, damit ein Benutzerprofil angelegt wird.
- [x] Tatsächlich verwendetes Profil ermitteln. Über `about:profiles` bestätigt.

Das Profil über `about:profiles` oder `about:support`
identifizieren.

Nicht blind einen Profilnamen annehmen.

Unter macOS befindet sich das Profil üblicherweise unter:

    ~/Library/Application Support/LibreWolf/Profiles/

Der konkrete Pfad muss geprüft werden.

## Phase 3: GNU-Stow-Konfiguration erstellen

Gewünschte logische Struktur:

    dotfiles/
      home/
        librewolf/
          .config/
            librewolf/
              chrome/
                userChrome.css
                userContent.css
                styles/
                  variables.css
                  tabs.css
                  toolbar.css
                  sidebar.css
                  pages.css

Die tatsächliche Struktur an das vorhandene Repository anpassen.

- [x] Neues Stow-Paket `librewolf` anlegen.
- [x] CSS-Dateien im Dotfiles-Repository speichern.
- [x] Modulare Stylesheets erstellen.
- [x] GNU Stow für die Verlinkung nach ~/.config verwenden.
- [x] Das aktive LibreWolf-Profil mit diesen Dateien verknüpfen.
- [x] Existierende Profildateien vorher prüfen und sichern. Keine CSS-Dateien vorhanden; kein Backup nötig.
- [x] Keine Profileinstellungen, Passwörter oder Datenbanken
      durch Symlinks ersetzen.

Die Profilordner enthalten zufällig generierte Namen.

Deshalb keinen festen Profilnamen in das Repository schreiben.

Stattdessen entweder:
- Einen kleinen Installations-/Link-Helper erstellen.
- Oder die erforderlichen Symlinks dokumentieren.

Symlinks müssen auf die Dateien im Stow-Ziel zeigen.

Eine erneute Ausführung soll keine Schäden verursachen.

## Phase 4: CSS-Anpassungen aktivieren

- [x] Prüfen, ob folgende Firefox-Preference aktiviert ist:

    toolkit.legacyUserProfileCustomizations.stylesheets = true

- [x] Falls nötig über LibreWolf-Einstellungen oder
      `about:config` aktivieren.
- [x] Prüfen, ob userChrome.css geladen wird.
- [x] Prüfen, ob userContent.css geladen wird.
- [x] Änderungen nach einem Browserneustart testen.

Die Präferenz nicht über mehrere konkurrierende
Konfigurationsmechanismen gleichzeitig setzen.

## Phase 5: userChrome.css

Ziel: Eine minimalistische und platzsparende Browseroberfläche.

- [x] Browseroberfläche mit userChrome.css gestalten.
- [x] CSS in übersichtliche Module aufteilen.
- [x] Farben und Abstände über CSS-Variablen definieren.
- [x] Tab-Leiste möglichst kompakt halten.
- [x] Adressleiste platzsparend gestalten.
- [x] Unnötige UI-Abstände reduzieren.
- [x] Sidebar anpassbar gestalten.
- [x] Light Mode und Dark Mode unterstützen. Beide Farbvarianten definiert; Light Mode noch nicht visuell geprüft.
- [x] macOS-Fenstersteuerung nicht beschädigen. Im Fenstermodus sichtbar, Vollbild getestet.
- [ ] Vollbildmodus und mehrere Monitore testen. Vollbild geprüft; Mehrmonitorbetrieb offen.

Gewünschtes Design:
- Minimalistisch
- Kompakt
- Klare visuelle Hierarchie
- Möglichst wenig UI-Overhead
- Keine unnötigen Animationen

Zunächst nur kleine, reversible CSS-Änderungen vornehmen.

Keine umfangreichen fremden Themes ungeprüft übernehmen.

## Phase 6: userContent.css

Diese Datei soll getrennt von userChrome.css bleiben.

- [x] userContent.css erstellen.
- [x] CSS für interne Browserseiten modular organisieren.
- [x] Startseite und neue Tabs bei Bedarf gestalten. Standarddarstellung belassen.
- [x] Eigene Farben über variables.css ermöglichen.
- [x] Website-spezifische Regeln nur bei Bedarf hinzufügen. Keine erforderlich.

Wichtig:
- Nicht pauschal das CSS sämtlicher Webseiten verändern.
- Keine Formulare, Buttons oder Eingabefelder unbenutzbar machen.
- Keine Styles verwenden, die wichtige Informationen verbergen.

## Phase 7: Vim-Keybindings

LibreWolf möglichst vollständig per Tastatur bedienen.

Bevorzugte Erweiterung: Tridactyl.

- [x] Kompatibilität der aktuellen Tridactyl-Version prüfen. AMO 1.25.1 unterstützt Firefox ab 94; LibreWolf 161.0.1.
- [x] Tridactyl installieren bzw. Installationsschritte dokumentieren. Dokumentiert, nicht installiert.
- [ ] Native Tastenkombinationen zunächst testen.
- [x] Prüfen, welche Funktionen ohne Native Messenger verfügbar sind. Dokumentiert; nicht praktisch getestet.
- [ ] Optional Native Messenger einrichten.
- [x] Konfiguration bei Bedarf in GNU Stow integrieren. Ohne Native Messenger keine `tridactylrc` nötig.

Gewünschte Bedienung:

    j / k     Scrollen
    h / l     horizontale Navigation, falls unterstützt
    gg / G    Seitenanfang / Seitenende
    f         Link-Hints
    H / L     Zurück / Vorwärts
    J / K     Nächster / vorheriger Tab
    /         Seitensuche

Konflikte mit macOS-, AeroSpace- und Browser-Shortcuts prüfen.

Tridactyl-Konfiguration möglichst in einer eigenen Datei
verwalten, beispielsweise:

    ~/.config/tridactyl/tridactylrc

Bestehende Keybindings nicht ungefragt verändern.

## Phase 8: Weitere Browser-Einstellungen

- [x] LibreWolf-Standardeinstellungen dokumentieren.
- [x] Relevante Privacy-Einstellungen beibehalten.
- [x] Prüfen, ob eine user.js überhaupt erforderlich ist. Nicht erforderlich.
- [x] Bei Bedarf librewolf.overrides.cfg prüfen. Nicht erforderlich.
- [x] Keine unnötigen Firefox-Hardening-Pakete ergänzen.
- [x] Standardbrowser nicht automatisch ändern.
- [x] Bestehende Zen-Konfiguration nicht verändern.

Datenschutzfunktionen nicht allein zur Performanceverbesserung
deaktivieren.

## Phase 9: Daten aus Zen übernehmen

Die Migration soll vorbereitet werden.

### Lesezeichen

- [x] Dokumentieren, wie Zen-Lesezeichen als HTML exportiert werden.
- [x] Import in LibreWolf über Lesezeichenverwaltung vorbereiten.
- [ ] Lesezeichenstruktur nach Import prüfen.
- [x] Zen-Daten unverändert lassen.

### Passwörter

- [x] Sicheren manuellen Export aus Zen dokumentieren.
- [x] Manuellen CSV-Import in LibreWolf dokumentieren.
- [ ] Import auf Vollständigkeit prüfen.
- [x] Auf Klartext-Risiken der CSV-Datei hinweisen.

Sicherheitsanforderungen:
- Keine Zugangsdaten im Repository speichern.
- Keine Passwortdateien in Logs ausgeben.
- Keine Passwortdaten an Codex übergeben.
- Keine automatisierte Übernahme von Login-Datenbanken.
- Passwort-CSV niemals committen.
- Keine Sicherheitsdateien ungefragt löschen.

Der eigentliche Passwortimport erfolgt manuell durch mich.

## Phase 10: Testen

- [x] LibreWolf startet ohne sichtbare Konfigurationsfehler.
- [x] userChrome.css wird geladen.
- [x] userContent.css wird geladen.
- [ ] Light Mode funktioniert.
- [x] Dark Mode funktioniert.
- [ ] Tridactyl funktioniert. Erweiterung noch nicht installiert.
- [ ] Links lassen sich mit der Tastatur öffnen. Nach Tridactyl-Installation testen.
- [ ] AeroSpace verwaltet LibreWolf korrekt. Regel ergänzt; produktive Konfiguration noch nicht neu geladen.
- [x] GNU-Stow-Symlinks funktionieren.
- [x] Installation bleibt nach Browserneustart erhalten.
- [ ] Zen bleibt vollständig funktionsfähig. Konfiguration unangetastet; Laufzeittest offen.

Optional:
- [ ] Startzeit mit Zen vergleichen.
- [ ] RAM-Verbrauch bei vergleichbaren Tabs messen.
- [ ] Verhalten mit mehreren Fenstern testen.

## Phase 11: Dokumentation

README für die LibreWolf-Konfiguration erstellen.

Inhalt:
- Installation
- GNU-Stow-Befehle
- Profilpfad ermitteln
- Symlinks einrichten
- CSS aktivieren
- CSS-Module bearbeiten
- Vim-Keybindings
- Sicheres Backup
- Migration von Zen
- Troubleshooting
- Deinstallation bzw. Rollback

## Abschluss

- [x] Geänderte und neue Dateien auflisten. Siehe Abschlussbericht und `librewolf/.config/librewolf/`.
- [x] Konfiguration testen. Syntax, Stow, Profil-Links, CSS-Laden, Neustart und Vollbild geprüft; offene Laufzeittests oben.
- [x] Git-Diff kontrollieren. Eigene AeroSpace-Regel geprüft; bestehende Zotero-Änderungen erhalten.
- [x] Keine Secrets oder Browserprofildaten in Git. Neues Paket enthält nur neun Textdateien; Musterprüfung ohne Treffer.
- [x] Keine automatischen Commits.
- [x] Offene Punkte dokumentieren. Unmarkierte Punkte oben und manuelle Schritte im README.

Am Ende eine kurze Zusammenfassung ausgeben:
1. Was wurde eingerichtet?
2. Welche Dateien wurden erstellt oder geändert?
3. Was muss ich selbst noch manuell durchführen?

