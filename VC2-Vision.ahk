#Include %A_ScriptDir%\VC2-Patterns.ahk

; All coordinates are in the normalized 480x270 game viewport, not desktop pixels.
class VC2Vision {
    __New() {
        this.Patterns := VC2Patterns()
    }
    Luma(ptr, x, y) {
        c := NumGet(ptr + (y * 480 + x) * 4, "UInt")
        r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
        return (Max(r, g, b) + Min(r, g, b)) / 2
    }
    Match(ptr, pattern) {
        best := 0
        Loop 7 {
            dy := A_Index - 4
            Loop 7 {
                dx := A_Index - 4, white := 0, dark := 0, nw := 0, nd := 0
                for point in pattern.Points {
                    value := this.Luma(ptr, pattern.X + point[1] + dx, pattern.Y + point[2] + dy)
                    if point[3] {
                        nw += 1
                        white += value >= 118
                    } else {
                        nd += 1
                        dark += value <= 110
                    }
                }
                best := Max(best, (white / nw + dark / nd) / 2)
                if best >= 0.999
                    return best
            }
        }
        return best
    }
    HasHUD(ptr) {
        ; Only panel margins: no portrait, character name, HP number or weapon.
        points := [[476,209,30,68,89], [474,213,31,69,90], [476,217,30,68,89],
            [474,220,31,69,90], [375,224,20,31,39], [390,224,21,32,41],
            [375,237,20,32,40], [390,237,21,32,40], [445,237,20,31,40],
            [472,237,23,34,44], [375,246,22,33,41], [472,246,22,34,43]]
        best := 0
        Loop 5 {
            dy := A_Index - 3, headerHits := 0, bodyHits := 0
            for pointIndex, point in points {
                c := NumGet(ptr + ((point[2] + dy) * 480 + point[1]) * 4, "UInt")
                if Max(Abs(((c >> 16) & 255) - point[3]), Abs(((c >> 8) & 255) - point[4]), Abs((c & 255) - point[5])) <= 24 {
                    if pointIndex<=4
                        headerHits += 1
                    else
                        bodyHits += 1
                }
            }
            ; Require BOTH the blue name-panel edge and its dark lower body.
            ; Deployment menus share the dark colour, and their map grid can
            ; resemble AP ticks. The dark samples alone are not a battle HUD.
            best := Max(best, Min(headerHits/4,bodyHits/8))
        }
        return best
    }
    HasActionBar(ptr) {
        ; AP can be full, partly used or empty. Detect its long dark bottom
        ; border and fixed graduation marks, never the amount of orange fill.
        best := 0
        Loop 7 {
            dy := A_Index - 4
            Loop 7 {
                dx := A_Index - 4, edgeHits := 0, tickHits := 0
                Loop 16 {
                    x := 175 + (A_Index - 1) * 10 + dx
                    bottom := this.Luma(ptr, x, 247 + dy)
                    edgeHits += bottom < 110 && this.Luma(ptr, x, 243 + dy) > bottom + 28
                }
                Loop 7 {
                    x := 189 + (A_Index - 1) * 20 + dx
                    tickHits += this.Luma(ptr, x, 244 + dy) > this.Luma(ptr, x, 247 + dy) + 35
                }
                best := Max(best, Min(edgeHits / 16, tickHits / 7))
            }
        }
        return best
    }
    HasShotPanel(ptr) {
        ; Stable frame around the top-centre shot counter. Neither text nor
        ; the number of shots nor the reticle's size/shape participates.
        points := [[225,12,43,63,77],[254,12,43,63,77],
            [225,30,45,65,79],[254,30,43,63,77],
            [225,38,45,65,79],[254,38,42,61,75],
            [229,23,40,60,74],[251,23,42,62,76],
            [229,40,40,59,73],[251,40,38,56,69],
            [227,26,15,26,35],[251,26,14,25,35],
            [227,38,15,26,35],[251,38,14,25,35],
            [240,24,20,32,41],[240,41,20,29,38]]
        best := 0
        Loop 7 {
            dy := A_Index-4
            Loop 7 {
                dx := A_Index-4, hits := 0
                for point in points {
                    color := NumGet(ptr+((point[2]+dy)*480+point[1]+dx)*4,"UInt")
                    hits += Max(Abs(((color>>16)&255)-point[3]),
                        Abs(((color>>8)&255)-point[4]),Abs((color&255)-point[5]))<=18
                }
                best := Max(best,hits/points.Length)
            }
        }
        return best
    }
    Classify(ptr) {
        low := 255, high := 0, visible := 0
        Loop 8 {
            y := 20 + (A_Index - 1) * 30
            Loop 12 {
                value := this.Luma(ptr, 20 + (A_Index - 1) * 40, y)
                low := Min(low, value), high := Max(high, value)
                visible += value > 18
            }
        }
        ; Black/blank frames and capture failures are not evidence for a menu.
        if visible < 12 || high - low < 18
            return "unknown"
        aim := this.Match(ptr, this.Patterns["aim_label"])
        cameraScore := this.Match(ptr, this.Patterns["camera_label"])
        if aim >= 0.91 && aim - cameraScore >= 0.055
            return "aim"
        if cameraScore >= 0.93 && cameraScore - aim >= 0.04
            return "camera"
        minimap := this.Match(ptr, this.Patterns["minimap"])
        hud := this.HasHUD(ptr), ap := this.HasActionBar(ptr)
        if (minimap >= 0.89 && hud >= 0.65) || (ap >= 0.81 && hud >= 0.65) || (ap >= 0.81 && minimap >= 0.89)
            return "camera"
        if hud>=0.65 && this.HasShotPanel(ptr)>=0.875
            return "aim"
        ; A missing action prompt alone never turns a visible battle HUD into
        ; a menu. The policy uses the last battle mode and a recorded shot.
        if hud >= 0.65
            return "battle"
        ; A partly faded HUD is a transition, not an absent reticle.
        if aim >= 0.85 || cameraScore >= 0.87
            return "unknown"
        return "menu"
    }
}

; Read only the foreground game's visible viewport. No screenshot files are saved.
class VC2Screen {
    __New(aspect := 16 / 9) {
        this.Aspect := aspect
        this.DC := 0, this.Bitmap := 0, this.Old := 0, this.Ptr := 0
        info := Buffer(40, 0)
        NumPut("UInt", 40, "Int", 480, "Int", -270, "UShort", 1, "UShort", 32, info)
        this.DC := DllCall("gdi32\CreateCompatibleDC", "Ptr", 0, "Ptr")
        pixels := 0
        this.Bitmap := DllCall("gdi32\CreateDIBSection", "Ptr", this.DC, "Ptr", info, "UInt", 0,
            "Ptr*", &pixels, "Ptr", 0, "UInt", 0, "Ptr")
        if !this.DC || !this.Bitmap
            throw Error("Could not initialize PPSSPP screen capture.")
        this.Ptr := pixels
        this.Old := DllCall("gdi32\SelectObject", "Ptr", this.DC, "Ptr", this.Bitmap, "Ptr")
        DllCall("gdi32\SetStretchBltMode", "Ptr", this.DC, "Int", 4)
    }
    Capture(hwnd) {
        if !hwnd || !WinActive("ahk_id " hwnd) || WinGetMinMax("ahk_id " hwnd) = -1
            return false
        WinGetClientPos(&x, &y, &w, &h, "ahk_id " hwnd)
        if w < 320 || h < 180
            return false
        if w / h > this.Aspect {
            viewW := Round(h * this.Aspect), viewH := h
        } else {
            viewW := w, viewH := Round(w / this.Aspect)
        }
        x += Floor((w - viewW) / 2), y += Floor((h - viewH) / 2)
        source := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
        if !source
            return false
        try {
            ok := DllCall("gdi32\StretchBlt", "Ptr", this.DC, "Int", 0, "Int", 0,
                "Int", 480, "Int", 270, "Ptr", source, "Int", x, "Int", y,
                "Int", viewW, "Int", viewH, "UInt", 0x00CC0020)
            DllCall("gdi32\GdiFlush")
        } finally {
            DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", source)
        }
        return ok && WinActive("ahk_id " hwnd)
    }
    __Delete() {
        if this.Old && this.DC
            DllCall("gdi32\SelectObject", "Ptr", this.DC, "Ptr", this.Old)
        if this.Bitmap
            DllCall("gdi32\DeleteObject", "Ptr", this.Bitmap)
        if this.DC
            DllCall("gdi32\DeleteDC", "Ptr", this.DC)
    }
}

; Pure state machine, shared with the offline tests. No keys or screenshots here.
class VC2ModePolicy {
    __New(enterWait := 3500) {
        this.Mode := "menu", this.Blocked := true, this.Manual := false
        this.EnterWait := enterWait, this.CameraNotBefore := 0, this.Generation := 0
        this.Candidate := "", this.Count := 0, this.Since := 0, this.LastValid := 0
        this.ShotAt := -1, this.LastBattleMode := "", this.EnteringAim := false
    }
    Request(now, entering := true) {
        this.Generation += 1, this.Manual := false, this.Blocked := true
        this.CameraNotBefore := now + (entering ? this.EnterWait : 250)
        this.Candidate := "", this.Count := 0
        this.ShotAt := -1
        this.EnteringAim := entering
    }
    Fire(now) {
        wasAiming := this.Mode = "aim"
        this.Request(now, false)
        if wasAiming {
            this.ShotAt := now
            this.CameraNotBefore := now + 600
        }
    }
    LoseFocus() {
        this.Generation += 1, this.Blocked := true
        this.Candidate := "", this.Count := 0
    }
    Observe(mode, now) {
        if this.Manual
            return
        ; Shot animations can temporarily hide the entire HUD. They must not
        ; erase the remembered shot as if the user had opened a menu.
        if mode = "menu" && this.ShotAt >= 0 && now - this.ShotAt < this.EnterWait {
            this.Blocked := true
            this.Candidate := "", this.Count := 0
            return
        }
        if mode = "battle" {
            if this.ShotAt >= 0 {
                ; No clock-only fallback: a visible battle HUD is mandatory.
                ; Let the shot animation settle before restoring the camera.
                if now - this.ShotAt < this.EnterWait
                    mode := "unknown"
                else
                    mode := "camera"
            } else if this.EnteringAim {
                ; Requested aiming + battle HUD + absent AP/minimap is a
                ; class-independent fallback when no action label exists.
                mode := now>=this.CameraNotBefore ? "aim" : "unknown"
            } else {
                mode := this.LastBattleMode != "" ? this.LastBattleMode : "unknown"
            }
        }
        if mode = "unknown" {
            this.Candidate := "", this.Count := 0
            if now - this.LastValid >= 500
                this.Blocked := true
            return
        }
        this.LastValid := now
        if mode != this.Candidate {
            this.Candidate := mode, this.Count := 1, this.Since := now
        } else {
            this.Count += 1
        }
        delay := mode = "menu" ? 650 : (mode = "aim" ? 150 : 300)
        if this.Count < 2 || now - this.Since < delay
            return
        if this.ShotAt >= 0 && now - this.ShotAt < 600
            return
        if mode != "aim" && now < this.CameraNotBefore
            return
        this.Mode := mode, this.Blocked := false
        this.EnteringAim := false
        if mode = "menu" {
            this.LastBattleMode := "", this.ShotAt := -1
        } else {
            this.LastBattleMode := mode
            if mode = "camera"
                this.ShotAt := -1
        }
    }
    SetManual(mode) {
        this.Generation += 1, this.Mode := mode, this.Manual := true, this.Blocked := false
        this.LastBattleMode := mode = "menu" ? "" : mode
        this.ShotAt := -1
        this.EnteringAim := false
    }
    Gate() {
        if this.Blocked
            return ""
        return this.Mode = "camera" ? "F6" : (this.Mode = "aim" ? "F9" : "F7")
    }
}
