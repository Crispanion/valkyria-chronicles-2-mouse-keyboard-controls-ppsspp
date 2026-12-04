; Explicit first-run setup only. Normal startup never changes PPSSPP files.
; PPSSPP uses UTF-8 INI files; Windows IniWrite's UTF-16 output is unsuitable.
VC2IniSection(content,section) {
    result := Map(), active := false
    for line in StrSplit(content,Chr(10),Chr(13)) {
        if RegExMatch(line,"^\s*\[([^]]+)\]",&heading) {
            active := StrLower(heading[1])=StrLower(section)
            continue
        }
        if active && RegExMatch(line,"^\s*([^=;#]+?)\s*=\s*(.*)$",&entry)
            result[Trim(entry[1])] := entry[2]
    }
    return result
}

VC2MergeIni(content,section,values) {
    pending := values.Clone(), lookup := Map(), output := "", active := false, found := false
    for key in values
        lookup[StrLower(key)] := key
    for line in StrSplit(RTrim(content,Chr(13) Chr(10)),Chr(10),Chr(13)) {
        if RegExMatch(line,"^\s*\[([^]]+)\]",&heading) {
            if active {
                for key, value in pending
                    output .= key " = " value Chr(13) Chr(10)
                pending.Clear()
            }
            active := StrLower(heading[1])=StrLower(section)
            found := found || active
        } else if active && RegExMatch(line,"^\s*([^=;#]+?)\s*=",&entry) && lookup.Has(StrLower(Trim(entry[1]))) {
            key := lookup[StrLower(Trim(entry[1]))]
            if !pending.Has(key)
                continue
            line := key " = " pending[key]
            pending.Delete(key)
        }
        if line!="" || output!=""
            output .= line Chr(13) Chr(10)
    }
    if !found
        output .= "[" section "]" Chr(13) Chr(10)
    for key, value in pending
        output .= key " = " value Chr(13) Chr(10)
    return output
}

VC2SetupTarget(selected) {
    SplitPath(selected,&name,&directory)
    if StrLower(name)!="ppsspp.ini" && StrLower(name)!="ules01417_ppsspp.ini"
        throw ValueError("Select ppsspp.ini or ULES01417_ppsspp.ini in PPSSPP's PSP\SYSTEM folder.")
    if !FileExist(directory "\ppsspp.ini")
        throw ValueError("ppsspp.ini was not found in the selected folder. Start PPSSPP once, then close it.")
    return directory "\ULES01417_ppsspp.ini"
}

VC2SetupMappings() {
    return Map("An.Up","1-51,1-37","An.Down","1-47,1-39","An.Left","1-29,1-38","An.Right","1-32,1-40",
        "L","1-45","R","1-34","Triangle","1-46","Cross","1-54","Square","1-33",
        "Circle","1-62","Start","1-66","Select","1-50","Pause","1-111",
        "Up","1-19,1-137:2-4055","Down","1-20,1-137:2-4054",
        "Left","1-21,1-137:2-4053","Right","1-22,1-137:2-4052","Toggle mouse input","1-140")
}

VC2InstallProfile(selected) {
    if ProcessExist("PPSSPPWindows64.exe") || ProcessExist("PPSSPPWindows.exe")
        throw Error("Close PPSSPP before setting up its controls.")
    profile := VC2SetupTarget(selected)
    SplitPath(profile,,&directory)
    globalPath := directory "\ppsspp.ini", controlsPath := directory "\controls.ini"
    globalOriginal := FileRead(globalPath,"UTF-8")
    existed := !!FileExist(profile)
    original := existed ? FileRead(profile,"UTF-8") : ""
    mappings := VC2IniSection(FileExist(controlsPath) ? FileRead(controlsPath,"UTF-8") : "","ControlMapping")
    for key, value in VC2IniSection(original,"ControlMapping")
        mappings[key] := value
    for key, required in VC2SetupMappings() {
        ; Replace keyboard/mouse inputs for managed actions, retaining gamepads.
        kept := required
        for entry in StrSplit(mappings.Has(key) ? mappings[key] : "",",") {
            entry := Trim(entry)
            if entry!="" && entry!="0" && !RegExMatch(entry,"(^|:)[12]-")
                kept .= "," entry
        }
        mappings[key] := kept
    }
    updated := VC2MergeIni(original,"ControlMapping",mappings)
    updated := VC2MergeIni(updated,"Control",Map("UseMouse","True","ConfineMap","True",
        "MouseSensitivity","0.100000","MouseSmoothing","0.500000","AnalogSensitivity","1.100000"))
    globalUpdated := VC2MergeIni(globalOriginal,"Control",Map("AllowMappingCombos","True","StrictComboOrder","False"))
    stamp := ".vc2-backup-" FormatTime(,"yyyyMMdd-HHmmss") "-" A_TickCount
    gameBackup := existed ? profile stamp : "", globalBackup := globalPath stamp
    gameTemp := profile ".vc2-tmp-" DllCall("GetCurrentProcessId"), globalTemp := globalPath ".vc2-tmp-" DllCall("GetCurrentProcessId")
    wroteGlobal := false, wroteGame := false
    try {
        FileAppend(updated,gameTemp,"UTF-8-RAW")
        FileAppend(globalUpdated,globalTemp,"UTF-8-RAW")
        if VC2ProfileProblem(gameTemp)!=""
            throw Error("The prepared PPSSPP mappings did not pass validation.")
        if ProcessExist("PPSSPPWindows64.exe") || ProcessExist("PPSSPPWindows.exe")
            throw Error("PPSSPP was opened during setup. Close it and try again.")
        if FileRead(globalPath,"UTF-8")!=globalOriginal || (existed && FileRead(profile,"UTF-8")!=original) || (!existed && FileExist(profile))
            throw Error("PPSSPP settings changed during setup. Please try again.")
        FileCopy(globalPath,globalBackup)
        if existed
            FileCopy(profile,gameBackup)
        FileMove(globalTemp,globalPath,true), wroteGlobal := true
        FileMove(gameTemp,profile,true), wroteGame := true
        return {Profile:profile,GameBackup:gameBackup,GlobalBackup:globalBackup}
    } catch as err {
        if wroteGlobal
            FileCopy(globalBackup,globalPath,true)
        if wroteGame && existed
            FileCopy(gameBackup,profile,true)
        else if wroteGame
            FileDelete(profile)
        throw err
    } finally {
        for path in [gameTemp,globalTemp] {
            if FileExist(path)
                FileDelete(path)
        }
    }
}
