Unicode True
!include "MUI2.nsh"
!include "x64.nsh"
!include "WinMessages.nsh"
!include "Sections.nsh"
!include "LogicLib.nsh"
!include "FileFunc.nsh"
!include "path.nsh"

; WinBox version being packaged (first line of vars/current)
!searchparse /file "..\vars\current" "" WINBOX_VERSION

!define UNINST_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\MikroTikWinboxTools"

Name "MikroTik URL Handler"

!ifndef OutFile
    !define OutFile "..\dist\winbox-tools-setup.exe"
!endif
OutFile "${OutFile}"

InstallDir "$PROGRAMFILES64\winbox"

RequestExecutionLevel admin

; -------------------------------------------------------------
; Setup Types (InstType)
; -------------------------------------------------------------
; Typical = Go engine. NSIS adds its own "Custom" entry, used when the
; selection differs from Typical.
InstType "Typical"

; UI Configuration
!define MUI_ABORTWARNING
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_COMPONENTS       ; Components page with InstType dropdown
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "English"

; -------------------------------------------------------------
; URL protocol registration (used for winbox:// and mt://)
; -------------------------------------------------------------
!define URL_COMMAND '"$INSTDIR\connect-to-mt-64.exe" "-url" "%1"'

!macro RegisterProtocol Scheme
    WriteRegStr HKLM "Software\Classes\${Scheme}" "" "URL:MikroTik Protocol"
    WriteRegStr HKLM "Software\Classes\${Scheme}" "URL Protocol" ""
    WriteRegStr HKLM "Software\Classes\${Scheme}\DefaultIcon" "" '"$INSTDIR\WinBox.exe",0'
    WriteRegStr HKLM "Software\Classes\${Scheme}\shell\open\command" "" '${URL_COMMAND}'
!macroend

; Only removes the scheme if it still points at this installation
!macro UnregisterProtocol Scheme
    ReadRegStr $0 HKLM "Software\Classes\${Scheme}\shell\open\command" ""
    ${If} $0 == '${URL_COMMAND}'
        DeleteRegKey HKLM "Software\Classes\${Scheme}"
    ${EndIf}
!macroend

; -------------------------------------------------------------
; 1. Core Section (Always Installed - Hidden with hyphen "-")
; -------------------------------------------------------------
Section "-Core" SecCore
    SectionIn 1 RO

    SetShellVarContext all
    SetOutPath "$INSTDIR"

    ; Base utilities
    File "WinBox.exe"
    File "connect-to-mt.ps1"

    ; Install BOTH binaries unconditionally so both reside on disk
    File "connect-to-mt-64-go.exe"
    File "connect-to-mt-64-c.exe"

    ; Assets
    SetOutPath "$INSTDIR\assets\img"
    File "assets\img\winbox.png"
    SetOutPath "$INSTDIR"

    WriteUninstaller "$INSTDIR\uninstall.exe"

    ; Register winbox:// and mt:// protocol handlers
    !insertmacro RegisterProtocol "winbox"
    !insertmacro RegisterProtocol "mt"

    ; Add to System PATH
    Push "$INSTDIR"
    Call AddToPath

    ; Start Menu Shortcuts
    CreateDirectory "$SMPROGRAMS\MikroTik"
    CreateShortcut "$SMPROGRAMS\MikroTik\WinBox.lnk" "$INSTDIR\WinBox.exe" "" "$INSTDIR\WinBox.exe" 0 "" "" "Launch MikroTik WinBox"
    CreateShortcut "$SMPROGRAMS\MikroTik\Uninstall.lnk" "$INSTDIR\uninstall.exe"

    ; Add/Remove Programs
    WriteRegStr HKLM "${UNINST_KEY}" "DisplayName" "MikroTik URL Handler & Winbox Tools"
    WriteRegStr HKLM "${UNINST_KEY}" "DisplayVersion" "${WINBOX_VERSION}"
    WriteRegStr HKLM "${UNINST_KEY}" "UninstallString" '"$INSTDIR\uninstall.exe"'
    WriteRegStr HKLM "${UNINST_KEY}" "QuietUninstallString" '"$INSTDIR\uninstall.exe" /S'
    WriteRegStr HKLM "${UNINST_KEY}" "DisplayIcon" '"$INSTDIR\WinBox.exe",0'
    WriteRegStr HKLM "${UNINST_KEY}" "InstallLocation" "$INSTDIR"
    WriteRegStr HKLM "${UNINST_KEY}" "Publisher" "MikroTik Tools"
    WriteRegDWORD HKLM "${UNINST_KEY}" "NoModify" 1
    WriteRegDWORD HKLM "${UNINST_KEY}" "NoRepair" 1
    ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
    WriteRegDWORD HKLM "${UNINST_KEY}" "EstimatedSize" $0
SectionEnd

; -------------------------------------------------------------
; 2. Choice of Active Engine (Configures connect-to-mt-64.exe)
; -------------------------------------------------------------
SectionGroup /e "Default URL Handler Engine" SecEngineGroup

    Section "Go Engine (Default)" SecEngineGo
        SectionIn 1
        SetOutPath "$INSTDIR"
        File "/oname=connect-to-mt-64.exe" "connect-to-mt-64-go.exe"
        WriteRegStr HKLM "Software\MikroTik\WinboxTools" "ActiveEngine" "Go"
    SectionEnd

    ; No SectionIn: not part of Typical, picked by hand
    Section "C Engine (Lightweight)" SecEngineC
        SetOutPath "$INSTDIR"
        File "/oname=connect-to-mt-64.exe" "connect-to-mt-64-c.exe"
        WriteRegStr HKLM "Software\MikroTik\WinboxTools" "ActiveEngine" "C"
    SectionEnd

SectionGroupEnd

; Section index of the selected engine, kept for the radio buttons below
Var SelectedEngine

Function .onInit
    ${IfNot} ${RunningX64}
        MessageBox MB_ICONSTOP "This package requires 64-bit Windows." /SD IDOK
        Abort
    ${EndIf}
    SetRegView 64

    ; Upgrade: reuse the previous folder, unless /D= was given
    ${If} $INSTDIR == "$PROGRAMFILES64\winbox"
        ReadRegStr $0 HKLM "${UNINST_KEY}" "InstallLocation"
        ${If} $0 != ""
            StrCpy $INSTDIR $0
        ${EndIf}
    ${EndIf}

    ; Upgrade: keep the previously chosen engine
    StrCpy $SelectedEngine ${SecEngineGo}
    ReadRegStr $0 HKLM "Software\MikroTik\WinboxTools" "ActiveEngine"
    ${If} $0 == "C"
        !insertmacro UnselectSection ${SecEngineGo}
        !insertmacro SelectSection ${SecEngineC}
        StrCpy $SelectedEngine ${SecEngineC}
    ${EndIf}
FunctionEnd

; Exactly one engine can be selected
Function .onSelChange
    !insertmacro StartRadioButtons $SelectedEngine
        !insertmacro RadioButton ${SecEngineGo}
        !insertmacro RadioButton ${SecEngineC}
    !insertmacro EndRadioButtons
FunctionEnd

; Component Descriptions
LangString DESC_SecEngineGo ${LANG_ENGLISH} "Sets the Go implementation as the active connect-to-mt-64.exe."
LangString DESC_SecEngineC  ${LANG_ENGLISH} "Sets the lightweight C implementation as the active connect-to-mt-64.exe."

!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
    !insertmacro MUI_DESCRIPTION_TEXT ${SecEngineGo} $(DESC_SecEngineGo)
    !insertmacro MUI_DESCRIPTION_TEXT ${SecEngineC}  $(DESC_SecEngineC)
!insertmacro MUI_FUNCTION_DESCRIPTION_END

; -------------------------------------------------------------
; Uninstall Section
; -------------------------------------------------------------
Section "Uninstall"
    ${If} ${RunningX64}
        SetRegView 64
    ${EndIf}

    SetShellVarContext all

    Delete "$SMPROGRAMS\MikroTik\WinBox.lnk"
    Delete "$SMPROGRAMS\MikroTik\Uninstall.lnk"
    RMDir "$SMPROGRAMS\MikroTik"

    !insertmacro UnregisterProtocol "winbox"
    !insertmacro UnregisterProtocol "mt"
    DeleteRegKey HKLM "${UNINST_KEY}"
    DeleteRegKey HKLM "Software\MikroTik\WinboxTools"

    Push "$INSTDIR"
    Call un.RemoveFromPath

    ; Delete active executable and both stored variants
    Delete "$INSTDIR\connect-to-mt-64.exe"
    Delete "$INSTDIR\connect-to-mt-64-go.exe"
    Delete "$INSTDIR\connect-to-mt-64-c.exe"
    Delete "$INSTDIR\WinBox.exe"
    Delete "$INSTDIR\connect-to-mt.ps1"
    Delete "$INSTDIR\assets\img\winbox.png"
    Delete "$INSTDIR\uninstall.exe"

    RMDir "$INSTDIR\assets\img"
    RMDir "$INSTDIR\assets"
    RMDir "$INSTDIR"
SectionEnd
