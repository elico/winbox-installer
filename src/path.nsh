; -------------------------------------------------------------
; Safe edits of the system PATH
;
; NSIS strings are limited (1024 characters in the stock build), and
; ReadRegStr returns an EMPTY string for a longer value. Writing the result
; back would wipe the machine's PATH. So the value never goes through an NSIS
; variable here: it stays in memory allocated for its real size.
;
; If anything fails, PATH is left untouched. Entries are matched whole, so
; "C:\Program Files\winbox-old" is not mistaken for "C:\Program Files\winbox".
;
; Usage:  Push "<directory>"
;         Call AddToPath        (or: Call un.RemoveFromPath)
; -------------------------------------------------------------
!define PATH_KEY "SYSTEM\CurrentControlSet\Control\Session Manager\Environment"

; Opens the key and loads PATH as ";<value>;" with room for one more entry.
; Out: $R1 = key (0 = failed), $R2 = value type, $R3 = buffer (0 = failed)
!macro _PathLoad
    StrCpy $R1 0
    StrCpy $R3 0
    ; 0x80000002 = HKLM; 0x20103 = READ_CONTROL | KEY_QUERY_VALUE | KEY_SET_VALUE | KEY_WOW64_64KEY
    System::Call 'advapi32::RegOpenKeyExW(p 0x80000002, w "${PATH_KEY}", i 0, i 0x20103, *p .R1) i .R0'
    ${If} $R0 <> 0
        StrCpy $R1 0
    ${Else}
        System::Call 'advapi32::RegQueryValueExW(p R1, w "Path", p 0, *i .R2, p 0, *i .R4) i .R0'
        ; Only REG_SZ (1) and REG_EXPAND_SZ (2) are acceptable
        ${If} $R0 = 0
        ${AndIf} $R2 >= 1
        ${AndIf} $R2 <= 2
            IntOp $R5 $R4 + 4096
            System::Call 'kernel32::GlobalAlloc(i 0x40, p R5) p .R3'     ; zero-filled
            ${If} $R3 P<> 0
                System::Call 'kernel32::lstrcpyW(p R3, w ";")'
                IntPtrOp $R5 $R3 + 2
                System::Call 'advapi32::RegQueryValueExW(p R1, w "Path", p 0, p 0, p R5, *i R4) i .R0'
                ${If} $R0 = 0
                    System::Call 'kernel32::lstrcatW(p R3, w ";")'
                ${Else}
                    System::Call 'kernel32::GlobalFree(p R3)'
                    StrCpy $R3 0
                ${EndIf}
            ${EndIf}
        ${EndIf}
    ${EndIf}
!macroend

; Strips the ";" added at each end, writes the value back with its original
; type and tells running programs about it.
!macro _PathSave
    System::Call 'kernel32::lstrlenW(p R3) i .R4'
    ${If} $R4 >= 2
        IntOp $R5 $R4 - 1
        IntOp $R5 $R5 * 2
        IntPtrOp $R5 $R3 + $R5
        System::Call '*$R5(&i2 0)'                  ; drop the last ";"
        IntPtrOp $R5 $R3 + 2                        ; skip the first ";"
        IntOp $R4 $R4 - 1                           ; characters + terminator
        IntOp $R4 $R4 * 2
        System::Call 'advapi32::RegSetValueExW(p R1, w "Path", i 0, i R2, p R5, i R4) i .R0'
        ${If} $R0 = 0
            SendMessage ${HWND_BROADCAST} ${WM_WININICHANGE} 0 "STR:Environment" /TIMEOUT=5000
        ${Else}
            DetailPrint "Could not update the system PATH (error $R0)."
        ${EndIf}
    ${EndIf}
!macroend

!macro _PathFree
    ${If} $R3 P<> 0
        System::Call 'kernel32::GlobalFree(p R3)'
    ${Else}
        DetailPrint "Could not read the system PATH; it was not changed."
    ${EndIf}
    ${If} $R1 P<> 0
        System::Call 'advapi32::RegCloseKey(p R1)'
    ${EndIf}
!macroend

!macro _PathPushRegs
    Exch $0
    Push $R0
    Push $R1
    Push $R2
    Push $R3
    Push $R4
    Push $R5
!macroend

!macro _PathPopRegs
    Pop $R5
    Pop $R4
    Pop $R3
    Pop $R2
    Pop $R1
    Pop $R0
    Pop $0
!macroend

Function AddToPath
    !insertmacro _PathPushRegs
    !insertmacro _PathLoad
    ${If} $R3 P<> 0
        System::Call 'shlwapi::StrStrIW(p R3, w ";$0;") p .R5'
        ${If} $R5 P= 0
            System::Call 'kernel32::lstrlenW(p R3) i .R4'
            ; "a;b;" already ends with a separator: reuse it
            IntOp $R4 $R4 - 2
            IntOp $R4 $R4 * 2
            IntPtrOp $R5 $R3 + $R4
            System::Call '*$R5(&w2 .R4)'
            ${If} $R4 == ";;"
                System::Call 'kernel32::lstrcpyW(p R5, w ";$0;")'
            ${Else}
                System::Call 'kernel32::lstrcatW(p R3, w "$0;")'
            ${EndIf}
            !insertmacro _PathSave
        ${EndIf}
    ${EndIf}
    !insertmacro _PathFree
    !insertmacro _PathPopRegs
FunctionEnd

Function un.RemoveFromPath
    !insertmacro _PathPushRegs
    Push $1
    StrCpy $1 0                                     ; number of entries removed
    !insertmacro _PathLoad
    ${If} $R3 P<> 0
        ${Do}
            System::Call 'shlwapi::StrStrIW(p R3, w ";$0;") p .R5'
            ${If} $R5 P= 0
                ${Break}
            ${EndIf}
            ; Move everything from the entry's trailing ";" over its leading ";"
            StrLen $R4 "$0"
            IntOp $R4 $R4 + 1
            IntOp $R4 $R4 * 2
            IntPtrOp $R4 $R5 + $R4
            System::Call 'kernel32::lstrlenW(p R4) i .R0'
            IntOp $R0 $R0 + 1
            IntOp $R0 $R0 * 2
            System::Call 'ntdll::RtlMoveMemory(p R5, p R4, p R0)'
            IntOp $1 $1 + 1
        ${Loop}
        ${If} $1 > 0
            !insertmacro _PathSave
        ${EndIf}
    ${EndIf}
    !insertmacro _PathFree
    Pop $1
    !insertmacro _PathPopRegs
FunctionEnd
