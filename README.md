# Vendetta

Makro-Tool (AutoHotkey v2): Makro-Recorder, Auto-Clicker, Tasten-Reihen,
Klickpunkte, mehrere Spielinstanzen gleichzeitig und Rappelz Erweckung
(rollt Stats, Slots und Skills bis zum Zielwert).

- **Im Hintergrund:** Makro, Clicker, Tasten und Klickpunkte arbeiten nur im gewählten
  Spielfenster, Maus und Tastatur bleiben frei. Mehrere Instanzen und die Erweckung laufen gleichzeitig.
- **Übersicht:** zeigt auf einen Blick, was gerade läuft, mit Start und Stopp je Instanz.
- **Erweckung:** Zielliste mit Min/Max (bei der Erweckung zählt die Summe gleicher Stats), Log, Chancen aus den eigenen
  Protokollen, bester Wurf. Erweckung und Identifikation lesen jeweils nur ihre eigene Spalte im Tooltip.
- **Offene Fenster:** Titel ändern (bleibt auch, wenn das Spiel ihn ständig neu schreibt), verstecken, binden.
- **Tasten-Test:** prüft am Spielbild, ob Tasten im Hintergrund im Spiel ankommen, und findet die passende Einstellung.
- **Fehlerprotokoll:** Fehler stehen mit Uhrzeit, Seite und dem, was gerade lief, in `Vendetta_Fehler.txt`.

## Download

Die fertige `Vendetta.exe` liegt unter **Releases**.
Vendetta prüft beim Start selbst, ob es eine neuere Version gibt, und zeigt
dann oben den Knopf „Neues Update verfügbar“.

## Dateien

| Datei | Zweck |
|---|---|
| `Vendetta.ahk` | Hauptprogramm |
| `RappelzErweckung_Lib.ahk` | Logik der Rappelz Erweckung |
| `RappelzHintergrund.ahk` | Hintergrund-Modus und Hintergrund-Test der Rappelz Erweckung |
| `OCR.ahk` | Texterkennung von [Descolada/OCR](https://github.com/Descolada/OCR) (MIT, siehe `OCR_LICENSE.txt`) |
| `RELEASE_NOTES.md` | Text, der beim nächsten Release erscheint |

## Neue Version veröffentlichen

In `Vendetta.ahk` die Zeile `APPVERSION := "…"` hochzählen (z. B. `1.1.1`),
`RELEASE_NOTES.md` anpassen und auf `main` pushen – GitHub baut die Exe
automatisch und legt das Release `v1.1.1` an.
