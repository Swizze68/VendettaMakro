; ============================================================================
; RAPPELZ ERWECKUNG - Bibliothek (AutoHotkey v2)
; ----------------------------------------------------------------------------
; Enthält die komplette Logik als eine Klasse "Erweckung", OHNE Hotkeys und
; ohne eigene Startlogik. Dadurch kann sie in jedes Skript (z.B. Vendetta)
; per #Include eingebaut werden, ohne dort etwas zu stören.
;
; Einbinden:
;   #Include *i OCR.ahk                ; https://github.com/Descolada/OCR
;                                      ; (*i: Skript startet auch ohne, nur die
;                                      ;  Erweckung meldet dann, dass OCR fehlt)
;   #Include RappelzErweckung_Lib.ahk
;   Erweckung.Init(A_ScriptDir "\RappelzErweckung.ini")   ; einmal beim Start
;
; Bedienen (z.B. aus Hotkeys oder GUI-Buttons):
;   Erweckung.StartCalibration()   Kalibrierung starten
;   Erweckung.CalTake()            Punkt unter der Maus übernehmen
;   Erweckung.Toggle(delayMs?)     Start / Stopp (optional mit Startverzögerung)
;   Erweckung.BindHotkeys()        Tasten aus [Tasten] der .ini registrieren
;   Erweckung.Stop()               Notaus (stoppt auch Kalibrierung)
;   Erweckung.Test()               Stats einmal lesen, Ergebnis anzeigen
;   Erweckung.OpenSettings()       .ini im Editor öffnen
;
; Zustand abfragen:  Erweckung.Running, Erweckung.CalActive
;
; Rückmeldungen umleiten (optional, z.B. in eine Vendetta-Statuszeile):
;   Erweckung.OnStatus := (msg) => MeineStatusAnzeige(msg)       ; "" = leeren
;   Erweckung.OnDone   := (found, msg) => MeineFertigMeldung(found, msg)
;   Erweckung.OnTest   := (text, detail, ok) => ...
; Ohne diese Callbacks werden ToolTip/MsgBox benutzt.
;
; Voraussetzung im Hauptskript: CoordMode "Mouse", "Screen" (setzt Init()
; nicht selbst, um das Hauptskript nicht zu verändern – die Bibliothek nutzt
; intern aber immer Bildschirm-Koordinaten).
; ============================================================================

class Erweckung {
    static IniPath   := ""
    static LogDir    := ""
    static Running   := false
    static StopReq   := false
    static CalActive := false
    static CalList   := []
    static CalIdx    := 0
    static CalCorner := ""
    static OnStatus  := ""
    static OnDone    := ""
    static OnTest    := ""
    static OnBefore  := ""      ; vor Start/Test per Taste; false = abbrechen (z.B. Eingaben erst speichern)
    static StartDelay := 0
    static CalNote   := ""
    static HoverAt   := ""       ; Punkt, über dem der Tooltip erscheint (während eines Laufs)
    static GameHwnd  := 0        ; Spielfenster des laufenden Durchgangs
    static ClickOff  := 0        ; zuletzt erfolgreicher Versatz beim Klicken
    static HoverOff  := 0        ; zuletzt erfolgreiche Anfahrt aufs Item
    static LastRect  := ""
    static LastAnchor := ""

    ; ------------------------------------------------------------------ Setup
    static Init(iniPath, logDir := "") {
        this.IniPath := iniPath
        SplitPath(iniPath, , &dir)
        this.LogDir := logDir != "" ? logDir : dir "\logs"
        if !FileExist(this.IniPath)
            this.CreateDefaultIni()
        this.Migrate()
    }

    ; ältere .ini anpassen: 3 Anläufe waren zu wenig, das Skill-Log gibt es nicht mehr
    static Migrate() {
        try {
            if (this.Ini("Allgemein", "Stand", "1") != "1")
                return
            for k in ["MaxUnveraendert", "MaxUnlesbar"]
                if (this.Ini("Allgemein", k, "3") = "3")
                    IniWrite(8, this.IniPath, "Allgemein", k)
            if (this.Ini("Allgemein", "SkillLog", "-") != "-")
                IniDelete(this.IniPath, "Allgemein", "SkillLog")
            IniWrite(2, this.IniPath, "Allgemein", "Stand")
        }
    }

    static OpenSettings() {
        Run('notepad.exe "' this.IniPath '"')
    }

    static OpenLogs() {
        DirCreate(this.LogDir)
        Run(this.LogDir)
    }

    ; ------------------------------------------------------------------ Anzeige
    static Status(msg) {
        if this.OnStatus
            this.OnStatus.Call(msg)
        else
            this.ShowTip(msg)
    }

    ; kleiner Hinweis oben links auf dem Bildschirm (auch im Spiel sichtbar)
    static ShowTip(msg) {
        CoordMode("ToolTip", "Screen")
        if (msg = "")
            ToolTip(, , , 19)
        else
            ToolTip(msg, 10, 10, 19)
    }

    ; OCR-Klasse aus OCR.ahk holen (dynamisch, damit das Skript auch ohne startet)
    static OcrLib() {
        try return %"OCR"%
        throw Error("OCR.ahk fehlt.`nBitte von github.com/Descolada/OCR (Ordner Lib) herunterladen,`n"
            . "neben " A_ScriptName " legen und neu starten.")
    }

    ; Tasten aus [Tasten] registrieren (Punkt-Taste nur während der Kalibrierung aktiv)
    static BindHotkeys() {
        keys := Map("Kalibrieren", "F8", "StartStopp", "F10", "Test", "F11", "Punkt", "F9")
        for name, def in keys
            keys[name] := Trim(this.Ini("Tasten", name, def))
        try Hotkey(keys["Kalibrieren"], (*) => this.StartCalibration())
        try Hotkey(keys["StartStopp"], (*) => (this.Running || this.Before()) ? this.Toggle() : 0)
        try Hotkey(keys["Test"], (*) => (this.Running || this.Before()) ? this.Test() : 0)
        HotIf((*) => this.CalActive)
        try Hotkey(keys["Punkt"], (*) => this.CalTake())
        HotIf()
        return keys
    }

    static Unlimited() {
        return this.Ini("Allgemein", "Unbegrenzt", "0") = "1"
    }

    static Before() {
        return this.OnBefore ? this.OnBefore.Call() : true
    }

    static ClearStatusLater(ms) {
        SetTimer(() => this.Status(""), -ms)
    }

    ; ------------------------------------------------------------------ Standard-INI
    static CreateDefaultIni() {
        txt := "
(
[Allgemein]
; Wie oft maximal erweckt wird
MaxVersuche=100
; 1 = ohne Obergrenze rollen (MaxVersuche wird dann ignoriert)
Unbegrenzt=0
; Wartezeit in ms nach dem Ablauf, bevor die Stats das erste Mal gelesen werden
WartenVorLesen=300
; 1 = nach dem Erwecken so lange scannen, bis sich die Werte geändert haben
AufAenderungWarten=1
; so lange (ms) maximal auf neue Werte warten
MaxWartezeit=4000
; Abbruch, wenn sich die Werte so oft hintereinander NICHT ändern (Steine leer / Fenster zu)
MaxUnveraendert=8
; Abbruch, wenn so oft hintereinander gar keine Stats lesbar sind
MaxUnlesbar=8

[Tasten]
; Hotkeys (AutoHotkey-Schreibweise: F8, ^F8 = Strg+F8, +F8 = Shift+F8)
; Änderungen gelten nach einem Neustart.
Kalibrieren=F8
Punkt=F9
StartStopp=F10
Test=F11

[OCR]
; Sprache der Windows-Texterkennung, z.B. de-DE oder en-US (leer = automatisch)
Sprache=
; Vergrößerung für bessere Erkennung (1 bis 5)
Skalierung=3
; 1 = in Graustufen umwandeln
Graustufen=1
; 1 = Farben umkehren (manchmal besser bei hellem Text auf dunklem Grund)
Invertieren=0

[Ablauf]
; Ein Schritt pro Zeile: Schritt1, Schritt2, ... (ohne Lücke durchnummerieren)
; drag VON NACH   = ziehen (z.B. Stein auf Item)
; click PUNKT     = Linksklick       rclick PUNKT = Rechtsklick
; dclick PUNKT    = Doppelklick      hover PUNKT  = Maus nur hinbewegen
; key TASTE       = Taste drücken (z.B. key Enter)
; wait MS         = warten in Millisekunden
; Punktnamen sind frei wählbar und werden beim Kalibrieren eingemessen.
; Vorlage Enhance-Fenster: Fenster offen, Item im Target-Feld, Steine in Materials.
; Nach dem Klick auf Enhance fährt die Maus aufs Target-Item, damit der Tooltip
; mit den Stats erscheint – der wird dann ausgelesen.
Schritt1=click enhance_button
Schritt2=wait 1200
Schritt3=hover target_item
Schritt4=wait 400

[Ziele]
; Modus: alle = jedes Ziel muss passen / mindestens = mindestens MindestTreffer Ziele
Modus=alle
MindestTreffer=2
; Format:  Name|Alias|Alias >= Wert     (auch <= oder =)
; optional mit Abschnitt davor:  Awakened: Strength >= 30
; Name deutsch oder englisch (Krit. Kraft, Critical Power, ...). "!" davor = Pflichtziel.
; Slots >= 4 = mindestens 4 leere Slots
Ziel1=Critical Power|Kritische Kraft >= 15
; Art: Awakened = Erweckung (Krit. Kraft 15+, keine Slots)
;      Identification = Identifikation (Krit. Kraft höchstens 11, bis 4 Slots)
Abschnitt=Awakened
; Ziel nur in einem Abschnitt prüfen:  Identification: P. Def >= 120

[Punkte]

[Bereich]
; auto    = großen Bereich rund um die Maus lesen (Tooltip wird selbst gefunden)
; manuell = nur den beim Kalibrieren eingemessenen Bereich "Stats" lesen
Modus=auto
; Größe des Suchbereichs um die Maus (Pixel)
AutoBreite=1000
AutoHoehe=800
)"
        SplitPath(this.IniPath, , &dir)
        if (dir != "")
            DirCreate(dir)
        FileAppend(StrReplace(txt, "`n", "`r`n"), this.IniPath, "UTF-16")
    }

    ; ------------------------------------------------------------------ Einstellungen lesen
    static Ini(section, key, def := "") {
        return IniRead(this.IniPath, section, key, def)
    }

    ; durchnummerierte Einträge lesen (Schritt1, Schritt2, ...)
    static GetList(section, prefix) {
        arr := []
        i := 1
        loop {
            v := Trim(this.Ini(section, prefix i))
            if (v = "")
                break
            arr.Push(v)
            i++
        }
        return arr
    }

    ; durchnummerierte Einträge ersetzen
    static SetList(section, prefix, arr) {
        for i, v in this.GetList(section, prefix)
            IniDelete(this.IniPath, section, prefix i)
        for i, v in arr
            IniWrite(v, this.IniPath, section, prefix i)
    }

    static ReadSteps() {
        steps := []
        i := 1
        loop {
            v := Trim(this.Ini("Ablauf", "Schritt" i))
            if (v = "")
                break
            steps.Push(StrSplit(RegExReplace(v, "\s+", " "), " "))
            i++
        }
        if !steps.Length
            throw Error("Kein Ablauf in [Ablauf] eingetragen.")
        return steps
    }

    static ReadTargets() {
        targets := []
        i := 1
        loop {
            v := Trim(this.Ini("Ziele", "Ziel" i))
            if (v = "")
                break
            if !RegExMatch(v, "^(.+?)\s*(>=|<=|=)\s*([-+]?\d+(?:[.,]\d+)?)\s*$", &m)
                throw Error("Ziel" i " ist ungültig: " v)
            namePart := m[1], sect := ""
            ; "!" davor = Pflichtziel (muss auch bei "mindestens" immer passen)
            must := SubStr(LTrim(namePart), 1, 1) = "!"
            if must
                namePart := LTrim(namePart, " !")
            if RegExMatch(namePart, "^\s*([^:|]+?)\s*:\s*(.+)$", &ms)
                sect := ms[1], namePart := ms[2]
            names := []
            for n in StrSplit(namePart, "|")
                if (Trim(n) != "")
                    names.Push(Trim(n))
            ; bekannter Stat -> alle deutschen und englischen Schreibweisen mitsuchen
            stat := ""
            for n in names
                if IsObject(stat := this.StatOf(n))
                    break
            if IsObject(stat)
                names.Push(stat.names*)
            skills := this.SkillNames(namePart)
            if IsObject(skills)
                names := ["Skill " skills[1]], stat := ""
            targets.Push({names: names, op: m[2], val: Number(StrReplace(m[3], ",", ".")), sect: sect, must: must, stat: stat, skills: skills})
            i++
        }
        if !targets.Length
            throw Error("Keine Ziele in [Ziele] eingetragen.")
        return targets
    }

    static StepPoints(st) {
        a := st[1]
        if (a = "drag" && st.Length >= 3)
            return [st[2], st[3]]
        if ((a = "click" || a = "rclick" || a = "dclick" || a = "hover") && st.Length >= 2)
            return [st[2]]
        return []
    }

    static GetPoint(name) {
        p := StrSplit(this.Ini("Punkte", name), ",")
        if (p.Length < 2)
            throw Error("Punkt '" name "' fehlt – bitte kalibrieren.")
        return [Integer(p[1]), Integer(p[2])]
    }

    ; ------------------------------------------------------------------ Kalibrierung
    ; Liste der Punkte/Bereiche, die noch nicht eingemessen sind
    static Missing() {
        miss := []
        try steps := this.ReadSteps()
        catch
            return miss
        for st in steps
            for n in this.StepPoints(st) {
                if (StrSplit(this.Ini("Punkte", n), ",").Length < 2) {
                    dup := false
                    for x in miss
                        if (x = n)
                            dup := true
                    if !dup
                        miss.Push(n)
                }
            }
        if (!this.AutoArea() && StrSplit(this.Ini("Bereich", "Stats"), ",").Length < 4)
            miss.Push("Stat-Bereich")
        return miss
    }

    ; true = Tooltip-Bereich automatisch um die Maus suchen
    static AutoArea() {
        return this.Ini("Bereich", "Modus", "auto") != "manuell"
    }

    ; Punkt, über dem der Tooltip erscheint (letzter hover-Schritt)
    static HoverPoint() {
        name := ""
        try {
            for st in this.ReadSteps()
                if (st[1] = "hover" && st.Length >= 2)
                    name := st[2]
        }
        return name
    }

    ; wenn etwas fehlt: Kalibrierung starten und true zurückgeben
    static NeedCalibration() {
        miss := this.Missing()
        if !miss.Length
            return false
        list := ""
        for n in miss
            list .= (list = "" ? "" : ", ") n
        this.StartCalibration("NOCH NICHT KALIBRIERT (" list ") – Kalibrierung gestartet:`n")
        return true
    }

    static StartCalibration(note := "") {
        if this.Running {
            this.Status("Erst die Erweckung stoppen.")
            return
        }
        try steps := this.ReadSteps()
        catch as err {
            MsgBox(err.Message, "Rappelz Erweckung")
            return
        }
        list := []
        for st in steps
            for n in this.StepPoints(st) {
                dup := false
                for x in list
                    if (x = n)
                        dup := true
                if !dup
                    list.Push(n)
            }
        if !this.AutoArea()
            list.Push("__oben_links", "__unten_rechts")
        this.CalList := list
        this.CalNote := note
        this.CalIdx := 1
        this.CalActive := true
        this.CalShow()
    }

    static CalShow() {
        n := this.CalList[this.CalIdx]
        pos := "  (" this.CalIdx "/" this.CalList.Length ")"
        if (n = "__oben_links")
            msg := "STAT-BEREICH: Tooltip sichtbar machen,`nMaus auf die OBERE LINKE Ecke der Stat-Zeilen"
        else if (n = "__unten_rechts")
            msg := "STAT-BEREICH: Maus auf die UNTERE RECHTE Ecke der Stat-Zeilen"
        else
            msg := "Maus auf '" n "' legen"
        this.Status(this.CalNote msg pos "`nÜbernehmen = " this.Ini("Tasten", "Punkt", "F9") "  ·  Abbrechen = Not-Aus")
    }

    static CalTake() {
        if !this.CalActive
            return
        CoordMode("Mouse", "Screen")
        MouseGetPos(&x, &y)
        n := this.CalList[this.CalIdx]
        if (n = "__oben_links") {
            this.CalCorner := [x, y]
        } else if (n = "__unten_rechts") {
            c := this.CalCorner
            IniWrite(Min(c[1], x) "," Min(c[2], y) "," Abs(x - c[1]) "," Abs(y - c[2]),
                this.IniPath, "Bereich", "Stats")
        } else {
            IniWrite(x "," y, this.IniPath, "Punkte", n)
        }
        SoundBeep(1500, 60)
        this.CalIdx++
        this.CalNote := ""
        if (this.CalIdx > this.CalList.Length) {
            this.CalActive := false
            this.Status("Kalibrierung gespeichert – teste jetzt das Auslesen ...")
            SetTimer(() => this.TestAfterCalibration(), -300)
        } else {
            this.CalShow()
        }
    }

    ; fährt selbst aufs Item (Tooltip erscheint) und testet das Auslesen
    static TestAfterCalibration() {
        hp := this.HoverPoint()
        if (hp != "") {
            try {
                this.Hover(this.GetPoint(hp))
                Sleep(700)
            }
        }
        this.Status("")
        this.Test()
    }

    ; ------------------------------------------------------------------ Stats (DE/EN)
    ; Alle bekannten Rappelz-Stats. en = Name im englischen Tooltip, de = deutscher Name,
    ; more = weitere Schreibweisen, val = Richtwert bzw. [Identifikation, Erweckung] ("" = unbekannt).
    ; Ein Ziel darf jede dieser Schreibweisen benutzen, gesucht wird immer nach allen.
    static Stats() {
        static list := ""
        if IsObject(list)
            return list
        list := []
        add(cat, en, de, val, more*) {
            names := [en, de]
            names.Push(more*)
            folded := []
            for n in names
                folded.Push(this.Fold(n))
            list.Push({cat: cat, en: en, de: de, val: IsObject(val) ? val[1] : val, aval: IsObject(val) ? val[2] : "", names: names, folded: folded})
        }
        c := "Slots"
        add(c, "Slots", "Leere Slots", [4, ""], "Slot", "Empty Slots", "Freie Slots", "Empty")
        c := "Kritisch / Critical"
        add(c, "Critical Power", "Kritische Kraft", [8, 15], "Crit Power", "Crit. Power", "Krit. Kraft", "Kritische Stärke", "Krit. Stärke")
        add(c, "Critical Rate", "Kritische Rate", [5, 4], "Crit Rate", "Crit. Rate", "Krit. Rate", "Kritische Trefferrate")
        c := "Attribute / Attributes"
        add(c, "Strength", "Stärke", [28, 30], "STR")
        add(c, "Vitality", "Vitalität", [28, 30], "VIT")
        add(c, "Dexterity", "Geschicklichkeit", [28, 30], "DEX")
        add(c, "Agility", "Beweglichkeit", [28, 30], "AGI")
        add(c, "Int.", "Intelligenz", [28, 30], "Intelligence", "INT")
        add(c, "Wisdom", "Weisheit", [28, 30], "WIS")
        add(c, "Luck", "Glück", "", "LUK")
        c := "Angriff / Attack"
        add(c, "P. Atk", "P. Angriff", [250, ""], "Physical Attack", "Phys. Atk", "Phys. Angriff", "Physischer Angriff")
        add(c, "M. Atk", "M. Angriff", [160, ""], "Magic Attack", "Mag. Atk", "Mag. Angriff", "Magischer Angriff")
        add(c, "P. Ignore", "P. Ignorieren", [480, ""], "Physical Ignore", "Phys. Ignorieren")
        add(c, "M. Ignore", "M. Ignorieren", "", "Magic Ignore", "Mag. Ignorieren")
        c := "Genauigkeit / Accuracy"
        add(c, "Accuracy", "Genauigkeit", [200, 40], "Acc")
        add(c, "M. Acc", "M. Genauigkeit", [190, 40], "M. Accuracy", "Magic Accuracy", "Mag. Genauigkeit")
        c := "Verteidigung / Defense"
        add(c, "P. Def", "P. Verteidigung", [130, ""], "Physical Defense", "Phys. Def", "P. Vert", "Phys. Verteidigung")
        add(c, "M. Def", "M. Verteidigung", [95, ""], "Magic Defense", "Mag. Def", "M. Vert", "Mag. Verteidigung")
        add(c, "Evasion", "Ausweichen", "", "Eva", "Ausweichrate")
        add(c, "Magic Resist", "Magieresistenz", ["", 12], "M. Res", "M. Resist", "Magic Resistance", "M. Resistenz")
        add(c, "Block Rate", "Blockrate", "", "Block Chance", "Blockchance")
        add(c, "Block Def", "Blockverteidigung", "", "Block Defense", "Block Power")
        c := "Tempo / Speed"
        add(c, "Atk Spd", "Angriffstempo", [8, 12], "Attack Speed", "Atk Speed", "Angriffsgeschwindigkeit", "ASPD")
        add(c, "Cast Spd", "Zaubertempo", [8, ""], "Casting Speed", "Cast Speed", "Zaubergeschwindigkeit", "CSPD")
        add(c, "Mov Spd", "Lauftempo", ["", 10], "Move Speed", "Movement Speed", "Mov Speed", "Bewegungstempo", "Laufgeschwindigkeit", "Bewegungsgeschwindigkeit")
        add(c, "Cooldown", "Abklingzeit", "", "Cooldown Reduction", "Cool Down", "Abklingzeitverkürzung")
        c := "Leben & Mana / HP & MP"
        add(c, "MAX HP", "Max. LP", "", "HP Max", "Maximale LP", "Leben")
        add(c, "MAX MP", "Max. Mana", "", "MP Max", "Maximale MP", "Mana")
        add(c, "HP Regen", "LP-Regeneration", "", "HP Recovery", "HP Regeneration")
        add(c, "MP Regen", "MP-Regeneration", "", "MP Recovery")
        c := "Sonstiges / Other"
        add(c, "Max Weight", "Traglast", "", "Weight Limit", "Carry Weight")
        return list
    }

    ; "Kritische Kraft  ·  Critical Power"
    static StatLabel(s) {
        return s.de "  ·  " s.en
    }

    ; Zeile für den Zielwerte-Editor, immer in beiden Sprachen
    static StatTarget(s, op, val) {
        return (s.en = "Slots" ? "Slots" : s.en "|" s.de) " " op " " val
    }

    ; Stat zu einer beliebigen deutschen/englischen Schreibweise ("" = unbekannt)
    static StatOf(name) {
        static idx := ""
        if !IsObject(idx) {
            idx := Map()
            for s in this.Stats()
                for n in s.names
                    idx[this.Key(n)] := s
        }
        k := this.Key(name)
        return idx.Has(k) ? idx[k] : ""
    }

    static Key(n) {
        return RegExReplace(StrLower(n), "[^\p{L}\p{N}]")
    }

    ; ---- zwei Arten: "Awakened" (Erweckung) und "Identification" (Identifikation, mit Slots)
    static Sects() {
        out := []
        for n in StrSplit(this.Ini("Ziele", "Abschnitt", "Awakened|Identification"), "|")
            if (Trim(n) != "")
                out.Push(Trim(n))
        return out
    }

    static Art() {
        s := this.Sects()
        return (s.Length = 1 && InStr(s[1], "Awak")) ? "Awakened" : "Identification"
    }

    static SetArt(art) {
        IniWrite(art, this.IniPath, "Ziele", "Abschnitt")
    }

    static ArtName(art) {
        return art = "Awakened" ? "Erweckung / Awakened" : "Identifikation / Identification"
    }

    ; Richtwert des Stats für diese Art
    static StatVal(s, art) {
        return art = "Awakened" ? s.aval : s.val
    }

    ; größter möglicher Wert in diesem Abschnitt ("" = unbekannt)
    static StatMax(s, sect) {
        if !IsObject(s)
            return ""
        if (s.en = "Slots")
            return InStr(sect, "Awak") ? 0 : 4
        if (s.en = "Critical Power" && InStr(sect, "Ident"))
            return 11
        return ""
    }

    ; Warum dieses Ziel nie erreicht werden kann ("" = erreichbar)
    static Impossible(t) {
        if IsObject(t.skills) {
            for s in (t.sect != "" ? [t.sect] : this.Sects())
                if !InStr(s, "Awak")
                    return ""
            return "Skills gibt es nur bei der Identifikation, nicht bei der Erweckung."
        }
        if (t.op = "<=" || !IsObject(t.stat))
            return ""
        sects := t.sect != "" ? [t.sect] : this.Sects()
        msg := ""
        for s in sects {
            mx := this.StatMax(t.stat, s)
            if (mx = "" || t.val <= mx)
                return ""
            msg := (t.stat.en = "Slots" && !mx) ? "Bei der Erweckung (Awakened Bonus) gibt es keine Slots."
                : t.stat.de " kann höchstens " mx " sein, verlangt ist " t.val "."
        }
        return msg
    }

    ; Meldung, wenn die Ziele zusammen unerreichbar sind (der Bot würde ewig rollen)
    static CheckTargets(targets) {
        msg := "", possible := 0, optional := 0, must := false
        for t in targets {
            m := this.Impossible(t)
            if (m != "")
                msg .= (msg = "" ? "" : "`n") m
            if t.must
                must := must || m != ""
            else
                optional++, possible += (m = "")
        }
        need := this.Ini("Ziele", "Modus", "alle") = "mindestens"
            ? Min(optional, Integer(this.Ini("Ziele", "MindestTreffer", "1"))) : optional
        return (must || possible < need) ? msg : ""
    }

    ; gespeicherte Ziel-Sätze:  Name=Modus[@Art];;Mindesttreffer;;Ziel;;Ziel
    static ParseSet(name, v) {
        f := StrSplit(v, ";;")
        if (f.Length < 3)
            return ""
        head := StrSplit(f[1], "@"), min := f[2]
        f.RemoveAt(1, 2)
        return {name: name, mode: head[1], art: head.Length > 1 ? head[2] : "", min: min, targets: f}
    }

    static WriteSet(section, key, mode, art, min, targets) {
        v := mode "@" art ";;" min
        for t in targets
            v .= ";;" t
        IniWrite(v, this.IniPath, section, key)
    }

    ; zuletzt benutzte Ziele je Art in [Arten], damit jede Art ihre eigenen behält
    static SaveArtTargets(art, mode, min, targets) {
        this.WriteSet("Arten", art, mode, art, min, targets)
    }

    static ArtTargets(art) {
        s := this.ParseSet("", IniRead(this.IniPath, "Arten", art, ""))
        if (IsObject(s) && s.targets.Length)
            return s
        ; noch nichts gespeichert -> Startwerte dieser Art
        cp := this.StatOf("Critical Power")
        return {mode: "alle", min: 2, targets: art = "Awakened" ? [this.StatTarget(cp, ">=", 15)]
            : [this.StatTarget(cp, ">=", 8), this.StatTarget(this.StatOf("Slots"), ">=", 4)]}
    }

    ; ------------------------------------------------------------------ Skills
    ; Skill unten im Tooltip ("Slayer:" / "+1 Phase Blades"), nur bei der Identifikation.
    ; Liste aus den Logs, nach Klassen. Neue Skills hier ergänzen - ein Ziel darf aber
    ; auch einen Skill nennen, der hier noch fehlt.
    static Skills() {
        static list := ""
        if IsObject(list)
            return list
        list := []
        add(cls, names*) {
            for n in names
                list.Push({name: n, cls: cls, fold: this.FoldSkill(n)})
        }
        add("Slayer", "After Image", "Dark Binding", "Death's Respite", "Debilitating Blows", "Dusk Gaze", "Gloam Aura", "Hellstorm",
            "Pact With Darkness", "Phase Blades", "Poison Mastery", "Shadowforged Plating", "Short Fuse", "Surefooted", "Surge of Adrenaline",
            "Twilight Strike", "Unshakable")
        add("Assassin", "Apocalypse", "Blinding Dust", "Cloak of Shadow", "Crimson Turbulence", "Deadly Dancing", "Distortion of Rage",
            "Fatal Wave", "React", "Shadow Crash", "Shadow Rush", "Shadow Stab", "Shadow Wound", "Sonic Blade", "Sonic Cross")
        add("Assassin, Shadow Hunter", "Sudden Rush")
        add("Strider", "Assassin Impact", "Bloody Blade", "Dark Spiralarrow", "Drain Arrow", "Head Breaker", "Oblivion", "Quick Pace", "Sleeping Dust")
        add("Strider, Sorcerer", "Charge Stab", "Concentration", "Dark Strike")
        return list
    }

    static FoldSkill(s) {
        return StrReplace(this.Fold(RegExReplace(s, "0N", "ow")), "vv", "w")
    }

    ; nächster Skill zu einem Text: rel = Abweichung 0..1, gap = Abstand zum zweitbesten
    static NearestSkill(text, extra := "") {
        f := this.FoldSkill(text)
        best := "", r1 := 9, r2 := 9
        if (f = "")
            return {name: "", rel: 9, gap: 0}
        lists := [this.Skills()]
        if IsObject(extra)
            lists.Push(extra)
        for lst in lists
            for s in lst {
                if (s.name = best)
                    continue
                r := this.Dist(f, s.fold) / Max(StrLen(f), StrLen(s.fold), 1)
                if (r < r1)
                    r2 := r1, r1 := r, best := s.name
                else if (r < r2)
                    r2 := r
            }
        return {name: best, rel: r1, gap: r2 - r1}
    }

    ; "Phase Blade" -> "Phase Blades"; unbekannte Namen bleiben, wie sie sind
    static SkillName(text) {
        n := this.NearestSkill(text)
        return n.rel <= 0.12 ? n.name : Trim(text)
    }

    ; Text der Skill-Zeilen einer Lesung ("+1 Phase Blades", auch "11 ...", "Tl ...", "0 1 ...")
    static SkillLines(text) {
        out := [], cur := ""
        for line in StrSplit(text, "`n", "`r") {
            if (SubStr(line, 1, 1) = "§") {
                cur := SubStr(line, 2)
                continue
            }
            if (cur != "" && !InStr(cur, "Ident"))
                continue
            if RegExMatch(line, "^[^\p{L}]*(?:[+1](?:[^\p{L}\d]*[1lI])?|Tl|EI|El|T1|0\s?1)[^\p{L}\d]*\s+(\p{L}.{2,})$", &m)
                out.Push(m[1])
        }
        return out
    }

    ; ein Item hat einen Skill -> alle Lesungen stimmen ab, welcher es ist
    static JudgeSkill(texts, t) {
        extra := []
        for n in t.skills
            extra.Push({name: n, fold: this.FoldSkill(n)})
        votes := Map(), unknown := "", maybe := false
        for text in texts
            for s in this.SkillLines(text) {
                n := this.NearestSkill(s, extra)
                if (n.rel <= 0.28 || (n.rel <= 0.42 && n.gap >= 0.15))
                    votes[n.name] := votes.Get(n.name, 0) + 1
                else {
                    unknown := s
                    ; könnte das verstümmelte Ziel sein?
                    for x in extra
                        maybe := maybe || this.Dist(this.FoldSkill(s), x.fold) / Max(StrLen(x.fold), StrLen(this.FoldSkill(s)), 1) <= 0.6
                            || (StrLen(this.FoldSkill(s)) >= 4 && InStr(x.fold, this.FoldSkill(s)))
                }
            }
        mine := 0, other := 0, top := "", topN := 0
        for name, c in votes {
            own := false
            for x in extra
                own := own || x.name = name
            if own
                mine += c
            else
                other := Max(other, c)
            if (c > topN)
                topN := c, top := name
        }
        if !votes.Count {
            ; gar keine Skill-Zeile zu sehen oder unleserlich
            if (unknown = "")
                return {state: texts.Length >= 2 ? "miss" : "unsure", show: "keiner"}
            return {state: maybe ? "unsure" : "miss", show: unknown "?"}
        }
        return {state: !mine ? "miss" : mine > other ? "hit" : "unsure", show: top}
    }

    ; Zeile für den Zielwerte-Editor; mehrere Skills = einer davon reicht
    static SkillTarget(names) {
        out := ""
        for n in names
            out .= (out = "" ? "" : "|") n
        return "Skill " out " >= 1"
    }

    ; Skill-Namen einer Zielzeile bzw. eines Namensteils ("" = kein Skill-Ziel)
    static SkillNames(namePart) {
        if !RegExMatch(namePart, "i)^\s*!?\s*skill\s+(.+)$", &m)
            return ""
        out := []
        for n in StrSplit(m[1], "|")
            if (Trim(n) != "")
                out.Push(this.SkillName(RegExReplace(Trim(n), "i)^skill\s+")))
        return out.Length ? out : ""
    }

    ; Text vor der Zahl, zusammengefaltet
    static LinePrefix(line) {
        RegExMatch(line, "^(.*?)(?=\s*[+-]\s?\d|\s+\d|$)", &m)
        return RTrim(m[1], " +-")
    }

    ; Position hinter dem Stat-Namen, 0 = diese Zeile ist ein anderer Stat.
    ; Bekannte Stats: ganzes Wort, und kein anderer Stat darf besser passen
    ; ("M. Acc +54" zählt nicht als Accuracy, "Kritische Stärke" nicht als Stärke).
    static StatPos(line, t) {
        for n in t.names
            if (p := this.FindName(line, n, IsObject(t.stat)))
                return (IsObject(t.stat) && this.BetterOther(line, t.stat)) ? 0 : p
        return 0
    }

    static BetterOther(line, stat) {
        f := this.Fold(this.LinePrefix(line))
        own := 99
        for a in stat.folded
            own := Min(own, this.Dist(f, a))
        if !own
            return false
        for s in this.Stats() {
            if (s = stat)
                continue
            for a in s.folded
                if (Abs(StrLen(a) - StrLen(f)) < Min(own, 3) && this.Dist(f, a) < Min(own, 3))
                    return true
        }
        return false
    }

    ; ------------------------------------------------------------------ Texterkennung
    ; Bildschirmbereich [x, y, w, h], in dem der Tooltip gesucht wird
    static CaptureRect() {
        if this.AutoArea() {
            ; Bereich rund um die Maus, auf den sichtbaren Bildschirm begrenzt
            CoordMode("Mouse", "Screen")
            MouseGetPos(&mx, &my)
            bw := Integer(this.Ini("Bereich", "AutoBreite", "1000"))
            bh := Integer(this.Ini("Bereich", "AutoHoehe", "800"))
            vx := SysGet(76), vy := SysGet(77), vw := SysGet(78), vh := SysGet(79)
            x1 := Max(vx, mx - bw // 2), y1 := Max(vy, my - bh // 2)
            x2 := Min(vx + vw, mx + bw // 2), y2 := Min(vy + vh, my + bh // 2)
            return [x1, y1, x2 - x1, y2 - y1]
        }
        r := StrSplit(this.Ini("Bereich", "Stats"), ",")
        if (r.Length < 4)
            throw Error("Stat-Bereich fehlt – bitte kalibrieren.")
        return [Integer(r[1]), Integer(r[2]), Integer(r[3]), Integer(r[4])]
    }

    static OcrRect(r, scale, gray, inv) {
        opts := {scale: scale}
        if gray
            opts.grayscale := 1
        if inv
            opts.invertcolors := 1
        lang := Trim(this.Ini("OCR", "Sprache"))
        if (lang != "")
            opts.lang := lang
        return this.OcrLib().FromRect(r[1], r[2], r[3], r[4], opts)
    }

    ; Wie OcrRect, aber Farben vorher aufgehellt: rote und lila Schrift auf dunklem
    ; Grund ist für die OCR sonst zu kontrastarm und ganze Zeilen fehlen.
    static OcrBright(r, scale, mode := 7) {
        x := r[1], y := r[2], w := r[3], h := r[4]
        sdc := DllCall("GetDC", "ptr", 0, "ptr")
        mdc := DllCall("CreateCompatibleDC", "ptr", sdc, "ptr")
        hbm := DllCall("CreateCompatibleBitmap", "ptr", sdc, "int", w, "int", h, "ptr")
        old := DllCall("SelectObject", "ptr", mdc, "ptr", hbm, "ptr")
        DllCall("BitBlt", "ptr", mdc, "int", 0, "int", 0, "int", w, "int", h, "ptr", sdc, "int", x, "int", y, "uint", 0x40CC0020)
        DllCall("SelectObject", "ptr", mdc, "ptr", old)
        DllCall("DeleteDC", "ptr", mdc)
        DllCall("ReleaseDC", "ptr", 0, "ptr", sdc)
        try return this.OcrBrightBitmap(hbm, w, h, scale, x, y, mode)
        finally DllCall("DeleteObject", "ptr", hbm)
    }

    static OcrBrightBitmap(hbm, w, h, scale, x := 0, y := 0, mode := 7) {
        static token := 0
        if !token {
            DllCall("LoadLibrary", "str", "gdiplus", "ptr")
            si := Buffer(24, 0), NumPut("uint", 1, si)
            DllCall("gdiplus\GdiplusStartup", "ptr*", &token, "ptr", si, "ptr", 0)
        }
        dw := Ceil(w * scale), dh := Ceil(h * scale)
        src := 0, dst := 0, g := 0, attr := 0, out := 0
        DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "ptr", hbm, "ptr", 0, "ptr*", &src)
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", dw, "int", dh, "int", 0, "int", 0x26200A, "ptr", 0, "ptr*", &dst)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", dst, "ptr*", &g)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", mode)
        ; jede Ausgabefarbe = 1.0*R + 0.5*G + 0.6*B
        cm := Buffer(100, 0)
        loop 3 {
            f := [1.0, 0.5, 0.6][A_Index], row := (A_Index - 1) * 20
            loop 3
                NumPut("float", f, cm, row + (A_Index - 1) * 4)
        }
        NumPut("float", 1.0, cm, 72), NumPut("float", 1.0, cm, 96)
        DllCall("gdiplus\GdipCreateImageAttributes", "ptr*", &attr)
        DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "ptr", attr, "int", 0, "int", 1, "ptr", cm, "ptr", 0, "int", 0)
        DllCall("gdiplus\GdipDrawImageRectRectI", "ptr", g, "ptr", src, "int", 0, "int", 0, "int", dw, "int", dh
            , "int", 0, "int", 0, "int", w, "int", h, "int", 2, "ptr", attr, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "ptr", dst, "ptr*", &out, "uint", 0xFF000000)
        DllCall("gdiplus\GdipDisposeImageAttributes", "ptr", attr)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", g)
        DllCall("gdiplus\GdipDisposeImage", "ptr", src)
        DllCall("gdiplus\GdipDisposeImage", "ptr", dst)
        if !out
            throw Error("Bild konnte nicht aufgehellt werden.")
        opts := {}
        lang := Trim(this.Ini("OCR", "Sprache"))
        if (lang != "")
            opts.lang := lang
        try {
            lib := this.OcrLib()
            return lib.NormalizeCoordinates(lib.FromBitmap(out, opts), scale, x, y)
        } finally DllCall("DeleteObject", "ptr", out)
    }

    ; Tooltip lesen. v = Lesart: Dasselbe Bild mit derselben Einstellung scheitert immer
    ; gleich, deshalb nimmt jede Wiederholung eine andere Vergrößerung/Aufhellung.
    static ReadStats(v := 0) {
        auto := this.AutoArea()
        this.LastRect := this.CaptureRect()
        scale := Integer(this.Ini("OCR", auto ? "SkalierungAuto" : "Skalierung", auto ? "2" : "3"))
        gray := this.Ini("OCR", "Graustufen", "1") = "1"
        inv := this.Ini("OCR", "Invertieren", "0") = "1"
        ; [Art, Vergrößerung, Glättung bzw. Graustufen, Invertieren]
        plan := [["roh", scale, gray, inv], ["hell", 2.5, 7, 0], ["hell", 2.25, 3, 0], ["hell", 2.75, 7, 0]
            , ["hell", 1.5, 7, 0], ["hell", 2, 3, 0], ["roh", 2, 1, 1], ["hell", 3, 7, 0]]
        ; die ersten beiden gehören zusammen: normal, sonst gleich aufgehellt
        tries := v = 0 ? [plan[1], plan[2]] : [plan[Mod(v, plan.Length - 1) + 2]]
        keep := "", keepText := ""
        for p in tries {
            s := p[2]
            try s := Min(s, (this.OcrLib().MaxImageDimension - 10) / Max(this.LastRect[3], this.LastRect[4]))
            text := ""
            try text := this.SectionText(p[1] = "hell" ? this.OcrBright(this.LastRect, s, p[3]) : this.OcrRect(this.LastRect, s, p[3], p[4]))
            if (this.StatKey(text, []) != "")
                return text
            if (text != "" || !IsObject(keep))
                keep := this.LastAnchor, keepText := text
        }
        this.LastAnchor := keep
        return keepText
    }

    ; Ausschnitt um die zuletzt gefundenen Abschnitte (nur der Tooltip)
    static TooltipRect() {
        r := this.LastRect
        if !IsObject(this.LastAnchor) || !this.AutoArea()
            return r
        x1 := Max(r[1], this.LastAnchor.x - 60), y1 := Max(r[2], this.LastAnchor.y - 15)
        x2 := Min(r[1] + r[3], x1 + 480), y2 := Min(r[2] + r[4], y1 + 480)
        return (x2 - x1 < 80 || y2 - y1 < 80) ? r : [Integer(x1), Integer(y1), Integer(x2 - x1), Integer(y2 - y1)]
    }

    ; Ist der erste gelesene Text kein eindeutiger Treffer, wird derselbe Tooltip
    ; mit anderen OCR-Einstellungen nachgelesen. Ergebnis: alle Lesungen.
    ; "Kein Treffer" stützt sich damit möglichst nie auf nur eine Lesung.
    static ReadMore(text, targets) {
        texts := [text]
        this.ReadMoreInto(texts, targets)
        ; nur eine einzige Lesung gelungen und kein Treffer -> Tooltip ist wohl verschwunden:
        ; neu anfahren und nochmal, damit nichts ungesehen weggerollt wird
        loop 2 {
            if (texts.Length >= 2 || this.StopReq || !IsObject(this.HoverAt) || this.Evaluate(texts, targets).ok)
                break
            this.Hover(this.HoverAt, A_Index)
            this.Pause(250)
            this.ReadMoreInto(texts, targets)
        }
        return texts
    }

    static ReadMoreInto(texts, targets) {
        for v in [[2.5, 2, 7], [2.75, 2, 7], [2.25, 2, 3], [3, 1, 0], [4, 0, 0]] {
            if (this.StopReq || this.Evaluate(texts, targets).ok)
                break
            ; Maus wurde verschoben -> zurück aufs Item, sonst ist der Tooltip weg
            if (IsObject(this.HoverAt) && !this.AtPoint(this.HoverAt)) {
                this.Hover(this.HoverAt)
                this.Pause(250)
            }
            rect := this.TooltipRect()
            anchor := this.LastAnchor
            scale := v[1]
            try scale := Min(scale, (this.OcrLib().MaxImageDimension - 10) / Max(rect[3], rect[4]))
            try {
                t := this.SectionText(v[2] = 2 ? this.OcrBright(rect, scale, v[3]) : this.OcrRect(rect, scale, v[2], v[3]))
                if (this.StatKey(t, targets) != "")
                    texts.Push(t)
            }
            this.LastAnchor := anchor
        }
    }

    ; Zeilen sauber untereinander (nach Bildschirmhöhe sortiert). Sind in [Ziele]
    ; Abschnitte gesetzt (Standard "Awakened|Identification"), nur die Zeilen unter
    ; diesen Überschriften bis zur nächsten "[...]"-Überschrift. Jeder Abschnitt
    ; beginnt im Ergebnis mit einer Markierungszeile "§Name".
    static SectionText(res) {
        this.LastAnchor := ""
        sects := this.Sects()
        all := []
        for ln in res.Lines {
            try br := ln.BoundingRect
            catch
                continue
            all.Push({t: ln.Text, x: br.x, y: br.y, w: br.w, h: br.h})
        }
        ; nach y sortieren (Einfügesortierung, wenige Zeilen)
        loop all.Length - 1 {
            i := A_Index + 1, cur := all[i], j := i - 1
            while (j >= 1 && all[j].y > cur.y) {
                all[j + 1] := all[j], j--
            }
            all[j + 1] := cur
        }
        if !sects.Length {
            out := ""
            for l in this.MergeRows(all)
                out .= l.t "`n"
            return out
        }
        out := "", slotY := []
        for sect in sects {
            anchor := ""
            for l in all
                if this.IsSect(l.t, sect) {
                    anchor := l
                    break
                }
            if (!IsObject(anchor) && InStr(sect, "Ident"))
                anchor := this.GuessIdent(all)
            if !IsObject(anchor)
                continue       ; Abschnitt nicht zu sehen
            if (!IsObject(this.LastAnchor) || anchor.y < this.LastAnchor.y)
                this.LastAnchor := anchor
            out .= "§" sect "`n"
            rows := []
            ; Überschrift komplett gelesen -> Spalte beginnt genau dort; sonst großzügig
            tol := RegExMatch(anchor.t, "i)^\W?(Ef|Awak)") ? 20 : 120
            for l in all {
                if (l.y <= anchor.y + 2)
                    continue
                if (l.x < anchor.x - tol || l.x > anchor.x + anchor.w + 400)
                    continue   ; andere Spalte (z.B. Enhance-Fenster daneben)
                if this.IsHeader(l.t, sects)
                    break      ; nächste Überschrift -> Abschnitt zu Ende
                rows.Push(l)
            }
            ys := []
            for l in this.MergeRows(rows) {
                out .= l.t "`n"
                if this.IsEmptySlot(l.t)
                    ys.Push(l.y + l.h / 2)
            }
            if (ys.Length > slotY.Length)
                slotY := ys
        }
        if (out != "")
            out .= "§Slots=" this.CountSlots(slotY) "`n"
        return out
    }

    ; leerer Slot unten im Tooltip: "(Empty)", auch verlesen ("(Ernpty)", "(Envty)")
    static IsEmptySlot(t) {
        return RegExMatch(t, "i)^[^\p{L}\d(]*\(\S{3,7}$") || RegExMatch(t, "i)\bE(m|rn|n|nv)pty\b")
    }

    ; Anzahl der Slots aus den Höhen; eine übersehene Zeile dazwischen wird am
    ; doppelten Abstand erkannt. Mehr als 4 gibt es nicht.
    static CountSlots(ys) {
        if (ys.Length < 2)
            return ys.Length
        pitch := 100000
        loop ys.Length - 1
            pitch := Min(pitch, ys[A_Index + 1] - ys[A_Index])
        n := ys.Length
        if (ys.Length >= 3 && pitch > 5)
            n := Max(n, Round((ys[ys.Length] - ys[1]) / pitch) + 1)
        return Min(n, Max(4, ys.Length))
    }

    ; Ziel "Slots >= 4" (leere Slots) statt eines Stat-Namens?
    static IsSlotTarget(t) {
        return IsObject(t.stat) && t.stat.en = "Slots"
    }

    ; Leere Slots über alle Lesungen beurteilen. Die OCR übersieht Slots, erfindet aber
    ; keine -> die höchste Zahl zählt. "Zu wenig" gilt nur, wenn zwei Lesungen sie bestätigen.
    static JudgeSlots(texts, t) {
        top := -1, agree := 0
        for text in texts
            if RegExMatch(text, "§Slots=(\d+)", &m) {
                n := Integer(m[1])
                if (n > top)
                    top := n, agree := 1
                else if (n = top)
                    agree++
            }
        if (top < 1)
            return {state: "unsure", show: "unlesbar"}
        ok := (t.op = ">=") ? (top >= t.val) : (t.op = "<=") ? (top <= t.val) : (top = t.val)
        sure := agree >= 2 || (t.op = ">=" && ok)
        return {state: !sure ? "unsure" : ok ? "hit" : "miss", show: String(top)}
    }

    ; Überschrift "[Effect of Identification]" nicht gelesen? Dann an den Werten erkennen:
    ; Nur dort stehen mehrere bekannte Stats mit Nachkommastelle untereinander
    ; ("P. Def +117.8"). Oben im Tooltip sind es ganze Zahlen, Prozente oder Aufzählungen.
    static GuessIdent(all) {
        hits := []
        for l in all
            if (RegExMatch(l.t, "\d[.,]\d") && this.IsStatLine(l.t))
                hits.Push(l)
        for a in hits {
            same := 0
            for b in hits
                same += (Abs(a.x - b.x) < 25 && b.y >= a.y && b.y - a.y < 250)
            if (same < 2)
                continue
            ; direkt darüber weitere Stats, deren Komma nur nicht erkannt wurde ("P. Def +113B")?
            top := a, i := all.Length
            while (i >= 1) {
                l := all[i], i--
                if (l.y < top.y && top.y - l.y <= 26 && Abs(l.x - a.x) < 25) {
                    ; "+30" hat nie ein Komma gehabt (Enhance-/Erweckungs-Wert) -> dort ist Schluss
                    if (!this.IsStatLine(l.t) || !RegExMatch(l.t, "\d{3}|\d[BSg]\s*$|\d[.,]\d"))
                        break
                    top := l
                }
            }
            return {t: "[Effect of Identification]", x: a.x, y: top.y - 5, w: 150, h: a.h}
        }
        return ""
    }

    ; einzelner bekannter Stat mit Zahl (keine Aufzählung, kein Prozentwert)
    static IsStatLine(t) {
        if (!RegExMatch(t, "\d") || InStr(t, "%") || RegExMatch(t, "\p{L},\s"))
            return false
        for s in this.Stats()
            if (s.en != "Slots")
                for n in s.names
                    if this.FindName(t, n, true)
                        return true
        return false
    }

    ; Zahlen einer Lesung als Ziffernfolgen ("+117.8" -> 1178), Lesefehler angeglichen
    static Nums(text) {
        out := Map()
        for line in StrSplit(text, "`n", "`r") {
            if (SubStr(line, 1, 1) = "§" || this.IsEmptySlot(line))
                continue
            rest := SubStr(line, StrLen(this.LinePrefix(line)) + 1)
            rest := StrReplace(StrReplace(StrReplace(StrReplace(rest, "B", "8", true), "S", "5", true), "g", "9", true), "O", "0", true)
            d := RegExReplace(rest, "\D")
            if (StrLen(d) >= 2)
                out[d] := true
        }
        return out
    }

    ; Zeigen beide Lesungen denselben Wurf? Verglichen werden die Zahlen, nicht der Text:
    ; derselbe Tooltip wird je nach OCR-Einstellung verschieden geschrieben gelesen.
    static SameTip(a, b) {
        na := this.Nums(a), nb := this.Nums(b), common := 0, strong := 0, onlyA := 0, onlyB := 0
        if (!na.Count || !nb.Count)
            return false
        for d in na
            if nb.Has(d)
                common++, strong += (StrLen(d) >= 3)
            else
                onlyA += (StrLen(d) >= 3)
        for d in nb
            if !na.Has(d)
                onlyB += (StrLen(d) >= 3)
        small := Min(na.Count, nb.Count)
        if (small < 2)
            return common = small && na.Count = nb.Count
        ; Erweckung: wenige, oft runde Zahlen -> fast alle müssen übereinstimmen
        if InStr(a, "§Awak")
            return common * 4 >= small * 3
        ; mindestens eine lange Zahl (P. Def, M. Def ...) muss dabei sein: kurze wie "+7.8" gleichen sich zufällig
        ; haben beide eigene lange Zahlen, widersprechen sie sich -> dann müssen zwei übereinstimmen
        if (onlyA && onlyB)
            return strong >= 2
        return strong >= 2 || (common * 2 >= small && (strong ? common >= 2 : common >= 4))
    }

    ; stimmt die Lesung mit irgendeiner Lesung des vorigen Wurfs überein?
    static SameAny(text, list) {
        for t in list
            if this.SameTip(text, t)
                return true
        return false
    }

    ; Bruchstücke derselben Zeile ("Critical Power" + "+10.7") wieder verbinden
    static MergeRows(list) {
        rows := []
        for l in list {
            if rows.Length {
                p := rows[rows.Length]
                if (Abs((l.y + l.h / 2) - (p.y + p.h / 2)) < Min(l.h, p.h) * 0.6) {
                    left := l.x < p.x ? l : p, right := l.x < p.x ? p : l
                    gap := right.x - (left.x + left.w)
                    if (gap > -5 && gap < 60) {
                        rows[rows.Length] := {t: left.t " " right.t, x: left.x, y: Min(l.y, p.y),
                            w: right.x + right.w - left.x, h: Max(l.h, p.h)}
                        continue
                    }
                }
            }
            rows.Push(l)
        }
        return rows
    }

    ; gehört diese Zeile zur Überschrift des Abschnitts? (auch "[Eff«t of ..." erkennen)
    static IsSect(t, sect) {
        if this.FindName(t, sect)
            return true
        return sect = "Identification" && RegExMatch(t, "i)^\W?E[ft]f\S{1,4}(\s|$)")
    }

    ; Überschriftszeile? ("[...]" oder einer der Abschnittsnamen)
    static IsHeader(t, sects) {
        if (SubStr(LTrim(t), 1, 1) = "[")
            return true
        ; immer beide Überschriften prüfen, auch wenn nur ein Abschnitt ausgewertet wird
        for sct in ["Awakened", "Identification", sects*]
            if this.IsSect(t, sct)
                return true
        return false
    }

    ; Text ohne Leerzeichen/Zeilenumbrüche – zum Vergleichen, ob sich etwas geändert hat
    static Norm(text) {
        return RegExReplace(text, "\s+")
    }

    ; nur die Zeilen, die nach Stats aussehen (Ziel-Name oder "+Zahl"),
    ; damit z.B. Chat-Zeilen die Änderungs-Erkennung nicht stören
    static StatKey(text, targets) {
        key := "", rows := 0, found := false
        for line in StrSplit(text, "`n", "`r") {
            if (SubStr(line, 1, 1) = "§")
                continue
            hit := RegExMatch(line, "[+-]\s?\d")
            for t in (this.IsEmptySlot(line) ? [] : targets)
                if this.StatPos(line, t)
                    hit := found := true
            if hit
                key .= this.Norm(line) "|", rows += !RegExMatch(line, "^\W*\d")
        }
        ; eine echte Lesung hat mehrere Stat-Zeilen; "+1 Skill" allein zählt nicht
        ; (die Erweckung kann aber aus einer einzigen Zeile bestehen)
        minRows := InStr(text, "§Awak") && !InStr(text, "§Ident") ? 1 : 2
        return (rows >= minRows || found) ? key : ""
    }

    ; Suchmuster für einen Stat-Namen, tolerant gegenüber Punkten/Leerzeichen
    ; ("Crit.Power" findet auch "Crit. Power", "Crit Power", "CritPower")
    static NameRegex(n) {
        static cache := Map()
        if cache.Has(n)
            return cache[n]
        chars := RegExReplace(n, "[^\p{L}\p{N}]")
        rx := ""
        loop parse chars
            rx .= (rx = "" ? "" : "[\s.:_\-]*") A_LoopField
        return cache[n] := "i)" rx
    }

    ; Sucht den Stat-Namen in der Zeile und gibt die Position dahinter zurück (0 = nein).
    ; Verzeiht typische Lesefehler: "Critical Pülver", "Critical Po,ver", "IVisdam".
    ; word = true: Name muss als ganzes Wort dastehen ("INT" nicht in "Interrupt")
    static FindName(line, name, word := false) {
        rx := this.NameRegex(name)
        if RegExMatch(line, word ? "i)(?<!\p{L})" SubStr(rx, 3) "(?!\p{L})" : rx, &m)
            return m.Pos + m.Len
        ; alles vor der Zahl ("P0'ver" darf selbst eine Ziffer enthalten)
        prefix := this.LinePrefix(line)
        want := this.Fold(name)
        if (StrLen(want) < 4)
            return 0
        maxDist := StrLen(want) >= 12 ? 2 : StrLen(want) >= 6 ? 1 : 0
        ; "P. Ignore" und "M. Ignore" unterscheiden sich nur im ersten Buchstaben
        initial := RegExMatch(name, "^\s*(\p{L})[\s.]", &mi) ? this.Fold(mi[1]) : ""
        pos := 1
        while RegExMatch(prefix, "\S+", &w, pos) {
            part := this.Fold(SubStr(prefix, w.Pos))
            if ((initial = "" || SubStr(part, 1, 1) = initial)
                && Abs(StrLen(part) - StrLen(want)) <= maxDist && this.Dist(part, want) <= maxDist)
                return StrLen(prefix) + 1
            pos := w.Pos + w.Len
        }
        return 0
    }

    ; Buchstaben zusammenfassen, die die OCR verwechselt (lv/,v/vv = w, o/ö/ü = a ...)
    static Fold(s) {
        s := StrLower(s)
        s := RegExReplace(s, "lv|vv|iv|[,;]\s?v", "w")
        s := RegExReplace(s, "[oöüóòäà0]", "a")
        return RegExReplace(s, "[^\p{L}]")
    }

    ; Anzahl abweichender Buchstaben (Levenshtein)
    static Dist(a, b) {
        la := StrLen(a), lb := StrLen(b), prev := []
        loop lb + 1
            prev.Push(A_Index - 1)
        loop la {
            i := A_Index, cur := [i]
            loop lb {
                cost := SubStr(a, i, 1) == SubStr(b, A_Index, 1) ? 0 : 1
                cur.Push(Min(prev[A_Index + 1] + 1, cur[A_Index] + 1, prev[A_Index] + cost))
            }
            prev := cur
        }
        return prev[lb + 1]
    }

    ; Zahl hinter dem Stat-Namen deuten. vals = alle möglichen Werte, clean = eindeutig.
    ; Typische Lesefehler: Punkt verschluckt ("+34" = +3.4), Plus als 1 ("16.2" = +6.2).
    ; Leeres vals = Zahl nicht lesbar. intOk = Abschnitt hat echte ganze Zahlen (Awakened).
    static ParseNumber(rest, intOk, maxVal := "") {
        ; ".8" wird oft als B und ".5" als S gelesen ("+189B" = +189.8, "+119.g" = +119.9)
        guess := false
        if (!intOk && RegExMatch(rest, "(\d)([.,]?)([BSg])(?=\s|$)", &q) && (q[3] != "g" || q[2] != "")) {
            rest := SubStr(rest, 1, q.Pos) "." (q[3] = "B" ? 8 : q[3] = "S" ? 5 : 9) SubStr(rest, q.Pos + q.Len)
            guess := true
        }
        if !RegExMatch(rest, "^[\s.:•·*]*([+-]?)\s?(\d+)([.,]\d+)?(.*)$", &m)
            return {vals: [], clean: false, show: "unlesbar"}
        if !RegExMatch(m[4], "^\s*%?(\s+[^\d\s+].*)?\s*$")
            return {vals: [], clean: false, show: "unlesbar (" Trim(rest) ")"}
        sign := m[1] = "-" ? -1 : 1
        raws := [m[2]]
        ; das Plus wird manchmal als 1 oder 8 gelesen ("86,5" = +6.5)
        if (m[1] = "" && InStr("18", SubStr(m[2], 1, 1)) && StrLen(m[2]) > 1)
            raws.Push(SubStr(m[2], 2))
        vals := []
        for s in raws {
            vals.Push(sign * Number(s StrReplace(m[3], ",", ".")))
            if (m[3] = "" && !intOk && StrLen(s) > 1)
                vals.Push(sign * Number(SubStr(s, 1, -1) "." SubStr(s, -1)))
        }
        clean := m[1] != "" && vals.Length = 1 && !guess
        ; unmögliche Deutungen streichen ("16.2" kann bei Maximum 11 nur +6.2 sein)
        if (maxVal != "") {
            ok := []
            for v in vals
                if (v <= maxVal)
                    ok.Push(v)
            if !ok.Length
                return {vals: [], clean: false, show: "unmöglich (" m[1] m[2] m[3] ")"}
            vals := ok
        }
        return {vals: vals, clean: clean, show: m[1] m[2] m[3] (clean ? "" : "?")}
    }

    ; Ein Ziel in einer Lesung: state = hit / miss / unsure / none
    static Judge(text, t) {
        static rank := Map("none", 0, "miss", 1, "unsure", 2, "hit", 3)
        cur := "", best := {state: "none", clean: false, show: "?"}
        for line in StrSplit(text, "`n", "`r") {
            if (SubStr(line, 1, 1) = "§") {
                cur := SubStr(line, 2)
                continue
            }
            if this.IsEmptySlot(line)
                continue
            if (t.sect != "" && (cur = "" || (!InStr(cur, t.sect) && !InStr(t.sect, cur))))
                continue
            if (p := this.StatPos(line, t)) {
                num := this.ParseNumber(SubStr(line, p), InStr(cur, "Awak"), this.StatMax(t.stat, cur))
                yes := 0
                for v in num.vals
                    yes += (t.op = ">=") ? (v >= t.val) : (t.op = "<=") ? (v <= t.val) : (Abs(v - t.val) < 0.0001)
                st := !num.vals.Length ? "unsure" : yes = num.vals.Length ? "hit" : yes ? "unsure" : "miss"
                ; kommt der Stat mehrfach vor (zwei Abschnitte), zählt der beste
                if (rank[st] > rank[best.state])
                    best := {state: st, clean: num.clean, show: num.show}
            }
        }
        return best
    }

    ; Nur der Anfang des Namens ist lesbar ("Critical +8.3", "Critical mver +8.3", "M. +158.5").
    ; Könnte das Ziel sein -> Wert prüfen und im Zweifel anhalten. Steht dieselbe Zahl in
    ; irgendeiner Lesung bei einem bekannten anderen Stat mit gleichem Anfang, ist es der.
    static JudgePartial(texts, t) {
        for text in texts {
            cur := ""
            for line in StrSplit(text, "`n", "`r") {
                if (SubStr(line, 1, 1) = "§") {
                    cur := SubStr(line, 2)
                    continue
                }
                if (t.sect != "" && (cur = "" || (!InStr(cur, t.sect) && !InStr(t.sect, cur))))
                    continue
                if !RegExMatch(line, "^\W*(\p{L}{4,})\b.*?([+-]?\s?\d.*)$", &m)
                    if !RegExMatch(line, "^\W*([PM])\.?\s*([+-]\s?\d.*)$", &m)
                        continue
                for n in t.names {
                    if !this.SameStart(m[1], n)
                        continue
                    if (this.StatPos(line, t) || this.OtherStat(texts, m[1], t, m[2]))
                        continue
                    for v in this.ParseNumber(m[2], InStr(cur, "Awak"), this.StatMax(t.stat, cur)).vals
                        if ((t.op = ">=") ? (v >= t.val) : (t.op = "<=") ? (v <= t.val) : (Abs(v - t.val) < 0.0001))
                            return {state: "unsure", show: m[1] " " Trim(m[2]) "?"}
                }
            }
        }
        return ""
    }

    ; beginnt der (mehrteilige) Stat-Name mit diesem Wort bzw. Buchstaben?
    static SameStart(word, name) {
        if (StrLen(word) = 1)
            return RegExMatch(name, "i)^\s*" word "\.")
        return RegExMatch(name, "^\s*(\p{L}{4,})[\s.]+\p{L}{3,}", &w)
            && this.Dist(this.Fold(word), this.Fold(w[1])) <= 1
    }

    static OtherStat(texts, word, t, num) {
        digits := RegExReplace(num, "\D")
        for text in texts
            for line in StrSplit(text, "`n", "`r") {
                if (RegExReplace(SubStr(line, StrLen(this.LinePrefix(line)) + 1), "\D") != digits)
                    continue
                for s in this.Stats() {
                    if (s = t.stat)
                        continue
                    for n in s.names
                        if (this.SameStart(word, n) && this.StatPos(line, {names: s.names, stat: s}))
                            return true
                }
            }
        return false
    }

    ; texts: eine Lesung oder mehrere Lesungen desselben Tooltips.
    ; ok = Ziel sicher erreicht, unsure = nicht sicher entscheidbar -> nicht weiterrollen!
    static Evaluate(texts, targets) {
        if !(texts is Array)
            texts := [texts]
        hits := 0, open := 0, optional := 0, mustMiss := 0, mustOpen := 0, allNone := true, summary := "", detail := ""
        for t in targets {
            cnt := Map("hit", 0, "miss", 0, "unsure", 0, "none", 0)
            cln := Map("hit", 0, "miss", 0, "unsure", 0, "none", 0)
            show := "", cshow := "", blank := ""
            slot := IsObject(t.skills) ? this.JudgeSkill(texts, t) : this.IsSlotTarget(t) ? this.JudgeSlots(texts, t) : ""
            for text in texts {
                if IsObject(slot)
                    break
                j := this.Judge(text, t)
                ; Name da, Zahl unlesbar: zählt nur, wenn keine andere Lesung eine Zahl hat
                if (j.state = "unsure" && InStr(j.show, "unlesbar") = 1) {
                    blank := j.show
                    continue
                }
                cnt[j.state]++
                if j.clean {
                    cln[j.state]++
                    if !InStr("/" cshow "/", "/" j.show "/")
                        cshow .= (cshow = "" ? "" : "/") j.show
                } else if (j.state != "none" && !InStr("/" show "/", "/" j.show "/"))
                    show .= (show = "" ? "" : "/") j.show
            }
            if (blank != "" && !(cnt["hit"] + cnt["miss"] + cnt["unsure"]))
                cnt["unsure"]++, show := blank
            use := (cln["hit"] + cln["miss"]) ? cln : cnt     ; eindeutige Lesungen gehen vor
            state := (use["unsure"] || (use["hit"] && use["miss"])) ? "unsure"
                : use["hit"] ? "hit" : use["miss"] ? "miss" : "none"
            if IsObject(slot)
                state := slot.state, cshow := slot.show
            if (!IsObject(slot) && state = "none" && IsObject(pt := this.JudgePartial(texts, t)))
                state := pt.state, show := pt.show
            if (state != "none")
                allNone := false
            if (t.must)
                mustMiss += (state = "miss" || state = "none"), mustOpen += (state = "unsure")
            else
                optional++, hits += (state = "hit"), open += (state = "unsure")
            shown := cshow != "" ? cshow : show != "" ? show : "?"
            if (IsObject(t.skills) && t.skills.Length > 1)
                shown .= " (" t.skills.Length " möglich)"
            label := (t.must ? "!" : "") (t.sect != "" ? t.sect ": " : "") t.names[1]
            summary .= label "=" shown "  "
            detail .= label ": " (state = "none" ? "nicht gefunden" : shown)
                . "   (Ziel " t.op " " t.val ")   " (state = "hit" ? "OK" : state = "unsure" ? "UNKLAR" : "--") "`n"
        }
        need := (this.Ini("Ziele", "Modus", "alle") = "mindestens")
            ? Min(optional, Integer(this.Ini("Ziele", "MindestTreffer", "1"))) : optional
        ok := !mustMiss && !mustOpen && hits >= need
        return {ok: ok, unsure: !ok && !mustMiss && hits + open >= need, allNone: allNone,
            summary: Trim(summary), detail: detail}
    }

    ; ------------------------------------------------------------------ Maus
    ; Alle Bewegungen laufen hierüber. Die Maus des Nutzers wird nie gesperrt: geklickt wird fest
    ; auf Koordinaten, und war jemand an der Maus, wird das Item einfach neu angefahren.
    static Mv(x, y) {
        MouseMove(x, y, 0)
    }

    static Tick() {
        return A_TickCount
    }

    static Pause(ms) {
        Sleep(ms)
    }

    static MousePos(&x, &y) {
        CoordMode("Mouse", "Screen")
        MouseGetPos(&x, &y)
    }

    ; steht die Maus (ungefähr) auf dem Punkt?
    static AtPoint(p, tol := 14) {
        this.MousePos(&x, &y)
        return Abs(x - p[1]) <= tol && Abs(y - p[2]) <= tol
    }

    static Button(p, btn, down) {
        Click(p[1] " " p[2] " " btn " " (down ? "Down" : "Up"))
    }

    ; Klick wie von Hand: in Schritten auf den Knopf fahren, warten bis der Tooltip des Items
    ; weg ist (er verdeckt den Enhance-Knopf), Taste 50 ms halten. Ein Klick mit 0 ms geht im
    ; Spiel gelegentlich verloren.
    static ClickAt(p, btn := "Left", times := 1) {
        CoordMode("Mouse", "Screen")
        this.Mv(p[1] - 10, p[2] + 4)
        this.Pause(90)
        this.Mv(p[1] - 4, p[2] + 1)
        this.Pause(25)
        this.Mv(p[1], p[2])
        this.Pause(90)
        loop times {
            this.Button(p, btn, true)
            this.Pause(50)
            this.Button(p, btn, false)
            this.Pause(times > 1 ? 60 : 30)
        }
    }

    ; Aufs Item fahren, in kleinen Schritten und mit Wackeln - ein Sprung löst im Spiel keinen
    ; Tooltip aus. Jede Wiederholung (n) kommt aus einer anderen Richtung und trifft eine etwas
    ; andere Stelle; vorher verlässt die Maus den Platz, damit der Tooltip neu aufgebaut wird.
    static Hover(p, n := 0) {
        static dirs := [[-40, 40], [-46, 4], [-34, -38], [2, -46], [-56, 20]]
        static offs := [[0, 0], [4, 3], [-4, -3], [5, -4], [-5, 4]]
        CoordMode("Mouse", "Screen")
        k := Mod(n, dirs.Length) + 1
        dx := dirs[k][1], dy := dirs[k][2], x := p[1] + offs[k][1], y := p[2] + offs[k][2]
        this.Mv(x + dx, y + dy)
        this.Pause(n ? 160 : 60)
        loop 8 {
            f := 1 - A_Index / 8
            this.Mv(Round(x + dx * f), Round(y + dy * f))
            this.Pause(15)
        }
        this.Pause(70)
        for w in [[3, 2], [-2, 1], [0, 0]] {
            this.Mv(x + w[1], y + w[2])
            this.Pause(35)
        }
    }

    ; ------------------------------------------------------------------ Spielfenster
    ; oberstes Fenster an einem Punkt (0 = keins)
    static RootAt(p) {
        h := DllCall("WindowFromPoint", "int64", (p[2] << 32) | (p[1] & 0xFFFFFFFF), "ptr")
        return h ? DllCall("GetAncestor", "ptr", h, "uint", 2, "ptr") : 0
    }

    static ActiveRoot() {
        h := WinExist("A")
        return h ? DllCall("GetAncestor", "ptr", h, "uint", 2, "ptr") : 0
    }

    ; Beim Start gilt das Fenster unter den Punkten nur dann als Spiel, wenn es auch das aktive
    ; ist (oder Vendetta selbst aktiv ist) - sonst liegt vielleicht etwas anderes davor.
    static LooksLikeGame(h) {
        if (!h || this.IsOwnWindow(h))
            return false
        act := this.ActiveRoot()
        return !act || act = h || this.IsOwnWindow(act)
    }

    static IsOwnWindow(h) {
        try return WinGetPID("ahk_id " h) = ProcessExist()
        return false
    }

    static GameAlive() {
        return WinExist("ahk_id " this.GameHwnd) ? true : false
    }

    static GameToFront() {
        if !this.GameHwnd
            return
        try {
            if !WinActive("ahk_id " this.GameHwnd) {
                WinActivate("ahk_id " this.GameHwnd)
                this.Pause(200)
            }
        }
    }

    ; Liegt an allen Punkten wirklich das Spielfenster? Sonst nicht klicken, sondern warten:
    ; ein Klick in ein anderes Fenster ist die häufigste Art, sich zu "verklicken".
    ; Rückgabe "" = alles gut, sonst der Grund zum Anhalten.
    static WaitGame(points, timeout := 60000) {
        t0 := this.Tick()
        loop {
            if this.StopReq
                return ""
            bad := ""
            for p in points {
                h := this.RootAt(p)
                if !this.GameHwnd {
                    if this.LooksLikeGame(h)
                        this.GameHwnd := h
                    else {
                        bad := this.IsOwnWindow(h) ? "Vendetta verdeckt das Spielfenster" : "Das Spielfenster ist nicht im Vordergrund"
                        break
                    }
                }
                if (h != this.GameHwnd) {
                    bad := "Das Spielfenster ist verdeckt"
                    break
                }
            }
            if (this.GameHwnd && !this.GameAlive())
                return "Das Spielfenster wurde geschlossen."
            if (bad = "") {
                this.GameToFront()
                return ""
            }
            if this.GameHwnd
                this.GameToFront()
            if (this.Tick() - t0 > timeout)
                return bad "."
            this.Status(bad " – warte ...")
            this.Pause(300)
        }
    }

    ; Punkte, die der Ablauf benutzt
    static UsedPoints(steps) {
        out := [], seen := Map()
        for st in steps
            for n in this.StepPoints(st)
                if !seen.Has(n) {
                    seen[n] := true
                    try out.Push(this.GetPoint(n))
                }
        return out
    }

    ; n = wievielter Anlauf in Folge ohne Änderung. Ab dem zweiten wird leicht versetzt geklickt:
    ; war der Punkt am Rand des Knopfs eingemessen, trifft eine der Stellen.
    static RunSteps(steps, n := 0) {
        static offs := [[0, 0], [0, -3], [-5, -2], [5, -2], [0, 3], [-3, -5]]
        CoordMode("Mouse", "Screen")
        o := offs[Mod(this.ClickOff + n, offs.Length) + 1]
        for st in steps {
            if this.StopReq
                return
            a := st[1]
            if (a = "click" || a = "rclick" || a = "dclick") {
                p := this.GetPoint(st[2])
                this.ClickAt([p[1] + o[1], p[2] + o[2]], a = "rclick" ? "Right" : "Left", a = "dclick" ? 2 : 1)
            } else if (a = "hover") {
                this.Hover(this.GetPoint(st[2]), this.HoverOff + n)
            } else if (a = "drag") {
                p1 := this.GetPoint(st[2]), p2 := this.GetPoint(st[3])
                this.Mv(p1[1], p1[2])
                this.Pause(90)
                this.Button(p1, "Left", true)
                this.Pause(150)
                loop 10 {
                    this.Mv(Round(p1[1] + (p2[1] - p1[1]) * A_Index / 10), Round(p1[2] + (p2[2] - p1[2]) * A_Index / 10))
                    this.Pause(20)
                }
                this.Pause(150)
                this.Button(p2, "Left", false)
            } else if (a = "key") {
                Send("{" st[2] " down}")
                this.Pause(50)
                Send("{" st[2] " up}")
            } else if (a = "wait") {
                this.Pause(Integer(st[2]))
            } else {
                throw Error("Unbekannter Schritt: " a)
            }
        }
    }

    ; Auf den neuen Tooltip warten: lesen, und solange nichts oder noch der alte Wurf zu sehen
    ; ist, neu anfahren und mit anderer Einstellung lesen. Klickt NIE auf Enhance.
    ; Rückgabe: {text, key, changed, hovers, rounds}
    static ReadTip(prevTexts, targets, waitChg, maxWait, maxMiss) {
        hovers := 0, rounds := 0, v := 0, staleRounds := 0
        text := this.ReadStats()
        loop {
            t0 := this.Tick(), last := t0, old := ""
            loop {
                key := this.StatKey(text, targets)
                stale := key != "" && waitChg && this.SameAny(text, prevTexts)
                if stale
                    old := text
                if ((key != "" && !stale) || this.StopReq || this.Tick() - t0 >= maxWait)
                    break
                if (IsObject(this.HoverAt) && (this.Tick() - last >= (key = "" ? 400 : 900) || !this.AtPoint(this.HoverAt))) {
                    hovers++
                    this.Hover(this.HoverAt, this.HoverOff + hovers)
                    this.Pause(230)
                    last := this.Tick()
                } else
                    this.Pause(120)
                if (key = "")
                    v++
                text := this.ReadStats(v)
            }
            if (key != "" || this.StopReq)
                break
            ; am Rundenende leer, zwischendurch war aber der alte Wurf zu sehen: Tooltip und OCR gehen also,
            ; es hat sich nur nichts geändert. Zur Sicherheit erst nach der zweiten solchen Runde, denn der
            ; Tooltip verschwindet auch genau dann, wenn der neue Wurf ankommt.
            if (old != "" && ++staleRounds >= 2) {
                text := old, key := this.StatKey(old, targets)
                break
            }
            rounds++
            if (rounds >= maxMiss)
                break
            this.Status("Tooltip nicht zu sehen – neuer Anlauf " rounds " / " maxMiss)
            if (this.WaitGame(IsObject(this.HoverAt) ? [this.HoverAt] : []) != "")
                break
        }
        return {text: text, key: key, changed: key != "" && !(waitChg && this.SameAny(text, prevTexts)), hovers: hovers, rounds: rounds}
    }

    ; ------------------------------------------------------------------ Start / Stopp
    static Toggle(delayMs := 0) {
        if this.CalActive
            return
        if this.Running {
            this.StopReq := true
            this.Status("Stoppe nach diesem Schritt ...")
            return
        }
        this.Start(delayMs)
    }

    ; delayMs: Zeit, um vorher ins Spielfenster zu wechseln (z.B. beim Start per Button)
    static Start(delayMs := 0) {
        if this.Running || this.CalActive
            return
        if this.NeedCalibration()
            return
        try {
            msg := this.CheckTargets(this.ReadTargets())
            if (msg != "") {
                this.Status("Ziele unerreichbar – nicht gestartet.")
                this.ClearStatusLater(4000)
                MsgBox("Diese Ziele können nie erreicht werden, deshalb wurde nicht gestartet:`n`n" msg, "Rappelz Erweckung", "Icon!")
                return
            }
        }
        this.Running := true
        this.StopReq := false
        this.StartDelay := delayMs
        SetTimer(() => this._Run(), -10)
    }

    static Stop() {
        if this.CalActive {
            this.CalActive := false
            this.Status("Kalibrierung abgebrochen.")
            this.ClearStatusLater(2500)
            return
        }
        this.StopReq := true
    }

    static _Run() {
        result := "", found := false, warn := false
        try {
            steps    := this.ReadSteps()
            targets  := this.ReadTargets()
            maxTries := Integer(this.Ini("Allgemein", "MaxVersuche", "100"))
            waitRead := Integer(this.Ini("Allgemein", "WartenVorLesen", "600"))
            maxMiss  := Integer(this.Ini("Allgemein", "MaxUnlesbar", "8"))
            waitChg  := this.Ini("Allgemein", "AufAenderungWarten", "1") = "1"
            maxWait  := Integer(this.Ini("Allgemein", "MaxWartezeit", "4000"))
            maxSame  := Integer(this.Ini("Allgemein", "MaxUnveraendert", "8"))
            same := 0
            prevTexts := []      ; alle Lesungen des vorigen Wurfs
            this.HoverAt := "", this.GameHwnd := 0, this.ClickOff := 0, this.HoverOff := 0
            no := 0              ; gezählt werden Rolls; ein neuer Anlauf ohne Änderung zählt nicht mit
            hp := this.HoverPoint()
            if (hp != "")
                try this.HoverAt := this.GetPoint(hp)
            points := this.UsedPoints(steps)
            DirCreate(this.LogDir)
            logFile := this.LogDir "\run_" FormatTime(, "yyyyMMdd_HHmmss") ".txt"
            FileAppend("# " this.ArtName(this.Art()) "`n", logFile, "UTF-8")
            result := "Maximale Versuche (" maxTries ") erreicht."

            ; Startverzögerung (in 100-ms-Schritten, damit Stopp sofort greift)
            endT := this.Tick() + this.StartDelay
            while (this.Tick() < endT && !this.StopReq) {
                this.Status("Start in " Ceil((endT - this.Tick()) / 1000) " s – Spielfenster aktivieren!")
                this.Pause(100)
            }
            ; Ausgangswerte merken, um nach dem Klick die Veränderung zu erkennen. Dafür erst aufs
            ; Item fahren - sonst gälte beim ersten Versuch auch der alte Wurf als neu.
            why := this.WaitGame(points)
            if (why = "" && waitChg && !this.StopReq) {
                if IsObject(this.HoverAt) {
                    this.Hover(this.HoverAt)
                    this.Pause(300)
                }
                try prevTexts := [this.ReadStats()]
            }

            loop {
                ; "Unbegrenzt" wird laufend gelesen, lässt sich also auch mitten im Lauf umschalten
                unlimited := this.Unlimited()
                if (!same && no >= maxTries && !unlimited)
                    break
                if this.StopReq {
                    result := "Gestoppt nach " no " Versuchen."
                    break
                }
                if !same
                    no++
                if (why = "")
                    why := this.WaitGame(points)
                if (why != "") {
                    warn := true
                    result := why "`nAngehalten nach " (no - 1) " Versuchen."
                    FileAppend("[" no "] " why "  -> angehalten`n", logFile, "UTF-8")
                    break
                }
                this.Status("Erweckung " no " / " (unlimited ? "∞" : maxTries) (same ? "   (keine Änderung, Anlauf " same + 1 " / " maxSame ")" : ""))
                this.RunSteps(steps, same)
                if this.StopReq {
                    result := "Gestoppt bei Versuch " no "."
                    break
                }
                this.Pause(waitRead)
                ; Erst weiter, wenn wirklich Stats gelesen wurden (und bei waitChg neue).
                ; Eine leere Lesung zählt NIE als Änderung.
                r := this.ReadTip(prevTexts, targets, waitChg, same ? Min(maxWait, 3000) + 250 * same : maxWait, maxMiss)
                text := r.text, key := r.key
                if (key = "") {
                    FileAppend("[" no "] NICHT LESBAR nach " r.hovers " Anfahrten  -> angehalten`n", logFile, "UTF-8")
                    if this.StopReq
                        result := "Gestoppt bei Versuch " no " (Werte nicht gelesen)."
                    else {
                        warn := true
                        result := "Erweckungs-Stats nicht lesbar – angehalten, damit nichts verloren geht.`n"
                            . "Bitte das Item selbst ansehen.`n"
                            . "(Tooltip nicht sichtbar? Target-Punkt richtig? Test ausführen.)"
                    }
                    break
                }
                changed := r.changed
                if (waitChg && !changed) {
                    ; Verklickt, Klick verschluckt oder Spiel hängt kurz: nicht gleich aufgeben, sondern
                    ; leicht versetzt nochmal klicken. Der Wurf ist schon beurteilt, deshalb sofort weiter -
                    ; je kürzer der Abstand zur letzten Lesung, desto sicherer ist nichts Neues da.
                    same++
                    FileAppend("[" no "] keine Änderung, Anlauf " same " / " maxSame "`n", logFile, "UTF-8")
                    ; sicherheitshalber trotzdem prüfen: sieht es nach Treffer aus, wird ganz normal nachgelesen
                    e := this.Evaluate([text], targets)
                    if (e.ok || e.unsure) {
                        texts := this.ReadMore(text, targets), e := this.Evaluate(texts, targets)
                        if (e.ok || e.unsure) {
                            found := e.ok, warn := !e.ok
                            result := (e.ok ? "ZIELWERTE ERREICHT nach " no " Versuchen!" : "WERT UNKLAR bei Versuch " no " – angehalten, bitte selbst prüfen:") "`n`n" e.detail
                            break
                        }
                    }
                    if (same < maxSame)
                        continue
                    warn := true
                    result := "Werte haben sich " same "x hintereinander nicht verändert – Abbruch.`n"
                        . "(Steine leer? Erweckungsfenster zu? Button-Punkt richtig?)"
                    break
                }
                ; hat es erst versetzt geklappt, dort weitermachen
                this.ClickOff += same, this.HoverOff += r.hovers, same := 0

                texts := this.ReadMore(text, targets)
                prevTexts := texts
                e := this.Evaluate(texts, targets)
                entry := "[" no "] " e.summary (e.ok ? "  -> TREFFER" : e.unsure ? "  -> UNKLAR, angehalten" : "  -> weiter")
                    . (r.hovers ? "   (Tooltip nach " r.hovers "x Neuanfahren)" : "")
                    . "`n"
                for t in texts
                    entry .= "    " A_Index ": " StrReplace(StrReplace(t, "`r"), "`n", " | ") "`n"
                FileAppend(entry, logFile, "UTF-8")

                if e.ok {
                    found := true
                    result := "ZIELWERTE ERREICHT nach " no " Versuchen!`n`n" e.detail
                    break
                }
                if e.unsure {
                    warn := true
                    result := "WERT UNKLAR bei Versuch " no " – angehalten, bitte selbst prüfen:`n`n" e.detail
                        . "`nPasst der Wert nicht, einfach wieder starten."
                    break
                }
            }
        } catch as err {
            result := "Fehler: " err.Message
        }
        this.Running := false
        this.HoverAt := ""
        this.Status("")
        if warn
            SoundBeep(500, 900)
        if found
            SoundBeep(1000, 600)
        if this.OnDone
            this.OnDone.Call(found, result)
        else
            MsgBox(result, "Rappelz Erweckung", found ? "Iconi" : "")
    }

    ; ------------------------------------------------------------------ Test
    static Test() {
        if this.Running || this.CalActive
            return
        if this.NeedCalibration()
            return
        try {
            targets := this.ReadTargets()
            this.StopReq := false
            text := ""
            loop 4
                if (this.StatKey(text := this.ReadStats(A_Index - 1), targets) != "")
                    break
            texts := this.ReadMore(text, targets)
            e := this.Evaluate(texts, targets)
            if this.OnTest {
                this.OnTest.Call(text, e.detail, e.ok)
                return
            }
            langs := ""
            try langs := this.OcrLib().GetAvailableLanguages()
            shown := ""
            for line in StrSplit(text, "`n", "`r")
                if (SubStr(line, 1, 1) = "§")
                    shown .= "[" SubStr(line, 2) "]`n"
                else if RegExMatch(line, "\d")
                    shown .= "   " line "`n"
            if (StrLen(shown) > 1500)
                shown := SubStr(shown, 1, 1500) "`n..."
            MsgBox("Gelesene Erweckungs-Stats:`n---------------`n" (shown = "" ? "(nichts gefunden – Tooltip sichtbar?)`n" : shown) "---------------`n`n" e.detail
                . "`nErgebnis: " (e.ok ? "ZIEL ERREICHT" : e.unsure ? "UNKLAR" : "nicht erreicht")
                . (langs != "" ? "`n`nVerfügbare OCR-Sprachen: " StrReplace(langs, "`n", ", ") : ""),
                "Rappelz Erweckung – Test")
        } catch as err {
            MsgBox("Fehler: " err.Message, "Rappelz Erweckung")
        }
    }
}
