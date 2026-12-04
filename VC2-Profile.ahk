VC2AimBindings() {
    return Map("An.Up", "1-37", "An.Down", "1-39",
        "An.Left", "1-38", "An.Right", "1-40")
}

VC2ProfileNeedsUpdate(path, sensitivity) {
    if !FileExist(path)
        throw Error("Profile not found: " path)
    for key, binding in VC2AimBindings() {
        current := IniRead(path, "ControlMapping", key, "")
        if !InStr("," current ",", "," binding ",") || RegExMatch(current, "(?:^|,)1-139:2-405[2-5](?:,|$)")
            return true
    }
    return Abs(Float(IniRead(path, "Control", "AnalogSensitivity", "1.1")) - sensitivity) > 0.00001
}

VC2UpdateProfile(path, sensitivity, backupPath) {
    ; Caller must wait until PPSSPP has exited and flushed its own settings.
    if !FileExist(backupPath)
        FileCopy(path, backupPath)
    toggle := IniRead(path, "ControlMapping", "Toggle mouse input", "")
    for key, binding in VC2AimBindings() {
        current := IniRead(path, "ControlMapping", key, "")
        ; Retire only our old native mouse bindings; preserve user inputs.
        kept := ""
        for entry in StrSplit(current, ",") {
            if entry != "" && !RegExMatch(entry, "^1-139:2-405[2-5]$")
                kept .= (kept = "" ? "" : ",") entry
        }
        current := kept
        if !InStr("," current ",", "," binding ",")
            current .= (current = "" ? "" : ",") binding
        IniWrite(current, path, "ControlMapping", key)
    }
    IniWrite(Format("{:.6f}", sensitivity), path, "Control", "AnalogSensitivity")
    if IniRead(path, "ControlMapping", "Toggle mouse input", "") != toggle
        throw Error("The custom mouse binding has changed.")
}

VC2ProfileProblem(path) {
    if !FileExist(path)
        return "Valkyria Chronicles II profile not found in PPSSPP."
    required := Map("An.Up","1-37","An.Down","1-39","An.Left","1-38","An.Right","1-40",
        "L","1-45","R","1-34","Triangle","1-46","Cross","1-54","Square","1-33",
        "Circle","1-62","Start","1-66","Select","1-50","Pause","1-111",
        "Up","1-137:2-4055","Down","1-137:2-4054","Left","1-137:2-4053","Right","1-137:2-4052")
    for name, binding in required {
        if !InStr("," IniRead(path,"ControlMapping",name,"") ",","," binding ",")
            return "The PPSSPP base binding “" name "” has changed. Controls are temporarily disabled."
    }
    for pair in [["An.Up","1-51"],["An.Down","1-47"],["An.Left","1-29"],["An.Right","1-32"],
        ["Up","1-19"],["Down","1-20"],["Left","1-21"],["Right","1-22"]] {
        if !InStr("," IniRead(path,"ControlMapping",pair[1],"") ",","," pair[2] ",")
            return "The PPSSPP base binding “" pair[1] "” has changed. Controls are temporarily disabled."
    }
    return VC2NativeToggle(path) = "" ? "No mouse toggle is assigned in the PPSSPP profile." : ""
}

VC2NativeToggle(path) {
    ; P stays the user's hotkey. Forward it to the existing emulator binding;
    ; never rewrite that binding, including an unsaved/older F10 assignment.
    entries := StrSplit(IniRead(path, "ControlMapping", "Toggle mouse input", ""), ",")
    for entry in entries {
        if entry = "1-44"
            return "sc019"
    }
    for entry in entries {
        if RegExMatch(entry, "^1-(\d+)$", &m) {
            code := Integer(m[1])
            if code >= 131 && code <= 142
                return "F" (code - 130)
            if code >= 29 && code <= 54
                return "vk" Format("{:02X}", 65 + code - 29)
        }
    }
    return ""
}
