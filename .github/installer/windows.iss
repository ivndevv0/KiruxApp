#define AppVersion GetEnv("KIRUX_VERSION")
#define OutputDir GetEnv("KIRUX_OUTPUT_DIR")

[Setup]
AppId={{97B1E74D-1C8E-4E0C-9C3F-4F570F7A3D12}
AppName=Kirux
AppVersion={#AppVersion}
AppPublisher=Kirux
DefaultDirName={autopf}\Kirux
DefaultGroupName=Kirux
UninstallDisplayIcon={app}\kirux.exe
OutputDir={#OutputDir}
OutputBaseFilename=Kirux-Windows-Setup
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64
PrivilegesRequired=admin
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Tasks]
Name: "desktopicon"; Description: "Crear un acceso directo en el escritorio"; GroupDescription: "Accesos directos:"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion

[Icons]
Name: "{group}\Kirux"; Filename: "{app}\kirux.exe"
Name: "{autodesktop}\Kirux"; Filename: "{app}\kirux.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\kirux.exe"; Description: "Abrir Kirux"; Flags: nowait postinstall skipifsilent
