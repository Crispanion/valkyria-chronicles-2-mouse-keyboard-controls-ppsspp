; The installed PPSSPP 1.20.4 exposes its left stick as two adjacent bytes in
; ctrlCurrent (Core/HLE/sceCtrl.cpp). This adapter changes ONLY those bytes.
; No game RAM, code patches, injected threads, drivers, or network listeners.
; The executable hash and two independent controller-code signatures must
; match before opening the two-byte output. Unknown builds fail closed.
class VC2AnalogStick {
    static ExeHash := "27D3EDBB06DC623DAB60877D3E3A975AEF4034C7D4FAC464E92FD4998864D2EC"
    static StickRVA := 0x12189C8
    static MouseControlRVA := 0x1216776
    static OfficialExeHash := "775A0DED7D0C0602F46C3AEED659228D629E98ED77D9E2BD3818C44EB30DE85A"
    static OfficialStickRVA := 0x121E9B8
    static OfficialMouseControlRVA := 0x121C776
    static Layout(hash) {
        switch StrUpper(hash) {
            case this.ExeHash:
                return {Size:0x18E5000,Stick:this.StickRVA,Mouse:this.MouseControlRVA,
                    Peek:0x414378,PeekBytes:"F30F100D74C8A1004C8D053946E000410FB6447008",
                    SetX:0x4145FA,SetXBytes:"488D15C743E000488D0D9892D900881C7A",
                    MouseBytes:"803D599D130100",ConfineBytes:"803DFE9C130100"}
            case this.OfficialExeHash:
                return {Size:0x18EC000,Stick:this.OfficialStickRVA,Mouse:this.OfficialMouseControlRVA,
                    Peek:0x4147E8,PeekBytes:"F30F100DE401A2004C8D05B9A1E000410FB6447008",
                    SetX:0x414A6A,SetXBytes:"488D15479FE000488D0D28EED900881C7A",
                    MouseBytes:"803D59FD130100",ConfineBytes:"803DFEFC130100"}
        }
        return 0
    }
    __New() {
        this.Handle := 0, this.Pid := 0, this.Address := 0, this.ModuleBase := 0, this.MouseAddress := 0
        this.Owned := false, this.LastTry := -2000, this.Error := ""
        this.Pair := Buffer(2,128)
    }
    Read(address,length) {
        data := Buffer(length,0), got := 0
        if !DllCall("kernel32\ReadProcessMemory","Ptr",this.Handle,"Ptr",address,
            "Ptr",data,"UPtr",length,"UPtr*",&got) || got != length
            throw Error("Could not read the PPSSPP controller state.")
        return data
    }
    Alive() {
        if !this.Handle
            return false
        code := 0
        return DllCall("kernel32\GetExitCodeProcess","Ptr",this.Handle,"UInt*",&code) && code=259
    }
    Attach(pid) {
        if this.Pid=pid && this.Alive()
            return true
        this.Close()
        if !pid || A_TickCount-this.LastTry<2000
            return false
        this.LastTry := A_TickCount
        try {
            if A_PtrSize != 8
                throw Error("Smooth aiming requires 64-bit AutoHotkey.")
            snapshot := DllCall("kernel32\CreateToolhelp32Snapshot","UInt",0x18,"UInt",pid,"Ptr")
            if snapshot=-1
                throw Error("Could not find the PPSSPP module.")
            try {
                module := Buffer(1080,0)
                NumPut("UInt",module.Size,module)
                if !DllCall("kernel32\Module32FirstW","Ptr",snapshot,"Ptr",module)
                    throw Error("Could not read the PPSSPP module.")
                moduleBase := NumGet(module,24,"Ptr"), moduleSize := NumGet(module,32,"UInt")
                path := StrGet(module.Ptr+560,260,"UTF-16")
                name := StrGet(module.Ptr+48,256,"UTF-16")
            } finally {
                DllCall("kernel32\CloseHandle","Ptr",snapshot)
            }
            layout := VC2AnalogStick.Layout(VC2SHA256(path))
            if StrLower(name)!="ppssppwindows64.exe" || !IsObject(layout) || moduleSize!=layout.Size
                throw Error("This PPSSPP build is not supported for smooth aiming. The verified build is 1.20.4.")
            ; Query + read + write + VM operation only, never PROCESS_ALL_ACCESS.
            this.Handle := DllCall("kernel32\OpenProcess","UInt",0x438,"Int",false,"UInt",pid,"Ptr")
            if !this.Handle
                throw Error("Cannot access the PPSSPP controller. Run both apps with the same permissions.")
            peek := this.Read(moduleBase+layout.Peek,21)
            setX := this.Read(moduleBase+layout.SetX,17)
            if VC2Hex(peek)!=layout.PeekBytes || VC2Hex(setX)!=layout.SetXBytes
                throw Error("The controller in this PPSSPP build differs from the verified version.")
            ; CorrectCursor reads bMouseControl and the adjacent bMouseConfine.
            ; These settings are READ ONLY; changes use the native hotkey.
            if VC2Hex(this.Read(moduleBase+0xDCA16,7))!=layout.MouseBytes
                || VC2Hex(this.Read(moduleBase+0xDCA72,7))!=layout.ConfineBytes
                throw Error("Mouse capture in this PPSSPP build differs from the verified version.")
            this.Address := moduleBase+layout.Stick
            this.MouseAddress := moduleBase+layout.Mouse
            this.ModuleBase := moduleBase
            this.Read(this.Address,2)
            this.Pid := pid, this.Error := ""
            return true
        } catch as failure {
            this.Error := failure.Message
            this.Close()
            return false
        }
    }
    MouseControl(pid) {
        if !this.Attach(pid)
            return -1
        try {
            value := NumGet(this.Read(this.MouseAddress,1),0,"UChar")
            if value=0 || value=1
                return value
        } catch as failure {
            this.Error := failure.Message
            this.Close()
        }
        return -1
    }
    WritePair(x,y) {
        if !this.Alive()
            return false
        ; Mouse coordinates: positive Y points down, matching the PSP byte.
        NumPut("UChar",VC2StickByte(x),"UChar",VC2StickByte(y),this.Pair)
        written := 0
        if !DllCall("kernel32\WriteProcessMemory","Ptr",this.Handle,"Ptr",this.Address,
            "Ptr",this.Pair,"UPtr",2,"UPtr*",&written) || written!=2 {
            this.Error := "Could not send aiming input to PPSSPP."
            return false
        }
        this.Error := ""
        return true
    }
    Send(pid,x,y) {
        if !this.Attach(pid)
            return false
        ; Attaching/hashing may outlast a focus change. Never send new motion
        ; to a background game (Release is intentionally still allowed).
        foreground := WinActive("ULES01417 ahk_exe PPSSPPWindows64.exe")
        if !foreground || WinGetPID("ahk_id " foreground)!=pid
            return false
        ok := this.WritePair(x,y)
        this.Owned := this.Owned || ok
        return ok
    }
    Release(x:=0,y:=0) {
        if this.Owned
            this.WritePair(x,y)
        this.Owned := false
    }
    Close() {
        this.Release()
        if this.Handle
            DllCall("kernel32\CloseHandle","Ptr",this.Handle)
        this.Handle := 0, this.Pid := 0, this.Address := 0, this.ModuleBase := 0, this.MouseAddress := 0
    }
}

VC2StickByte(value) {
    value := Max(-1,Min(1,value))
    return Max(0,Min(255,128+Round(value*(value<0 ? 128 : 127))))
}

VC2Hex(data) {
    hex := ""
    Loop data.Size
        hex .= Format("{:02X}",NumGet(data,A_Index-1,"UChar"))
    return hex
}

VC2SHA256(path) {
    provider := 0, hash := 0
    try {
        if !DllCall("advapi32\CryptAcquireContextW","Ptr*",&provider,"Ptr",0,"Ptr",0,"UInt",24,"UInt",0xF0000000)
            throw OSError()
        if !DllCall("advapi32\CryptCreateHash","Ptr",provider,"UInt",0x800C,"Ptr",0,"UInt",0,"Ptr*",&hash)
            throw OSError()
        hashFile := FileOpen(path,"r"), chunk := Buffer(1024*1024,0)
        try {
            while count := hashFile.RawRead(chunk,chunk.Size) {
                if !DllCall("advapi32\CryptHashData","Ptr",hash,"Ptr",chunk,"UInt",count,"UInt",0)
                    throw OSError()
            }
        } finally {
            hashFile.Close()
        }
        digest := Buffer(32,0), size := 32
        if !DllCall("advapi32\CryptGetHashParam","Ptr",hash,"UInt",2,"Ptr",digest,"UInt*",&size,"UInt",0)
            throw OSError()
        return VC2Hex(digest)
    } finally {
        if hash
            DllCall("advapi32\CryptDestroyHash","Ptr",hash)
        if provider
            DllCall("advapi32\CryptReleaseContext","Ptr",provider,"UInt",0)
    }
}

; True variable stick deflection. Camera pulse timing is deliberately separate.
class VC2SmoothAim {
    __New(percent:=100) {
        this.Scale := percent/100*1.5
        this.Tau := 24.0
        this.Reset()
    }
    Reset() {
        this.X := 0.0, this.Y := 0.0, this.Last := -1, this.LastInput := -1
    }
    Advance(now) {
        if this.Last>=0 {
            decay := Exp(-Max(0,now-this.Last)/this.Tau)
            this.X *= decay, this.Y *= decay
            if now-this.LastInput>=160
                this.X := 0, this.Y := 0
        }
        this.Last := now
    }
    Add(dx,dy,now) {
        this.Advance(now)
        if dx || dy
            this.LastInput := now
        ; Opposite movement cancels the previous smoothing tail immediately.
        if dx*this.X<0
            this.X := 0
        if dy*this.Y<0
            this.Y := 0
        this.X := Max(-1,Min(1,this.X+dx*this.Scale/this.Tau))
        this.Y := Max(-1,Min(1,this.Y+dy*this.Scale/this.Tau))
    }
    State(now) {
        this.Advance(now)
        return [this.X,this.Y]
    }
}
