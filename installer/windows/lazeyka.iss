; Lazeyka installer (Inno Setup 6). Built by .github/workflows/windows.yml:
;   build/svc/lazeyka-svc.exe + wintun.dll, app/build/windows/x64/runner/Release/*
; Version comes from the LAZEYKA_VERSION environment variable (pubspec.yaml).

#define AppVersion GetEnv("LAZEYKA_VERSION")
#if AppVersion == ""
  #define AppVersion "0.0.0"
#endif

[Setup]
AppId={{7B6F4E52-3C1A-4B8E-9E0D-6A9B2C8D1F30}
AppName=Lazeyka
AppVersion={#AppVersion}
AppPublisher=Lazeyka
DefaultDirName={autopf}\Lazeyka
DefaultGroupName=Lazeyka
DisableProgramGroupPage=yes
; The service (Wintun, routes, WFP) needs admin rights once, at install time.
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir=Output
OutputBaseFilename=Lazeyka-Setup-{#AppVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
; Brand images from app/tool/render_brand.dart (100% and 200% for high-DPI screens).
SetupIconFile=..\..\app\windows\runner\resources\app_icon.ico
WizardImageFile=wizard.png,wizard@2x.png
WizardSmallImageFile=wizard-small.png,wizard-small@2x.png
UninstallDisplayIcon={app}\lazeyka.exe
CloseApplications=yes

[Languages]
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\..\app\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
Source: "..\..\build\svc\lazeyka-svc.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\build\svc\wintun.dll"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\Lazeyka"; Filename: "{app}\lazeyka.exe"
Name: "{autodesktop}\Lazeyka"; Filename: "{app}\lazeyka.exe"; Tasks: desktopicon

[Registry]
; lazeyka://add?url=… opens the app (MVP-TZ SUB-1).
Root: HKA; Subkey: "Software\Classes\lazeyka"; ValueType: string; ValueName: ""; ValueData: "URL:Lazeyka"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\lazeyka"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKA; Subkey: "Software\Classes\lazeyka\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\lazeyka.exe,0"
Root: HKA; Subkey: "Software\Classes\lazeyka\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\lazeyka.exe"" ""%1"""
; WIN-2: the app writes this "start with Windows" value itself; the uninstaller removes it.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: none; ValueName: "Lazeyka"; Flags: uninsdeletevalue dontcreatekey

[Run]
Filename: "{app}\lazeyka-svc.exe"; Parameters: "install"; Flags: runhidden waituntilterminated; StatusMsg: "Lazeyka service…"
Filename: "{app}\lazeyka.exe"; Description: "{cm:LaunchProgram,Lazeyka}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "{app}\lazeyka-svc.exe"; Parameters: "uninstall"; Flags: runhidden waituntilterminated; RunOnceId: "RemoveService"

[Code]
// On upgrade the running service locks lazeyka-svc.exe: stop and remove it first,
// [Run] installs the new one.
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
  OldSvc: String;
begin
  OldSvc := ExpandConstant('{autopf}\Lazeyka\lazeyka-svc.exe');
  if FileExists(OldSvc) then
    Exec(OldSvc, 'uninstall', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Result := '';
end;
