; First-run setup is exercised only against isolated temporary profiles.
setupDirTest := A_Temp "\VC2-setup-tests-" DllCall("GetCurrentProcessId") "-" A_TickCount
DirCreate(setupDirTest)
try {
    setupGlobalTest := setupDirTest "\ppsspp.ini"
    setupControlsTest := setupDirTest "\controls.ini"
    setupGameTest := setupDirTest "\ULES01417_ppsspp.ini"
    setupOriginalTest := ("[Graphics]" Chr(10) "RenderingMode = 7" Chr(10) "[General]" Chr(10)
        "CurrentDirectory = C:\Игры\PSP" Chr(10) "[Control]" Chr(10) "AllowMappingCombos = False" Chr(10))
    FileAppend(setupOriginalTest,setupGlobalTest,"UTF-8-RAW")
    FileAppend("[ControlMapping]" Chr(10) "Cross = 1-52,2-1002,10-189" Chr(10)
        "Save State = 1-131" Chr(10),setupControlsTest,"UTF-8-RAW")
    setupControlsBeforeTest := FileRead(setupControlsTest,"UTF-8")
    setupResultTest := VC2InstallProfile(setupGlobalTest)
    Assert(VC2ProfileProblem(setupGameTest)="","fresh setup produces a complete usable per-game profile")
    Assert(FileRead(setupResultTest.GlobalBackup,"UTF-8")=setupOriginalTest,"setup backs up the exact original global configuration")
    setupGlobalAfterTest := FileRead(setupGlobalTest,"UTF-8")
    Assert(InStr(setupGlobalAfterTest,"C:\Игры\PSP") && InStr(setupGlobalAfterTest,"RenderingMode = 7"),"setup preserves Unicode paths and unrelated global settings")
    Assert(VC2IniSection(setupGlobalAfterTest,"Control")["AllowMappingCombos"]="True","setup enables the global combo flag required by native menu input")
    setupMappingsTest := VC2IniSection(FileRead(setupGameTest,"UTF-8"),"ControlMapping")
    Assert(setupMappingsTest["Cross"]="1-54,10-189","managed keyboard and mouse bindings are replaced while gamepad bindings survive")
    Assert(setupMappingsTest["Save State"]="1-131","unrelated emulator shortcuts are preserved")
    Assert(FileRead(setupControlsTest,"UTF-8")=setupControlsBeforeTest,"global controller mappings are never rewritten")
    FileAppend("[Graphics]" Chr(10) "DisplayCropTo16x9 = False" Chr(10),setupGameTest,"UTF-8-RAW")
    setupGameBeforeTest := FileRead(setupGameTest,"UTF-8")
    setupResultTest := VC2InstallProfile(setupGameTest)
    Assert(FileRead(setupResultTest.GameBackup,"UTF-8")=setupGameBeforeTest,"existing game settings receive their own backup")
    Assert(VC2IniSection(FileRead(setupGameTest,"UTF-8"),"Graphics")["DisplayCropTo16x9"]="False","setup keeps existing graphics preferences")
    setupConfiguredTest := FileRead(setupGameTest,"UTF-8")
    Sleep(1)
    VC2InstallProfile(setupGameTest)
    Assert(FileRead(setupGameTest,"UTF-8")=setupConfiguredTest,"repeating setup does not duplicate gamepad or keyboard mappings")
    setupRejectedTest := false
    try VC2SetupTarget(setupControlsTest)
    catch ValueError
        setupRejectedTest := true
    Assert(setupRejectedTest,"setup rejects unrelated INI files")
} finally {
    Loop Files setupDirTest "\*", "F"
        FileDelete(A_LoopFileFullPath)
    DirDelete(setupDirTest)
}
