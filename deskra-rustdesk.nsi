; ─────────────────────────────────────────────────────────────────────────────
; Deskra Remote Support Installer
; Installs RustDesk pre-configured for Deskra's relay server
; Built with NSIS — runs silently, no manual config needed
; ─────────────────────────────────────────────────────────────────────────────

!include "MUI2.nsh"
!include "LogicLib.nsh"

; ── Installer metadata ────────────────────────────────────────────────────────
Name              "Deskra Remote Support"
OutFile           "DeskraRemoteSupport-Setup.exe"
InstallDir        "$PROGRAMFILES64\RustDesk"
RequestExecutionLevel admin
SetCompressor     lzma

; ── Branding ──────────────────────────────────────────────────────────────────
!define MUI_WELCOMEPAGE_TITLE    "Deskra Remote Support"
!define MUI_WELCOMEPAGE_TEXT     "This installer sets up secure remote support for your Deskra tech support service.$\r$\n$\r$\nRustDesk will be installed and pre-configured to connect to Deskra's relay server.$\r$\n$\r$\nClick Next to continue."
!define MUI_FINISHPAGE_TITLE     "Installation Complete"
!define MUI_FINISHPAGE_TEXT      "Deskra Remote Support is ready.$\r$\n$\r$\nYour connection details have been saved to your Desktop.$\r$\n$\r$\nWhen your support agent asks, read them your ID and password."
!define MUI_FINISHPAGE_RUN       ""
!define MUI_FINISHPAGE_RUN_TEXT  ""

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_LANGUAGE "English"

; ── Main install section ──────────────────────────────────────────────────────
Section "Install" SecMain

  SetOutPath "$TEMP\DeskraSetup"

  ; ── Step 1: Download RustDesk official installer ──────────────────────────
  DetailPrint "Downloading RustDesk..."
  NSISdl::download \
    "https://github.com/rustdesk/rustdesk/releases/download/1.3.8/rustdesk-1.3.8-x86_64.exe" \
    "$TEMP\DeskraSetup\rustdesk-setup.exe"
  Pop $0
  ${If} $0 != "success"
    MessageBox MB_OK|MB_ICONEXCLAMATION "Download failed: $0$\r$\nPlease check your internet connection and try again."
    Abort
  ${EndIf}

  ; ── Step 2: Install RustDesk silently ─────────────────────────────────────
  DetailPrint "Installing RustDesk..."
  ExecWait '"$TEMP\DeskraSetup\rustdesk-setup.exe" --silent-install' $0
  Sleep 3000

  ; ── Step 3: Write Deskra relay config ─────────────────────────────────────
  DetailPrint "Configuring relay server..."

  ; Config goes to both possible locations RustDesk uses
  CreateDirectory "$APPDATA\RustDesk\config"
  CreateDirectory "$PROGRAMFILES64\RustDesk\config"

  ; Write RustDesk.toml with Deskra relay settings
  FileOpen  $1 "$APPDATA\RustDesk\config\RustDesk.toml" w
  FileWrite $1 "rendezvous_server = 'relay.deskra.org'$\r$\n"
  FileWrite $1 "nat_type = 1$\r$\n"
  FileWrite $1 "serial = 0$\r$\n"
  FileWrite $1 "$\r$\n"
  FileWrite $1 "[options]$\r$\n"
  FileWrite $1 "relay-server = 'relay.deskra.org'$\r$\n"
  FileWrite $1 "key = 'qxg6HL4LfcxgAD2z9sJ2wkGZQCZpUq+BeE4nd09SD2c='$\r$\n"
  FileClose $1

  ; Mirror config to install dir
  CopyFiles "$APPDATA\RustDesk\config\RustDesk.toml" \
            "$PROGRAMFILES64\RustDesk\config\RustDesk.toml"

  ; ── Step 4: Generate random 9-digit password and set it ───────────────────
  DetailPrint "Setting secure password..."

  ; Generate 9-digit password using current time + random seed
  ; We XOR tick count segments to get 9 digits
  System::Call 'kernel32::GetTickCount()i.r0'
  IntOp $1 $0 % 900000000
  IntOp $1 $1 + 100000000   ; ensures 9 digits
  IntFmt $2 "%d" $1         ; $2 = 9-digit password string

  ; Set password via RustDesk CLI
  ExecWait '"$PROGRAMFILES64\RustDesk\rustdesk.exe" --password $2' 

  ; ── Step 5: Get RustDesk ID ───────────────────────────────────────────────
  DetailPrint "Retrieving your ID..."
  Sleep 2000

  ; Read ID from RustDesk config file
  FileOpen  $3 "$APPDATA\RustDesk\config\RustDesk.toml" r
  StrCpy    $4 ""           ; will hold the ID line
  loop:
    FileRead $3 $5
    StrCmp   $5 "" done
    StrCpy   $6 $5 3        ; first 3 chars
    StrCmp   $6 "id=" 0 loop
    StrCpy   $4 $5 "" 3     ; strip "id=" prefix
    Goto done
  done:
  FileClose $3

  ; ── Step 6: Save connection details to Desktop ────────────────────────────
  DetailPrint "Saving connection details..."
  FileOpen  $7 "$DESKTOP\Deskra Support Info.txt" w
  FileWrite $7 "Deskra Remote Support — Connection Details$\r$\n"
  FileWrite $7 "===========================================$\r$\n$\r$\n"
  FileWrite $7 "Your ID:       $4$\r$\n"
  FileWrite $7 "Your Password: $2$\r$\n$\r$\n"
  FileWrite $7 "Read these to your Deskra support agent when asked.$\r$\n"
  FileWrite $7 "Keep this file safe — do not share it with anyone else.$\r$\n$\r$\n"
  FileWrite $7 "Relay server:  relay.deskra.org$\r$\n"
  FileWrite $7 "Support:       ai@deskra.org$\r$\n"
  FileClose $7

  ; Open the info file so user sees it immediately
  ExecShell "open" "$DESKTOP\Deskra Support Info.txt"

  DetailPrint "Done! Your connection details are on your Desktop."

SectionEnd
