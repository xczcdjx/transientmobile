; Values are supplied by tool/package_windows.ps1.
#ifndef AppVersion
  #error AppVersion is required
#endif
#if TargetArch == "arm64"
  #define InstallerArch "arm64"
#else
  #define InstallerArch "x64compatible"
#endif

[Setup]
AppId={{D23E7039-F477-45A4-A1D7-01CF9D822CB2}
AppName=Transient Music
AppVersion={#AppVersion}
VersionInfoVersion={#FileVersion}
AppPublisher=Transient Music
DefaultDirName={localappdata}\Programs\Transient Music
DefaultGroupName=Transient Music
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed={#InstallerArch}
ArchitecturesInstallIn64BitMode={#InstallerArch}
MinVersion=10.0
OutputDir={#PackageDir}
OutputBaseFilename=Transient-Music-windows-{#TargetArch}-Setup
SetupIconFile={#ProjectDir}\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\transientmobile.exe
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#BundleDir}\*"; DestDir: "{app}"; Excludes: "*.pdb"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Transient Music"; Filename: "{app}\transientmobile.exe"
Name: "{autodesktop}\Transient Music"; Filename: "{app}\transientmobile.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\transientmobile.exe"; Description: "{cm:LaunchProgram,Transient Music}"; Flags: nowait postinstall skipifsilent
