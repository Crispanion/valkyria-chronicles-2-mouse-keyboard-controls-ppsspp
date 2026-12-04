; PPSSPP's native query distinguishes its pause UI from a running PSP game.
; Windows/MainWindow.cpp, v1.20.4: WM_USER_GET_EMULATION_STATE.
; No screenshots, injected code or debugger/network service are needed here.
VC2EmulationState(hwnd) {
    if !hwnd || !DllCall("user32\IsWindow","Ptr",hwnd)
        return -1
    windowThreadId := DllCall("user32\GetWindowThreadProcessId","Ptr",hwnd,"Ptr",0,"UInt")
    info := Buffer(24+6*A_PtrSize,0)
    NumPut("UInt",info.Size,info)
    if !DllCall("user32\GetGUIThreadInfo","UInt",windowThreadId,"Ptr",info)
        return -1
    ; Native menu bar, system menu, or moving/resizing the window.
    if NumGet(info,4,"UInt") & 0x1E
        return 0
    result := 0
    if !DllCall("user32\SendMessageTimeoutW","Ptr",hwnd,"UInt",0xB119,
        "UPtr",0,"Ptr",0,"UInt",0x22,"UInt",35,"UPtr*",&result,"Ptr")
        return -1
    return result=1 ? 1 : (result=0 ? 0 : -1)
}

VC2RefreshCursor(hwnd) {
    ; Ask PPSSPP to run its own normal cursor timer now. It owns ShowCursor
    ; and ClipCursor and already releases both in its menus / on focus loss.
    if hwnd && WinActive("ahk_id " hwnd)
        DllCall("user32\PostMessageW","Ptr",hwnd,"UInt",0x113,"UPtr",1,"Ptr",0)
}

; Desired mouse control is independent of UseMouse saved on disk and of
; cursor visibility (fullscreen can hide a cursor even with UseMouse off).
class VC2EmulatorSession {
    __New() {
        this.Desired := true, this.AwaitPauseUntil := 0
        this.Suspend()
    }
    Suspend() {
        this.Running := false, this.CaptureReady := false
        this.Pending := -1, this.SentAt := 0, this.Failed := false
    }
    Pause(now) {
        this.Suspend()
        ; Block the old game frame immediately, before Esc reaches PPSSPP.
        ; If Esc is ignored, a fresh positive query may resume after 1 sec.
        this.AwaitPauseUntil := now+1000
    }
    Toggle() {
        this.Desired := !this.Desired
        this.CaptureReady := false
        if this.Failed
            this.Pending := -1, this.Failed := false
        ; An in-flight native toggle must be acknowledged before reversing it.
    }
    Observe(state,nativeMouse,now) {
        if this.AwaitPauseUntil {
            if state=0 || now>=this.AwaitPauseUntil
                this.AwaitPauseUntil := 0
            else
                state := 0
        }
        if state!=1 {
            this.Suspend()
            return ""
        }
        this.Running := true, this.CaptureReady := false
        if nativeMouse!=0 && nativeMouse!=1
            return ""
        if this.Pending!=-1 {
            if nativeMouse=this.Pending
                this.Pending := -1, this.Failed := false
            else {
                if now-this.SentAt>=2000
                    this.Failed := true
                return ""
            }
        }
        if nativeMouse=this.Desired {
            this.CaptureReady := this.Desired
            return ""
        }
        if this.Failed
            return ""
        this.Pending := Integer(this.Desired), this.SentAt := now
        return "toggle"
    }
}
