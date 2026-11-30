# Vendetta

Makro-Tool (AutoHotkey v2): Makro-Recorder, Auto-Clicker, Tasten-Reihen,
Klickpunkte und mehrere Spielinstanzen gleichzeitig.

## Download

Die fertige `Vendetta.exe` liegt unter **Releases**.
Vendetta prüft beim Start selbst, ob es eine neuere Version gibt, und zeigt
dann oben rechts den Knopf „Neues Update verfügbar“.

## Neue Version veröffentlichen

In `Vendetta.ahk` die Zeile `APPVERSION := "…"` hochzählen (z. B. `1.0.1`)
und auf `main` pushen – GitHub baut die Exe automatisch und legt das Release
`v1.0.1` an.
