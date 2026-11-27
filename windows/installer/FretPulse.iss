#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#ifndef AppTag
  #define AppTag "v" + AppVersion
#endif
#ifndef AppPlatform
  #define AppPlatform "x64"
#endif
#ifndef SourceDir
  #define SourceDir "..\dist\FretPulse-" + AppTag + "-Windows-" + AppPlatform
#endif
#ifndef OutputDir
  #define OutputDir "..\dist"
#endif

[Setup]
AppId={{7F4A9B2C-3E81-4D5A-A912-6C0E8F1B2D47}
AppName=FretPulse
AppVersion={#AppVersion}
AppVerName=FretPulse {#AppTag}
AppPublisher=HamidReza Ashkiyan
AppPublisherURL=https://github.com/HamidRezaAshkiyan/fretpulse
AppSupportURL=https://github.com/HamidRezaAshkiyan/fretpulse/issues
AppUpdatesURL=https://github.com/HamidRezaAshkiyan/fretpulse/releases
DefaultDirName={autopf}\FretPulse
DefaultGroupName=FretPulse
DisableProgramGroupPage=yes
LicenseFile=..\..\LICENSE
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir={#OutputDir}
OutputBaseFilename=FretPulse-{#AppTag}-Windows-{#AppPlatform}-Setup
SetupIconFile=..\src\FretPulse.App\Assets\AppIcon.ico
UninstallDisplayIcon={app}\FretPulse.App.exe
UninstallDisplayName=FretPulse
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
#if AppPlatform == "ARM64"
ArchitecturesAllowed=arm64
ArchitecturesInstallIn64BitMode=arm64
#else
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
#endif

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\FretPulse"; Filename: "{app}\FretPulse.App.exe"; WorkingDir: "{app}"; IconFilename: "{app}\Assets\AppIcon.ico"
Name: "{autodesktop}\FretPulse"; Filename: "{app}\FretPulse.App.exe"; WorkingDir: "{app}"; IconFilename: "{app}\Assets\AppIcon.ico"; Tasks: desktopicon

[Run]
Filename: "{app}\FretPulse.App.exe"; Description: "{cm:LaunchProgram,FretPulse}"; Flags: nowait postinstall skipifsilent
