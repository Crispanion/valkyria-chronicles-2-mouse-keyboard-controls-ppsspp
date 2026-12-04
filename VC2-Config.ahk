VC2Actions() {
    return [
        {Id:"Forward", Label:"Move forward", Output:"sc011", Keys:["W", ""]},
        {Id:"Back", Label:"Move backward", Output:"sc01F", Keys:["S", ""]},
        {Id:"Left", Label:"Move left", Output:"sc01E", Keys:["A", ""]},
        {Id:"Right", Label:"Move right", Output:"sc020", Keys:["D", ""]},
        {Id:"Aim", Label:"Aim / switch weapon", Output:"sc012", Keys:["RMB", "E"]},
        {Id:"Fire", Label:"Fire / confirm / camera down", Output:"sc02C", Keys:["LMB", "Z"]},
        {Id:"Cancel", Label:"Cover / cancel / leave aim", Output:"Space", Keys:["Space", "X"]},
        {Id:"EndTurn", Label:"End action", Output:"Enter", Keys:["Enter", ""]},
        {Id:"GameMenu", Label:"Game menu", Output:"sc02F", Keys:["V", ""]},
        {Id:"CameraLeft", Label:"Camera left / L", Output:"sc010", Keys:["Q", ""]},
        {Id:"CameraRight", Label:"Camera right / R", Output:"sc021", Keys:["F", ""]},
        {Id:"CameraUp", Label:"Camera up / Triangle", Output:"sc013", Keys:["R", ""]},
        {Id:"FineUp", Label:"D-pad up", Output:"Up", Keys:["Up", ""]},
        {Id:"FineDown", Label:"D-pad down", Output:"Down", Keys:["Down", ""]},
        {Id:"FineLeft", Label:"D-pad left", Output:"Left", Keys:["Left", ""]},
        {Id:"FineRight", Label:"D-pad right", Output:"Right", Keys:["Right", ""]},
        {Id:"Pause", Label:"Pause PPSSPP", Output:"Escape", Keys:["Esc", ""]},
        {Id:"ToggleMouse", Label:"Toggle mouse control", Output:"", Keys:["P", ""]},
        {Id:"Manual", Label:"Cycle mode manually", Output:"", Keys:["C", ""]},
        {Id:"Auto", Label:"Return to automatic mode", Output:"", Keys:["Shift+C", ""]},
        {Id:"Settings", Label:"Open settings", Output:"", Keys:["F2", ""]}]
}

VC2DefaultSettings() {
    result := {Camera:100, Aim:25, Bindings:Map()}
    for action in VC2Actions()
        result.Bindings[action.Id] := action.Keys.Clone()
    return result
}

VC2ReadSettings(path) {
    result := VC2DefaultSettings()
    ; One-time migration: the old gain=5 had a fixed minimum impulse and was
    ; too sensitive. The new scale controls distance, starting at 25% for aim.
    if IniRead(path,"Settings","Version","1") != "2"
        return result
    result.Camera := Integer(IniRead(path,"Mouse","Camera","100"))
    result.Aim := Integer(IniRead(path,"Mouse","Aim","25"))
    for action in VC2Actions() {
        Loop 2
            result.Bindings[action.Id][A_Index] := IniRead(path,"Bindings",action.Id "." A_Index,action.Keys[A_Index])
    }
    VC2ValidateSettings(result)
    return result
}

VC2ParseKey(value) {
    value := Trim(value)
    if value = "" || value = "—" || value = "(нет)" || StrLower(value) = "unassigned"
        return {Key:"", Physical:""}
    names := Map("лкм","LButton", "пкм","RButton", "скм","MButton", "мышь 4","XButton1", "мышь 5","XButton2",
        "пробел","Space", "вверх","Up", "вниз","Down", "влево","Left", "вправо","Right", "esc","Escape", "lmb","LButton", "rmb","RButton", "mmb","MButton",
        "mouse 4","XButton1", "mouse 5","XButton2")
    parts := StrSplit(value,"+"), mods := Map()
    Loop parts.Length - 1 {
        part := StrLower(Trim(parts[A_Index]))
        if part = "control"
            part := "ctrl"
        if part != "ctrl" && part != "alt" && part != "shift"
            throw ValueError("Unknown shortcut: " value)
        mods[part] := true
    }
    name := Trim(parts[parts.Length])
    if names.Has(StrLower(name))
        name := names[StrLower(name)]
    if RegExMatch(name,"i)^(LButton|RButton|MButton|XButton[12])$") {
        for button in ["LButton","RButton","MButton","XButton1","XButton2"] {
            if StrLower(name) = StrLower(button)
                name := button
        }
        base := name
    } else {
        ; Reject raw AHK syntax, wheels (no release event), and modifier-only
        ; bindings. Physical scan codes keep letter keys layout-independent.
        if !RegExMatch(name,"i)^([A-Z0-9]|F([1-9]|1[0-2])|Space|Enter|Escape|Tab|Backspace|Delete|Insert|Home|End|PgUp|PgDn|Up|Down|Left|Right|Numpad[0-9])$")
            throw ValueError("Unknown key: " value)
        scan := GetKeySC(name)
        if !scan
            throw ValueError("This key is unavailable: " value)
        base := "sc" Format("{:03X}",scan)
    }
    prefix := (mods.Has("ctrl") ? "^" : "") (mods.Has("alt") ? "!" : "") (mods.Has("shift") ? "+" : "")
    return {Key:prefix base, Physical:base}
}

VC2ValidateSettings(settings) {
    if settings.Camera < 5 || settings.Camera > 300 || settings.Aim < 5 || settings.Aim > 300
        throw ValueError("Sensitivity must be between 5 and 300%.")
    used := Map()
    for action in VC2Actions() {
        for value in settings.Bindings[action.Id] {
            parsed := VC2ParseKey(value)
            if parsed.Key = ""
                continue
            if used.Has(parsed.Key)
                throw ValueError("Shortcut “" value "” is assigned twice: " used[parsed.Key] " and " action.Label ".")
            used[parsed.Key] := action.Label
        }
    }
}

VC2SaveSettings(path, settings) {
    VC2ValidateSettings(settings)
    tempPath := path ".tmp"
    try {
        ; Write UTF-16 for the Windows INI API. A legacy ASCII/ANSI file would
        ; otherwise store Russian key labels in a locale-dependent codepage.
        content := FileExist(path) ? FileRead(path,"CP0") : ""
        stream := FileOpen(tempPath,"w","UTF-16")
        stream.Write(content)
        stream.Close()
        IniWrite("2",tempPath,"Settings","Version")
        IniWrite(settings.Camera,tempPath,"Mouse","Camera")
        IniWrite(settings.Aim,tempPath,"Mouse","Aim")
        for action in VC2Actions() {
            Loop 2
                IniWrite(Trim(settings.Bindings[action.Id][A_Index]),tempPath,"Bindings",action.Id "." A_Index)
        }
        FileMove(tempPath,path,true)
    } finally {
        if FileExist(tempPath)
            FileDelete(tempPath)
    }
}

VC2DisplayKey(value) {
    ; Translate labels for display without rewriting the existing INI file.
    names := Map("лкм","LMB", "lbutton","LMB", "пкм","RMB", "rbutton","RMB",
        "скм","MMB", "mbutton","MMB", "мышь 4","Mouse 4", "xbutton1","Mouse 4",
        "мышь 5","Mouse 5", "xbutton2","Mouse 5", "пробел","Space", "вверх","Up",
        "вниз","Down", "влево","Left", "вправо","Right", "escape","Esc")
    if Trim(value) = "" || Trim(value) = "—" || Trim(value) = "(нет)" || StrLower(Trim(value)) = "unassigned"
        return ""
    parts := StrSplit(Trim(value),"+")
    last := parts.Length
    if names.Has(StrLower(parts[last]))
        parts[last] := names[StrLower(parts[last])]
    result := ""
    for part in parts
        result .= (A_Index=1 ? "" : "+") part
    return result
}

#Include %A_ScriptDir%\VC2-UI.ahk
