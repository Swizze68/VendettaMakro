# Vendetta

Makro-Tool (AutoHotkey v2): Makro-Recorder, Auto-Clicker, Tasten-Reihen,
Klickpunkte, mehrere Spielinstanzen gleichzeitig und Rappelz Erweckung
(rollt Stats, Slots und Skills bis zum Zielwert).

## Download

Die fertige `Vendetta.exe` liegt unter **Releases**.
Vendetta prüft beim Start selbst, ob es eine neuere Version gibt, und zeigt
dann oben rechts den Knopf „Neues Update verfügbar“.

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
