; Releasing one owner must not release a key still held by another owner.
class VC2Outputs {
    __New(send) {
        this.Send := send, this.Owners := Map(), this.Counts := Map()
    }
    SetOwner(owner,keys) {
        if keys.Length
            this.Owners[owner] := keys
        else if this.Owners.Has(owner)
            this.Owners.Delete(owner)
        next := Map()
        for source, held in this.Owners {
            for key in held
                next[key] := next.Has(key) ? next[key]+1 : 1
        }
        for key in this.Counts {
            if !next.Has(key)
                this.Send.Call(key,false)
        }
        for key in next {
            if !this.Counts.Has(key)
                this.Send.Call(key,true)
        }
        this.Counts := next
    }
    Refresh(key) {
        if this.Counts.Has(key)
            this.Send.Call(key,true)
    }
    Clear() {
        for key in this.Counts
            this.Send.Call(key,false)
        this.Owners.Clear(), this.Counts.Clear()
    }
}

class VC2Bindings {
    __New(target,dispatch,outputs,nativeToggle,mouseWindow:=0,mouseEnabled:=0) {
        this.Target := target, this.Dispatch := dispatch, this.Outputs := outputs
        this.NativeToggle := nativeToggle, this.Registered := Map(), this.Pressed := Map()
        this.Enabled := false, this.ToggleHotkeys := Map(), this.MouseUps := Map()
        this.MouseWindow := IsObject(mouseWindow) ? mouseWindow : (*) => !!WinActive(this.Target)
        this.MouseEnabled := IsObject(mouseEnabled) ? mouseEnabled : (*) => true
        this.MouseScope := ObjBindMethod(this,"MouseAllowed")
        this.MouseReleaseScope := ObjBindMethod(this,"MouseReleaseAllowed")
    }
    Install(settings) {
        VC2ValidateSettings(settings)
        this.Release()
        try {
            for token, entry in this.Registered {
                this.Context(entry.Scope)
                Hotkey(entry.Name,"Off")
            }
            this.Registered.Clear()
            this.ToggleHotkeys.Clear()
            this.MouseUps.Clear()
            bases := Map(), custom := []
            for action in VC2Actions() {
                for value in action.Keys {
                    parsed := VC2ParseKey(value)
                    if parsed.Physical != ""
                        bases[parsed.Physical] := true
                }
                for value in settings.Bindings[action.Id] {
                    parsed := VC2ParseKey(value)
                    if parsed.Physical != "" {
                        bases[parsed.Physical] := true
                        custom.Push({Action:action,Parsed:parsed})
                        if action.Id="ToggleMouse"
                            this.ToggleHotkeys[VC2HotkeyIdentity(parsed.Key)] := true
                    }
                }
            }
            for key in ["I","J","K","L","F6","F7","F9"]
                bases[VC2ParseKey(key).Physical] := true
            if this.NativeToggle != ""
                bases["sc" Format("{:03X}",GetKeySC(this.NativeToggle))] := true
            ; Register the native outside-window pass-through BEFORE mouse
            ; predicates. Outside clicks never wait for the vision thread.
            for base in bases {
                if InStr(base,"Button") {
                    this.Register("~$*" base,(*) => 0,"outside")
                    this.Register("~$*" base " up",(*) => 0,"outside")
                }
            }
            for item in custom {
                if InStr(item.Parsed.Physical,"Button")
                    this.Register("~$*" item.Parsed.Key,(*) => 0,"outside")
            }
            for base in bases {
                isMouse := !!InStr(base,"Button")
                this.Register("$*" base,(*) => 0,isMouse ? "mouse" : "key")
                ; Only consume an up whose matching down was consumed here.
                ; Native ClickLock gestures keep BOTH original events intact.
                if isMouse
                    this.MouseUps[VC2HotkeyIdentity(base " up")] := base
                this.Register("$*" base " up",ObjBindMethod(this,"Up",base),isMouse ? "mouse-up" : "key")
            }
            for item in custom
                this.Register("$*" item.Parsed.Key,ObjBindMethod(this,"Down",item.Action,item.Parsed),
                    InStr(item.Parsed.Physical,"Button") ? "mouse" : "key")
        } finally {
            HotIf()
        }
    }
    Context(scope) {
        if scope="outside"
            HotIfWinNotActive(this.Target)
        else if scope="mouse"
            HotIf(this.MouseScope)
        else if scope="mouse-up"
            HotIf(this.MouseReleaseScope)
        else
            HotIfWinActive(this.Target)
    }
    MouseAllowed(hotkeyName) {
        return this.Enabled && this.MouseWindow.Call()
            && (this.MouseEnabled.Call() || this.ToggleHotkeys.Has(VC2HotkeyIdentity(hotkeyName)))
    }
    MouseReleaseAllowed(hotkeyName) {
        ; The optimized outside-window pass-through has higher priority.
        identity := VC2HotkeyIdentity(hotkeyName)
        if !this.Enabled || !this.MouseUps.Has(identity)
            return false
        for token, base in this.Pressed {
            if base=this.MouseUps[identity]
                return true
        }
        return false
    }
    Register(name,callback,scope) {
        this.Context(scope)
        Hotkey(name,callback,this.Enabled ? "On" : "Off")
        this.Registered[scope "|" name] := {Name:name,Scope:scope}
    }
    SetEnabled(enabled) {
        if this.Enabled=!!enabled
            return
        this.Enabled := !!enabled
        if !this.Enabled
            this.Release()
        try {
            for token, entry in this.Registered {
                this.Context(entry.Scope)
                Hotkey(entry.Name,this.Enabled ? "On" : "Off")
            }
        } finally {
            HotIf()
        }
    }
    Down(action,parsed,*) {
        if !this.Enabled
            return
        if this.Pressed.Has(parsed.Key)
            return
        this.Pressed[parsed.Key] := parsed.Physical
        output := this.Dispatch.Call(action,parsed.Physical)
        if output != ""
            this.Outputs.SetOwner("key:" parsed.Key,[output])
    }
    Up(base,*) {
        released := []
        for token, heldBase in this.Pressed {
            if heldBase = base
                released.Push(token)
        }
        for token in released {
            this.Outputs.SetOwner("key:" token,[])
            this.Pressed.Delete(token)
        }
    }
    Release() {
        for token in this.Pressed
            this.Outputs.SetOwner("key:" token,[])
        this.Pressed.Clear()
    }
}

VC2HotkeyIdentity(name) {
    ; AHK passes the PERMANENT name of the first-created variant to HotIf.
    ; Our first variant is ~ $ * (outside pass-through), even when the game
    ; variant was registered without ~. These behavior flags are not identity.
    ; Preserve real modifiers, canonicalize their order, and ignore letter case.
    modifiers := (InStr(name,"^") ? "^" : "") (InStr(name,"!") ? "!" : "")
        . (InStr(name,"+") ? "+" : "") (InStr(name,"#") ? "#" : "")
    return modifiers StrLower(Trim(RegExReplace(name,"[~$*^!+#]","")))
}

; Check both the foreground window and the actual recipient under the cursor.
; A click on another app, the title/menu bar, or a popup must stay native.
VC2MouseInClient(hwnd) {
    if !hwnd || !WinActive("ahk_id " hwnd)
        return false
    point := Buffer(8,0)
    if !DllCall("user32\GetCursorPos","Ptr",point)
        return false
    under := DllCall("user32\WindowFromPoint","Int64",NumGet(point,0,"Int64"),"Ptr")
    root := DllCall("user32\GetAncestor","Ptr",under,"UInt",2,"Ptr")
    if root!=hwnd
        return false
    try {
        WinGetClientPos(&left,&top,&width,&height,"ahk_id " hwnd)
        px := NumGet(point,0,"Int"), py := NumGet(point,4,"Int")
        return px>=left && px<left+width && py>=top && py<top+height
    }
    return false
}

class VC2FocusWatch {
    __New(changed) {
        this.Changed := changed
        this.Deferred := ObjBindMethod(this,"Notify")
        this.Callback := CallbackCreate(ObjBindMethod(this,"OnForeground"),,7)
        this.Hook := DllCall("user32\SetWinEventHook","UInt",3,"UInt",3,"Ptr",0,
            "Ptr",this.Callback,"UInt",0,"UInt",0,"UInt",0,"Ptr")
        ; The normal watchdog remains a fallback if Windows rejects the hook.
    }
    OnForeground(*) {
        SetTimer(this.Deferred,-1)
    }
    Notify() {
        this.Changed.Call()
    }
    Close() {
        SetTimer(this.Deferred,0)
        if this.Hook
            DllCall("user32\UnhookWinEvent","Ptr",this.Hook)
        this.Hook := 0
        if this.Callback
            CallbackFree(this.Callback)
        this.Callback := 0
    }
}
