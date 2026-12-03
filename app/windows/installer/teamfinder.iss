#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif

[Setup]
AppId={{8B6F6C2B-4F7E-4D1B-9A2E-7C5D3E8F1A90}
AppName=TeamFinder
AppVersion={#AppVersion}
AppPublisher=TeamFinder
AppPublisherURL=https://teamfinder.64-188-96-25.sslip.io
DefaultDirName={autopf}\TeamFinder
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=..\..\build\windows\installer
OutputBaseFilename=TeamFinder-Setup-{#AppVersion}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\teamfinder.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Languages]
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\TeamFinder"; Filename: "{app}\teamfinder.exe"
Name: "{autodesktop}\TeamFinder"; Filename: "{app}\teamfinder.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\teamfinder.exe"; Description: "{cm:LaunchProgram,TeamFinder}"; Flags: nowait postinstall skipifsilent
