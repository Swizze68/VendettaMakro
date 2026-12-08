; ============================================================================
; RAPPELZ ERWECKUNG - Hintergrund-Test (AutoHotkey v2)
;
; Prüft, ob das Erwecken im Hintergrund möglich wäre:
;   1. Lässt sich das Spielfenster lesen, obwohl ein anderes Fenster darüber liegt?
;   2. Zeigt das Spiel den Item-Tooltip, wenn nur Fensternachrichten kommen (echte Maus woanders)?
;   3. Gegenprobe: echte Maus aufs Item - ist der Tooltip dann lesbar?
;
; Hier wird nie geklickt und keine Taste gesendet, nur WM_MOUSEMOVE. Es gehen keine Steine verloren.
; Kein Eingriff ins Spiel: keine Hooks, kein Einschleusen von Code, kein Lesen des Speichers.
; Braucht RappelzErweckung_Lib.ahk und OCR.ahk.
; ============================================================================
class ErwBg {
    static E := Erweckung
    static ShowOpt := ""          ; Anzeigeoption des Deckfensters (Tests: "NA")
    static Cover := ""
    static Lines := []
    static Pics := 0
    static CoverColor := 0x2A4D3B
    ; [Name, Art]  3/1 = PrintWindow-Schalter, -1 = Fenster-DC, -5 = Windows.Graphics.Capture
    static Methods := [["PrintWindow voll", 3], ["PrintWindow", 1], ["Fenster-DC", -1], ["Direct3D", -5]]

    static Run() {
        E := this.E
        if (E.Running || E.CalActive || E.NeedCalibration())
            return
        this.Lines := [], this.Pics := 0, this.Doubt := false
        this.Stamp := FormatTime(, "yyyyMMdd_HHmmss")
        E.Running := true, E.StopReq := false
        r := ""
        E.MousePos(&mx, &my)
        this.Home := [mx, my]
        try r := this.Steps()
        catch as err {
            r := {code: "fehler", msg: "Fehler: " err.Message " (" err.What ", Zeile " err.Line ")"}
            E.Fail(err, "Hintergrund-Test")
        }
        this.LetGo()
        this.CoverOff()
        if this.Moved
            E.Mv(mx, my)
        this.Moved := false
        E.Running := false, E.StopReq := false, E.GameHwnd := 0
        this.Log("ERGEBNIS [" r.code "] " StrReplace(r.msg, "`n", " "))
        file := this.SaveLog()
        E.Status("Hintergrund-Test fertig")
        E.ClearStatusLater(4000)
        this.Say(r.msg (file = "" ? "" : "`n`nProtokoll: " file))
        return r
    }
    static Moved := false
    static Home := [0, 0]
    static Stamp := ""

    static Say(msg) {
        MsgBox(msg, "Rappelz Erweckung – Hintergrund-Test", "Iconi")
    }

    static Log(s) {
        this.Lines.Push(s)
    }

    static Aborted() {
        return this.E.StopReq
    }

    ; ------------------------------------------------------------------ Ablauf
    static Steps() {
        E := this.E
        item := E.GetPoint(this.StepPoint("hover", "target_item"))
        btn := E.GetPoint(this.StepPoint("click", "enhance_button"))
        this.Log("Item " item[1] "," item[2] "  Enhance-Knopf " btn[1] "," btn[2] "  Admin=" A_IsAdmin "  Windows " A_OSVersion "  DPI " A_ScreenDPI)
        stop := {code: "abbruch", msg: "Der Hintergrund-Test wurde abgebrochen."}

        wins := this.Candidates(item, btn)
        if !wins.Length
            return {code: "kein_fenster", msg: "An den kalibrierten Punkten liegt kein Spielfenster.`n`n"
                . "Bitte das Spiel sichtbar machen (nicht minimiert), das Enhance-Fenster öffnen und bei Bedarf neu kalibrieren (F8)."}
        for h in wins
            this.Log("Kandidat " h ": " this.Info(h))

        ; ---- 1. Lesen, während ein Fenster darüber liegt
        E.Status("Hintergrund-Test 1/3: verdecktes Fenster lesen ...")
        this.CoverOn(wins[1])
        E.Pause(700)
        found := "", first := ""
        for h in wins {
            for m in this.Methods {
                if this.Aborted()
                    return stop
                if (m[2] = -5 && IsObject(first))
                    continue                ; Direct3D nur, wenn nichts anderes Bilder liefert
                a := this.Probe(h, m, btn)
                this.Log("Lesen  Fenster " h "  " m[1] ": " a.info)
                if a.words {
                    found := {h: h, m: m}
                    break
                }
                if (a.live && !IsObject(first))
                    first := {h: h, m: m}
            }
            if IsObject(found)
                break
        }
        readOk := IsObject(found)
        use := readOk ? found : IsObject(first) ? first : {h: wins[1], m: this.Methods[1]}
        h := use.h, m := use.m
        this.Log("benutzt: Fenster " h " mit " m[1] "  Enhance-Fenster erkannt=" readOk "  Bild vorhanden=" (readOk || IsObject(first)))

        ; ---- 2. Hover nur mit Nachrichten, echte Maus woanders
        if !this.MouseAway(item)
            return {code: "maus", msg: "Die Maus lag die ganze Zeit über dem Item. Bitte den Test noch einmal starten und die Maus wegbewegen."}
        base := this.Read(h, m, item)
        this.Log("vor dem Hover: " this.Short(base))
        if base.ok
            return {code: "schon_offen", msg: "Der Tooltip war schon vor dem Test offen. Bitte die Maus vom Item nehmen und noch einmal starten."}
        hover := this.HoverPhase(h, m, item, btn, &rights)
        this.CoverOff()

        ; ---- 3. Gegenprobe mit der echten Maus
        if this.Aborted()
            return stop
        E.Status("Hintergrund-Test 3/3: Gegenprobe mit der Maus ...")
        ctl := this.Control(h, item)
        this.Log("Gegenprobe: Bildschirm=" ctl.screen "  Fenster=" ctl.win "  " ctl.info)

        ; Hat die benutzte Lesemethode selbst bei offenem Tooltip nichts gelesen (z. B. eingefrorenes Bild),
        ; beweist der Fehlschlag oben nichts -> mit jeder Methode wiederholen, die es kann
        covered := false
        for w in ctl.methods
            covered := covered || w[2] = m[2]
        if (!IsObject(hover) && !covered)
            for w in ctl.methods {
                if this.Aborted()
                    return stop
                this.CoverOn(h)
                E.Pause(700)
                a := this.Probe(h, w, btn)
                this.Log("Wiederholung mit " w[1] "  verdeckt: " a.info)
                if a.live {
                    covered := true
                    if this.MouseAway(item)
                        hover := this.HoverPhase(h, w, item, btn, &rights)
                }
                this.CoverOff()
                if IsObject(hover)
                    break
            }
        if this.Aborted()
            return stop
        return this.Verdict(covered, hover, rights, ctl)
    }

    ; alle Nachrichten-Varianten durchprobieren; rights = mindestens eine Nachricht wurde angenommen
    static HoverPhase(h, m, item, btn, &rights) {
        rights := false
        this.Faked := h
        for k, v in this.Variants(h, item) {
            if this.Aborted()
                break
            this.E.Status("Hintergrund-Test 2/3: Tooltip ohne Maus, Versuch " k " ...")
            res := this.TryHover(v, h, m, item, btn)
            this.Log("Hover  " v.name ": " res.info)
            rights := rights || res.sent
            if res.ok {
                this.LetGo()
                return v
            }
        }
        this.LetGo()
        return ""
    }
    static Faked := 0

    static Verdict(covered, hover, rights, ctl) {
        if IsObject(hover)
            return {code: "moeglich", msg: "GUTE NACHRICHT: Der Hintergrund-Modus ist möglich.`n`n"
                . "• Verdecktes Fenster lesen: ja`n• Tooltip ohne Maus: ja, mehrfach bestätigt (" hover.name ")`n`n"
                . "Offen ist nur noch der Klick auf Enhance – den testet dieser Test absichtlich nicht."}
        if this.Doubt
            return {code: "zweifel", msg: "Kein sicheres Ergebnis: Ein Tooltip war zu sehen, ließ sich aber nicht per Nachricht schließen und wieder öffnen.`n`n"
                . "Bitte die Maus ganz vom Spiel wegnehmen und den Test noch einmal starten."}
        if !rights
            return {code: "rechte", msg: "Vendetta darf dem Spiel keine Nachrichten schicken. Bitte Vendetta als Administrator starten und den Test wiederholen."}
        if (!ctl.screen && !ctl.win)
            return {code: "unklar", msg: "Kein klares Ergebnis: Auch mit der echten Maus wurde kein Tooltip gelesen.`n`n"
                . "Bitte prüfen: Enhance-Fenster offen, Item eingelegt, Kalibrierung richtig, richtige Art (Erweckung/Identifikation) gewählt. "
                . "Dann den Test wiederholen." (ctl.info = "" ? "" : "`n(" ctl.info ")")}
        if (!ctl.win || !covered)
            return {code: "lesen_nein", msg: "Der Hintergrund-Modus geht so nicht: Der Tooltip ist im Hintergrund nicht lesbar.`n`n"
                . "• Tooltip am Bildschirm lesen: " (ctl.screen ? "ja" : "nein") "`n• Tooltip aus dem Fenster lesen: "
                . (ctl.win ? "nur, wenn es vorne liegt" : "nein")}
        return {code: "hover_nein", msg: "Der Hintergrund-Modus geht nicht: Das Spiel zeigt den Tooltip nur bei der echten Maus.`n`n"
            . "• Tooltip aus dem Fenster lesen: ja`n• Tooltip ohne Maus: nein`n`nBleibt der Leerlauf-Modus oder ein zweiter PC."}
    }

    ; Name des ersten Punktes, den eine Aktion im Ablauf benutzt
    static StepPoint(action, def) {
        for v in this.E.GetList("Ablauf", "Schritt")
            if RegExMatch(v, "i)^\s*" action "\s+(\S+)", &m)
                return m[1]
        return def
    }

    ; ------------------------------------------------------------------ Fenster
    ; sichtbare fremde Fenster, in deren Innenfläche beide Punkte liegen, von vorne nach hinten
    static Candidates(item, btn) {
        out := []
        for h in WinGetList() {
            try {
                if (this.E.IsOwnWindow(h) || WinGetMinMax("ahk_id " h) = -1)
                    continue
                if (WinGetClass("ahk_id " h) ~= "i)^(Progman|WorkerW|Shell_|Windows\.UI|Xaml|tooltips_class32|ApplicationFrame)")
                    continue
                if this.Cloaked(h)
                    continue
                if (WinGetExStyle("ahk_id " h) & 0x20)          ; durchklickbar (z. B. NVIDIA Overlay)
                    continue
                WinGetClientPos(&x, &y, &w, &ht, "ahk_id " h)
                if (w < 400 || ht < 300)
                    continue
                if (item[1] < x || item[1] >= x + w || item[2] < y || item[2] >= y + ht
                    || btn[1] < x || btn[1] >= x + w || btn[2] < y || btn[2] >= y + ht)
                    continue
                out.Push(h)
            }
            if (out.Length >= 5)
                break
        }
        return out
    }

    static Cloaked(h) {
        c := 0
        try DllCall("dwmapi\DwmGetWindowAttribute", "ptr", h, "uint", 14, "int*", &c, "uint", 4)
        return c != 0
    }

    static Info(h) {
        s := "?"
        try {
            WinGetClientPos(&x, &y, &w, &ht, "ahk_id " h)
            s := "Klasse " WinGetClass("ahk_id " h) "  Prozess " WinGetProcessName("ahk_id " h) "  " w "x" ht " bei " x "," y
        }
        return s
    }

    ; undurchsichtiges Fenster über das Spiel legen: so ist es wirklich verdeckt und nicht aktiv
    static CoverOn(h) {
        this.CoverOff()
        WinGetClientPos(&x, &y, &w, &ht, "ahk_id " h)
        s := A_ScreenDPI / 96
        c := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale", "Vendetta Test")
        c.BackColor := Format("{:06X}", this.CoverColor)
        c.SetFont("s16 cFFFFFF bold", "Segoe UI")
        c.Add("Text", "x" Round(30 * s) " y" Round(30 * s) " w" Max(200, w - Round(60 * s)) " BackgroundTrans",
            "Vendetta prüft gerade im Hintergrund.`nBitte die Maus 1 bis 2 Minuten von dieser Fläche fernhalten.`nAbbrechen: F10 oder Not-Aus")
        c.Show("x" x " y" y " w" w " h" ht " " this.ShowOpt)
        this.Cover := c
    }

    static CoverOff() {
        if IsObject(this.Cover)
            try this.Cover.Destroy()
        this.Cover := ""
    }

    ; echte Maus muss vom Item weg sein, sonst beweist der Test nichts (wartet bis 15 s)
    static MouseAway(item) {
        loop 50 {
            this.E.MousePos(&x, &y)
            if (Abs(x - item[1]) > 150 || Abs(y - item[2]) > 150)
                return true
            if this.Aborted()
                return true
            this.E.Status("Hintergrund-Test: bitte die Maus vom Item wegbewegen ...")
            this.E.Pause(300)
        }
        return false
    }

    ; ------------------------------------------------------------------ Lesen
    static Client(h, p) {
        pt := Buffer(8), NumPut("int", p[1], "int", p[2], pt)
        DllCall("ScreenToClient", "ptr", h, "ptr", pt)
        return [NumGet(pt, 0, "int"), NumGet(pt, 4, "int")]
    }

    ; Ausschnitt um einen Bildschirmpunkt, in Fensterkoordinaten, auf das Fenster begrenzt
    static Area(h, p, bw, bh) {
        c := this.Client(h, p)
        WinGetClientPos(, , &w, &ht, "ahk_id " h)
        x1 := Max(0, c[1] - bw // 2), y1 := Max(0, c[2] - bh // 2)
        x2 := Min(w, c[1] + bw // 2), y2 := Min(ht, c[2] + bh // 2)
        return [x1, y1, Max(40, x2 - x1), Max(40, y2 - y1)]
    }

    ; Lesebereich (Kasten in Vendetta, [Bereich] Modus=manuell): Bildschirm -> Fensterinhalt, auf das Fenster begrenzt
    static BoxArea(h) {
        r := StrSplit(this.E.Ini("Bereich", "Stats"), ",")
        if (r.Length < 4)
            throw Error("Stat-Bereich fehlt – bitte kalibrieren.")
        c := this.Client(h, [Integer(r[1]), Integer(r[2])])
        WinGetClientPos(, , &w, &ht, "ahk_id " h)
        x1 := Max(0, c[1]), y1 := Max(0, c[2])
        x2 := Min(w, c[1] + Integer(r[3])), y2 := Min(ht, c[2] + Integer(r[4]))
        if (x2 - x1 < 40 || y2 - y1 < 40)
            throw Error("Der Lesebereich liegt nicht über dem Spielfenster.")
        return [x1, y1, x2 - x1, y2 - y1]
    }

    static ItemArea(h, item) {
        if !this.E.AutoArea()
            return this.BoxArea(h)
        return this.Area(h, item, Integer(this.E.Ini("Bereich", "AutoBreite", "1000")), Integer(this.E.Ini("Bereich", "AutoHoehe", "800")))
    }

    ; Ausschnitt des Fensterinhalts als Bitmap: {bm, bits, w, h, ok}
    static Grab(h, kind, r) {
        WinGetClientPos(, , &cw, &ch, "ahk_id " h)
        sdc := DllCall("GetDC", "ptr", 0, "ptr")
        full := DllCall("CreateCompatibleDC", "ptr", sdc, "ptr")
        fbm := DllCall("CreateCompatibleBitmap", "ptr", sdc, "int", cw, "int", ch, "ptr")
        fold := DllCall("SelectObject", "ptr", full, "ptr", fbm, "ptr")
        if (kind > 0)
            ok := DllCall("PrintWindow", "ptr", h, "ptr", full, "uint", kind)
        else {
            wdc := DllCall("GetDC", "ptr", h, "ptr")
            ok := DllCall("BitBlt", "ptr", full, "int", 0, "int", 0, "int", cw, "int", ch, "ptr", wdc, "int", 0, "int", 0, "uint", 0x00CC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", wdc)
        }
        bi := Buffer(40, 0)
        NumPut("uint", 40, "int", r[3], "int", -r[4], "ushort", 1, "ushort", 32, bi)
        dst := DllCall("CreateCompatibleDC", "ptr", sdc, "ptr")
        bm := DllCall("CreateDIBSection", "ptr", dst, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        old := DllCall("SelectObject", "ptr", dst, "ptr", bm, "ptr")
        DllCall("BitBlt", "ptr", dst, "int", 0, "int", 0, "int", r[3], "int", r[4], "ptr", full, "int", r[1], "int", r[2], "uint", 0x00CC0020)
        DllCall("GdiFlush")
        DllCall("SelectObject", "ptr", dst, "ptr", old), DllCall("DeleteDC", "ptr", dst)
        DllCall("SelectObject", "ptr", full, "ptr", fold), DllCall("DeleteObject", "ptr", fbm), DllCall("DeleteDC", "ptr", full)
        DllCall("ReleaseDC", "ptr", 0, "ptr", sdc)
        return {bm: bm, bits: bits, w: r[3], h: r[4], ok: ok}
    }

    static Free(g) {
        DllCall("DeleteObject", "ptr", g.bm)
    }

    ; Stichprobe der Bildpunkte: Farben, Anteil schwarz, Anteil Deckfenster-Farbe
    static Stats(g) {
        cols := Map(), black := 0, cover := 0, n := 0
        loop 50 {
            y := (g.h * A_Index) // 51
            loop 50 {
                c := NumGet(g.bits, (y * g.w + (g.w * A_Index) // 51) * 4, "uint") & 0xFFFFFF
                cols[c] := true, n++, black += (c = 0), cover += (c = this.CoverColor)
            }
        }
        return {cols: cols.Count, black: Round(100 * black / n), cover: Round(100 * cover / n)}
    }

    ; Liefert diese Methode ein brauchbares Bild und ist das Enhance-Fenster darauf zu erkennen?
    static Probe(h, m, btn) {
        r := this.Area(h, btn, 900, 700), words := false, live := false, info := "", txt := ""
        if (m[2] = -5) {
            try {
                txt := this.D3D(h, r, 1.5).Text
                live := true, info := "Bild geliefert"
            } catch as err
                info := "nicht möglich (" err.Message ")"
        } else {
            g := this.Grab(h, m[2], r)
            s := this.Stats(g)
            live := s.cols > 60 && s.black < 95 && s.cover < 50
            info := "ok=" g.ok "  Farben " s.cols "  schwarz " s.black " %  Deckfenster " s.cover " %"
            if live {
                try txt := this.E.OcrLib().FromBitmap(g.bm, {scale: 1.5}).Text
                this.Pic(g, "lesen")
            }
            this.Free(g)
        }
        words := live && RegExMatch(txt, "i)Enhanc|Material|Verzaub|Enchant|Result|Ergebnis") ? true : false
        return {words: words, live: live, info: info (txt = "" ? "" : "  Text: " SubStr(RegExReplace(txt, "\s+", " "), 1, 140))}
    }

    static D3D(h, r, scale) {
        cm := A_CoordModePixel
        CoordMode("Pixel", "Client")
        try return this.E.OcrLib().FromWindow("ahk_id " h, {x: r[1], y: r[2], width: r[3], height: r[4], scale: scale, mode: 5})
        finally CoordMode("Pixel", cm)
    }

    ; Tooltip aus dem Fenster lesen: {ok, text}
    static Read(h, m, item, save := "") {
        E := this.E, r := this.ItemArea(h, item), keep := ""
        if (m[2] = -5) {
            try keep := E.SectionText(this.D3D(h, r, 2))
            return {ok: E.StatKey(keep, []) != "", text: keep}
        }
        g := this.Grab(h, m[2], r)
        try {
            if (save != "")
                this.Pic(g, save)
            for p in [[1, 2.5, 7], [0, 2, 0], [1, 2.25, 3], [1, 2, 3]] {
                s := p[2], text := ""
                try s := Min(s, (E.OcrLib().MaxImageDimension - 10) / Max(r[3], r[4]))
                try text := E.SectionText(p[1] ? E.OcrBrightBitmap(g.bm, r[3], r[4], s, 0, 0, p[3]) : E.OcrLib().FromBitmap(g.bm, {scale: s, grayscale: 1}))
                if (E.StatKey(text, []) != "")
                    return {ok: true, text: text}
                if (text != "")
                    keep := text
            }
        } finally this.Free(g)
        return {ok: false, text: keep}
    }

    static Short(t) {
        return (t.ok ? "Tooltip gelesen: " : "kein Tooltip") (t.text = "" ? "" : "  " SubStr(StrReplace(RTrim(t.text, "`n"), "`n", " | "), 1, 200))
    }

    ; ------------------------------------------------------------------ Hover per Nachricht
    static Variants(h, item) {
        out := [{name: "nur Mausbewegung", to: h, cursor: false, focus: false, send: false},
            {name: "Mausbewegung + Mauszeiger", to: h, cursor: true, focus: false, send: false},
            {name: "Mausbewegung + aktiv gemeldet", to: h, cursor: true, focus: true, send: false},
            {name: "direkt gesendet + aktiv gemeldet", to: h, cursor: true, focus: true, send: true}]
        c := this.Client(h, item)
        kid := DllCall("RealChildWindowFromPoint", "ptr", h, "int64", (c[2] << 32) | (c[1] & 0xFFFFFFFF), "ptr")
        if (kid && kid != h)
            out.Push({name: "ans Unterelement", to: kid, cursor: true, focus: true, send: false})
        return out
    }

    static Msg(v, msg, w, l) {
        if v.send
            return DllCall("SendMessageTimeout", "ptr", v.to, "uint", msg, "ptr", w, "ptr", l, "uint", 2, "uint", 500, "uptr*", &res := 0)
        return DllCall("PostMessage", "ptr", v.to, "uint", msg, "ptr", w, "ptr", l)
    }

    ; eine Bewegung an die Stelle p (Bildschirmkoordinaten), ohne Tasten
    static MoveMsg(v, p) {
        c := this.Client(v.to, p)
        if v.cursor
            this.Msg(v, 0x20, v.to, (0x200 << 16) | 1)
        return this.Msg(v, 0x200, 0, ((c[2] & 0xFFFF) << 16) | (c[1] & 0xFFFF))
    }

    static TryHover(v, h, m, item, btn) {
        E := this.E, sent := true, seen := 0, last := {ok: false, text: ""}
        if v.focus {
            DllCall("PostMessage", "ptr", h, "uint", 0x86, "ptr", 1, "ptr", 0)     ; WM_NCACTIVATE
            DllCall("PostMessage", "ptr", h, "uint", 0x06, "ptr", 1, "ptr", 0)     ; WM_ACTIVATE
            DllCall("PostMessage", "ptr", h, "uint", 0x07, "ptr", 0, "ptr", 0)     ; WM_SETFOCUS
            E.Pause(60)
        }
        sent := this.GlideIn(v, item)
        last := this.Look(v, h, m, item, &seen, "hover")
        why := ""
        if (seen >= 2) {
            ; ein einzelner Fund beweist nichts (der Tooltip könnte noch offen sein): zweimal schließen und wieder öffnen
            why := this.Confirm(v, h, m, item, btn)
            if (why != "" && !this.Aborted())
                this.Doubt := true
        }
        this.MoveMsg(v, [btn[1] + 60, btn[2] + 60])
        E.Pause(400)
        return {ok: seen >= 2 && why = "", sent: sent, info: (sent ? "" : "NACHRICHT ABGELEHNT  ") "gesehen " seen "x  "
            . (seen < 2 ? "" : why = "" ? "BESTÄTIGT (2x geschlossen und wieder geöffnet)  " : "NICHT BESTÄTIGT: " why "  ") this.Short(last)}
    }

    ; in kleinen Schritten aufs Item fahren; false = eine Nachricht wurde abgelehnt
    static GlideIn(v, item) {
        sent := true
        loop 8 {
            f := 1 - A_Index / 8
            if !this.MoveMsg(v, [Round(item[1] - 40 * f), Round(item[2] + 40 * f)])
                sent := false
            this.E.Pause(20)
        }
        return sent
    }

    ; das Spiel könnte den Tooltip nur kurz zeigen -> mehrmals nachsehen und dabei weiter "wackeln"
    static Look(v, h, m, item, &seen, save := "") {
        last := {ok: false, text: ""}, seen := 0
        loop 6 {
            if this.Aborted()
                break
            this.MoveMsg(v, [item[1] + Mod(A_Index, 2), item[2]])
            this.E.Pause(220)
            if !this.MouseAway(item)
                break
            last := this.Read(h, m, item, A_Index = 4 ? save : "")
            if (last.ok && ++seen >= 2)
                break
        }
        return last
    }

    ; Beweis, dass wirklich unsere Nachrichten den Tooltip steuern: "" = ja, sonst der Grund
    static Confirm(v, h, m, item, btn) {
        E := this.E
        WinGetClientPos(&x, &y, &w, &ht, "ahk_id " h)
        loop 2 {
            gone := false
            for p in [[btn[1] + 60, btn[2] + 60], [x + 5, y + 5], [x + w - 6, y + ht - 6]] {
                if this.Aborted()
                    return "abgebrochen"
                this.MoveMsg(v, p)
                E.Pause(500)
                if this.Read(h, m, item).ok
                    continue
                E.Pause(200)
                if !this.Read(h, m, item).ok {
                    gone := true
                    break
                }
            }
            if !gone
                return "Tooltip geht nicht wieder zu"
            this.GlideIn(v, item)
            this.Look(v, h, m, item, &seen)
            if (seen < 2)
                return "Tooltip kommt nicht wieder"
        }
        return ""
    }
    static Doubt := false

    ; vorgetäuschte Aktivierung zurücknehmen
    static LetGo() {
        if !this.Faked
            return
        DllCall("PostMessage", "ptr", this.Faked, "uint", 0x06, "ptr", 0, "ptr", 0)
        DllCall("PostMessage", "ptr", this.Faked, "uint", 0x08, "ptr", 0, "ptr", 0)
        this.Faked := 0
        this.E.Pause(150)
    }

    ; ------------------------------------------------------------------ Gegenprobe
    static Control(h, item) {
        E := this.E, scr := false, win := false, info := "", works := []
        E.GameHwnd := h
        E.GameToFront()
        E.Pause(400)
        if (E.RootAt(item) != h)
            return {screen: false, win: false, methods: [], info: "Über dem Item liegt ein anderes Fenster, Gegenprobe nicht möglich."}
        loop 4 {
            if this.Aborted()
                break
            this.Moved := true, n := A_Index
            E.Hover(item, n - 1)
            E.Pause(700)
            if !scr
                try scr := E.StatKey(E.ReadStats(n - 1), []) != ""
            for m in this.Methods {
                if (m[2] = -5 && win)
                    continue
                t := this.Read(h, m, item, n = 1 && m[2] != -5 ? "gegenprobe" : "")
                this.Log("Gegenprobe " n "  " m[1] ": " this.Short(t))
                if t.ok {
                    win := true, known := false
                    for w in works
                        known := known || w[2] = m[2]
                    if !known
                        works.Push(m), info .= (info = "" ? "lesbar mit " : ", ") m[1]
                }
            }
            if (scr && win)
                break
        }
        ; Maus zurück, damit sie eine Wiederholung nicht verfälscht
        E.Mv(this.Home[1], this.Home[2])
        E.Pause(300)
        return {screen: scr, win: win, methods: works, info: info}
    }

    ; ------------------------------------------------------------------ Protokoll
    static Pic(g, name) {
        if (this.Pics >= 14)
            return
        this.Pics++
        try {
            DirCreate(this.E.LogDir)
            si := Buffer(24, 0), NumPut("uint", 1, si)
            DllCall("LoadLibrary", "str", "gdiplus", "ptr")
            DllCall("gdiplus\GdiplusStartup", "ptr*", &tok := 0, "ptr", si, "ptr", 0)
            DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "ptr", g.bm, "ptr", 0, "ptr*", &pb := 0)
            id := Buffer(16)
            DllCall("ole32\CLSIDFromString", "str", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "ptr", id)
            DllCall("gdiplus\GdipSaveImageToFile", "ptr", pb, "str", this.E.LogDir "\hintergrund_" this.Stamp "_" Format("{:02}", this.Pics) "_" name ".png", "ptr", id, "ptr", 0)
            DllCall("gdiplus\GdipDisposeImage", "ptr", pb)
            DllCall("gdiplus\GdiplusShutdown", "ptr", tok)
        }
    }

    static SaveLog() {
        out := "# Hintergrund-Test " this.Stamp "`r`n"
        for s in this.Lines
            out .= s "`r`n"
        try {
            DirCreate(this.E.LogDir)
            FileAppend(out, this.E.LogDir "\hintergrund_" this.Stamp ".txt", "UTF-8")
            return "hintergrund_" this.Stamp ".txt (Log-Ordner)"
        }
        return ""
    }
}

; ============================================================================
; Hintergrund-Modus: ersetzt während eines Laufs Maus und Bildschirm (Erweckung.Dev).
; Bewegungen und Klicks gehen als Fensternachrichten ans Spiel, gelesen wird der Fensterinhalt.
; Alle Koordinaten sind Fensterkoordinaten - Verschieben oder Verdecken stört also nicht.
; Die echte Maus wird nie bewegt. Ist sie selbst im Spiel, pausiert der Lauf.
; ============================================================================
class ErwHg {
    static E := Erweckung
    static H := 0                 ; Spielfenster
    static OX := 0, OY := 0       ; Lage des Fensters beim Kalibrieren
    static CW := 0, CH := 0       ; Größe der Innenfläche, darf sich im Lauf nicht ändern
    static VX := 0, VY := 0       ; gedachte Mausposition im Fenster
    static Down := false
    static Faked := false
    static Kind := 3              ; PrintWindow-Schalter: nur 3 liefert beim Spiel ein Bild
    static FirstTexts := []             ; Lesungen des Ausgangs-Tooltips
    static Proven := false        ; hat der Klick schon einmal nachweislich gewirkt?
    static Var := 0, VarBase := 0, LastN := 0
    static Last := false
    static VarNames := ["einfach", "mit Mauszeiger", "als aktiv gemeldet", "direkt gesendet"]

    static On() {
        return this.E.Ini("Hintergrund", "Ein", "0") = "1"
    }

    static TakeLast() {
        l := this.Last, this.Last := false
        return l
    }

    ; übernimmt Erweckung.Start, wenn der Schalter an ist
    static Start(delayMs := 0) {
        E := this.E
        this.Last := false
        if !this.On()
            return false
        this.Proven := E.Ini("Hintergrund", "Geprueft", "0") = "1"
        if (!this.Proven && !this.Ask())
            return true
        E.Running := true, E.StopReq := false
        SetTimer(() => this.Go(), -10)
        return true
    }

    ; vor dem allerersten Klick im Hintergrund
    static Ask() {
        return MsgBox("Der Hintergrund-Modus hat in diesem Spiel noch nie geklickt. Der erste Wurf ist deshalb ein Probe-Wurf:`n`n"
            . "•  Er verbraucht wie jeder Wurf einen Satz Steine und verändert das Item.`n"
            . "•  Bitte die Maus ganz aus dem Spielfenster nehmen (z. B. auf den zweiten Monitor), bis der erste Wurf erkannt ist.`n"
            . "•  Kommt der Klick nicht an, probiert Vendetta andere Arten und hält dann an.`n`n"
            . "Hat es einmal geklappt, fragt Vendetta nicht mehr. Ziel erreicht oder unklar hält auch hier immer an.`n`nProbe-Wurf starten?",
            "Rappelz Erweckung – Hintergrund-Modus", "OKCancel Icon!") = "OK"
    }

    static Go() {
        E := this.E, why := ""
        this.Last := true
        try why := this.Prepare()
        catch as err {
            why := "Fehler: " err.Message
            E.Fail(err, "Hintergrund-Start")
        }
        if (why = "" && !E.StopReq) {
            E.StartDelay := 0
            E._Run()
            return
        }
        try this.End()
        E.Dev := "", E.HoverAt := "", E.Running := false
        E.Status("")
        if E.OnDone
            E.OnDone.Call(false, E.StopReq ? "Gestoppt, bevor geklickt wurde." : why)
        else
            MsgBox(E.StopReq ? "Gestoppt, bevor geklickt wurde." : why, "Rappelz Erweckung")
    }

    ; Spielfenster finden und beweisen, dass es das richtige ist: Der Tooltip muss lesbar sein,
    ; bevor zum ersten Mal geklickt wird. "" = bereit, sonst der Grund.
    static Prepare() {
        E := this.E
        steps := E.ReadSteps(), targets := E.ReadTargets()
        for st in steps
            if (st[1] = "key" || st[1] = "drag")
                return "Der Ablauf enthält „" st[1] "“. Das geht im Hintergrund nicht – bitte nur click, hover und wait benutzen."
        hp := E.HoverPoint()
        if (hp = "")
            return "Im Ablauf fehlt „hover“. Ohne Tooltip kann im Hintergrund nichts gelesen werden."
        this.VarBase := Integer(E.Ini("Hintergrund", "Klick", "0")), this.Var := this.VarBase, this.LastN := 0
        this.FirstTexts := [], this.Down := false, this.Faked := false
        E.Dev := ""
        pts := E.UsedPoints(steps)
        size := false
        list := this.Candidates(pts, &size)
        if !list.Length
            return size ? "Das Spielfenster hat jetzt eine andere Größe als beim Kalibrieren. Bitte neu kalibrieren (F8)."
                : "Kein Spielfenster an den kalibrierten Punkten gefunden.`nSpiel minimiert? Enhance-Fenster offen? Sonst neu kalibrieren (F8)."
        good := []
        for c in list {
            this.Attach(c)
            E.Dev := this
            E.HoverAt := E.GetPoint(hp)
            E.Status("Hintergrund: Tooltip suchen ...")
            texts := this.FindTip(targets)
            if E.StopReq
                return "Gestoppt."
            if texts.Length
                good.Push({c: c, texts: texts})
            this.Mv(2, 2)
            E.Pause(150)
        }
        if !good.Length
            return "Im Hintergrund war kein Tooltip zu lesen – nicht gestartet, es wurde nichts geklickt.`n`n"
                . "Enhance-Fenster offen und Item eingelegt? Enhance-Fenster verschoben? Dann neu kalibrieren (F8)."
        if (good.Length > 1)
            return "Es passen mehrere Spielfenster. Bitte das nicht benutzte minimieren, damit nicht im falschen gerollt wird."
        this.Attach(good[1].c)
        E.Dev := this
        this.FirstTexts := good[1].texts
        this.SaveWindow(good[1].c)
        return ""
    }

    ; fremde, sichtbare Fenster, in denen alle Punkte liegen
    static Candidates(pts, &size) {
        E := this.E, out := []
        f := StrSplit(E.Ini("Punkte", "Fenster"), ",")
        known := f.Length >= 5
        for h in WinGetList() {
            try {
                if (E.IsOwnWindow(h) || WinGetMinMax("ahk_id " h) = -1 || ErwBg.Cloaked(h))
                    continue
                if (WinGetExStyle("ahk_id " h) & 0x20)          ; durchklickbar (z. B. NVIDIA Overlay)
                    continue
                cls := WinGetClass("ahk_id " h)
                if (known ? cls != f[5] : cls ~= "i)^(Progman|WorkerW|Shell_|Windows\.UI|Xaml|tooltips_class32|ApplicationFrame|CEF-OSC)")
                    continue
                WinGetClientPos(&x, &y, &w, &ht, "ahk_id " h)
                if (w < 400 || ht < 300)
                    continue
                if (known && (w != Integer(f[3]) || ht != Integer(f[4]))) {
                    size := true
                    continue
                }
                c := {h: h, ox: known ? Integer(f[1]) : x, oy: known ? Integer(f[2]) : y, w: w, ht: ht}
                inside := true
                for p in pts
                    inside := inside && p[1] - c.ox >= 0 && p[1] - c.ox < w && p[2] - c.oy >= 0 && p[2] - c.oy < ht
                if inside
                    out.Push(c)
            }
            if (out.Length >= 4)
                break
        }
        return out
    }

    static Attach(c) {
        this.H := c.h, this.OX := c.ox, this.OY := c.oy, this.CW := c.w, this.CH := c.ht
    }

    ; Punkte sind bewiesen -> Lage merken, falls noch nicht bekannt
    static SaveWindow(c) {
        try if (this.E.Ini("Punkte", "Fenster") = "")
            IniWrite(c.ox "," c.oy "," c.w "," c.ht "," WinGetClass("ahk_id " c.h), this.E.IniPath, "Punkte", "Fenster")
    }

    ; Tooltip per Nachricht öffnen und gründlich lesen: alle Lesungen, leer = nichts gefunden
    static FindTip(targets) {
        E := this.E
        loop 8 {
            if (this.Wait() != "" || E.StopReq)
                return []
            E.Hover(E.HoverAt, A_Index - 1)
            E.Pause(300)
            text := E.ReadStats(A_Index - 1)
            if (E.StatKey(text, targets) != "")
                return E.ReadMore(text, targets)
        }
        return []
    }

    ; ------------------------------------------------------------------ Zustand
    static Info() {
        return "Hintergrund  Fenster " this.H "  " this.CW "x" this.CH "  Klick " (this.Proven ? "bewiesen" : "noch nicht bewiesen")
            . " (" this.VarNames[Mod(this.VarBase, this.VarNames.Length) + 1] ")"
    }

    static Alive() {
        return WinExist("ahk_id " this.H) ? true : false
    }

    ; echte Mausposition und das Fenster darunter (überschreibbar für Tests)
    static RealMouse(&x, &y) {
        pt := Buffer(8, 0)
        DllCall("GetCursorPos", "ptr", pt)
        x := NumGet(pt, 0, "int"), y := NumGet(pt, 4, "int")
    }

    ; Warum gerade nicht geklickt und gelesen werden darf ("" = frei). Die echte Maus im Spiel würde
    ; Bewegungen mischen: falscher Tooltip, Klick an falscher Stelle.
    static Blocked() {
        if !this.Alive()
            return "zu"
        if (WinGetMinMax("ahk_id " this.H) = -1)
            return "Spiel ist minimiert – bitte wiederherstellen (darf verdeckt sein)"
        this.RealMouse(&x, &y)
        if (this.E.RootAt([x, y]) = this.H)
            return "Maus ist im Spiel – geht weiter, sobald du sie wegnimmst"
        if !this.Proven {
            ; Probe-Wurf: Maus ganz außerhalb, damit ein Klick an der echten Position sicher nichts trifft
            WinGetClientPos(&wx, &wy, &w, &ht, "ahk_id " this.H)
            if (x >= wx && x < wx + w && y >= wy && y < wy + ht)
                return "Probe-Wurf: bitte die Maus ganz aus dem Bereich des Spielfensters nehmen"
        }
        return ""
    }

    ; wartet ohne Zeitgrenze, bis wieder gearbeitet werden darf. "" = bereit, sonst Grund zum Anhalten
    static Wait() {
        E := this.E
        loop {
            if E.StopReq
                return ""
            b := ""
            try b := this.Blocked()
            catch
                b := "zu"
            if (b = "zu")
                return "Das Spielfenster wurde geschlossen."
            if (b = "") {
                WinGetClientPos(, , &w, &ht, "ahk_id " this.H)
                return (w != this.CW || ht != this.CH) ? "Das Spielfenster hat seine Größe geändert. Bitte neu kalibrieren (F8)." : ""
            }
            E.Status("⏸ " b)
            E.Pause(300)
        }
    }

    ; ------------------------------------------------------------------ Maus
    static Point(p) {
        return [p[1] - this.OX, p[2] - this.OY]
    }

    static Post(msg, w, l) {
        if (this.Var = 3)
            return DllCall("SendMessageTimeout", "ptr", this.H, "uint", msg, "ptr", w, "ptr", l, "uint", 2, "uint", 500, "uptr*", &r := 0)
        return DllCall("PostMessage", "ptr", this.H, "uint", msg, "ptr", w, "ptr", l)
    }

    static LP(x, y) {
        return ((y & 0xFFFF) << 16) | (x & 0xFFFF)
    }

    static Mv(x, y) {
        this.VX := x, this.VY := y
        DllCall("PostMessage", "ptr", this.H, "uint", 0x200, "ptr", this.Down ? 1 : 0, "ptr", this.LP(x, y))
    }

    ; n = wievielter Anlauf ohne Änderung: jeder probiert eine andere Klick-Art, die erfolgreiche bleibt
    static Attempt(n) {
        if (n = 0)
            this.VarBase += this.LastN
        this.LastN := n
        this.Var := Mod(this.VarBase + n, this.VarNames.Length)
    }

    static Button(p, btn, down) {
        E := this.E
        if (!down && !this.Down)
            return
        if down {
            waited := false
            while ((b := this.Blocked()) != "") {
                if (E.StopReq || b = "zu")
                    return
                E.Status("⏸ " b)
                E.Pause(200)
                waited := true
            }
            if E.StopReq
                return
            if waited {
                this.Mv(p[1] - 8, p[2] + 3)
                E.Pause(120)
                this.Mv(p[1], p[2])
                E.Pause(120)
            }
        }
        right := btn = "Right", lp := this.LP(p[1], p[2])
        if down {
            if (this.Var = 2) {
                for m in [[0x86, 1], [0x06, 1], [0x07, 0]]
                    this.Post(m[1], m[2], 0)
                this.Faked := true
                E.Pause(40)
            }
            if (this.Var >= 1) {
                this.Post(0x20, this.H, (0x200 << 16) | 1)
                this.Post(0x21, this.H, ((right ? 0x204 : 0x201) << 16) | 1)
            }
        }
        this.Down := down
        this.Post(right ? (down ? 0x204 : 0x205) : (down ? 0x201 : 0x202), down ? (right ? 2 : 1) : 0, lp)
    }

    ; Der Klick gilt erst als bewiesen, wenn mehrere Lesungen vorher und nachher durchweg verschieden sind
    static Worked(texts, prev) {
        if (this.Proven || texts.Length < 2 || prev.Length < 2)
            return
        for t in texts
            if this.E.SameAny(t, prev)
                return
        this.Proven := true
        IniWrite(1, this.E.IniPath, "Hintergrund", "Geprueft")
        IniWrite(this.Var, this.E.IniPath, "Hintergrund", "Klick")
    }

    static FailHint() {
        return this.Proven ? "" : "`n`nHintergrund-Modus: Kein Klick hat im Spiel nachweislich etwas ausgelöst.`n"
            . "Bitte im Spiel nachsehen, ob sich am Item etwas geändert hat. Wenn nicht, geht der Hintergrund-Modus hier nicht."
    }

    static End() {
        if !this.H
            return
        if this.Down {
            this.Down := false
            this.Post(0x202, 0, this.LP(this.VX, this.VY))
        }
        try this.Mv(2, 2)
        if this.Faked {
            this.Faked := false
            if (WinExist("A") != this.H)
                for m in [0x06, 0x08]
                    DllCall("PostMessage", "ptr", this.H, "uint", m, "ptr", 0, "ptr", 0)
        }
        this.H := 0
    }

    ; ------------------------------------------------------------------ Lesen
    static CaptureRect() {
        if !this.E.AutoArea()
            return ErwBg.BoxArea(this.H)       ; Lesebereich (Kasten) statt Ausschnitt um die Maus
        bw := Integer(this.E.Ini("Bereich", "AutoBreite", "1000")), bh := Integer(this.E.Ini("Bereich", "AutoHoehe", "800"))
        x1 := Max(0, this.VX - bw // 2), y1 := Max(0, this.VY - bh // 2)
        x2 := Min(this.CW, this.VX + bw // 2), y2 := Min(this.CH, this.VY + bh // 2)
        return [x1, y1, Max(40, x2 - x1), Max(40, y2 - y1)]
    }

    ; Während die echte Maus im Spiel ist, könnte ein fremder Tooltip zu sehen sein -> nichts lesen
    static Guard() {
        if (this.Blocked() != "")
            throw Error("gerade nicht lesbar")
    }

    static Grab(r) {
        this.Guard()
        return ErwBg.Grab(this.H, this.Kind, r)
    }

    static OcrRect(r, scale, gray, inv) {
        g := this.Grab(r)
        try {
            opts := {scale: scale}
            if gray
                opts.grayscale := 1
            if inv
                opts.invertcolors := 1
            lang := Trim(this.E.Ini("OCR", "Sprache"))
            if (lang != "")
                opts.lang := lang
            lib := this.E.OcrLib()
            res := lib.NormalizeCoordinates(lib.FromBitmap(g.bm, opts), 1, r[1], r[2])
            this.Guard()
            return res
        } finally ErwBg.Free(g)
    }

    static OcrBright(r, scale, mode) {
        g := this.Grab(r)
        try {
            res := this.E.OcrBrightBitmap(g.bm, r[3], r[4], scale, r[1], r[2], mode)
            this.Guard()
            return res
        } finally ErwBg.Free(g)
    }

    ; Debug-Modus: Ausschnitt des Fensterinhalts als PNG speichern
    static Shot(r, file) {
        g := this.Grab(r)
        try return this.E.SavePng(g.bm, file)
        finally ErwBg.Free(g)
    }
}
