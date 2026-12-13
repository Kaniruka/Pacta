; Pacta Windows Installer Script (Inno Setup 6)
; Invoked by `python scripts/pacta_build.py build --target windows --release`

#ifndef MyAppName
  #define MyAppName "Pacta"
#endif
#ifndef MyAppVersion
  #define MyAppVersion "0.7.0"
#endif
#ifndef MyAppPublisher
  #define MyAppPublisher "Rukani"
#endif
#ifndef MyAppURL
  #define MyAppURL "https://github.com/Kaniruka/Pacta"
#endif
#ifndef MyAppExeName
  #define MyAppExeName "pacta.exe"
#endif
#ifndef MySourceDir
  #define MySourceDir "..\..\build\windows\x64\runner\Release"
#endif
#ifndef MyOutputDir
  #define MyOutputDir "..\..\build"
#endif
#ifndef MyOutputBaseFilename
  #define MyOutputBaseFilename "Pacta-windows-x64-setup"
#endif

[Setup]
AppId={{8D9A2E47-6C3D-4F18-9E3A-7F12C6A5B401}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
AppSupportURL={#MyAppURL}
AppUpdatesURL={#MyAppURL}
DefaultDirName={autopf}\{#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir={#MyOutputDir}
OutputBaseFilename={#MyOutputBaseFilename}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
; 覆盖安装时先请求正在运行的 Pacta 关闭（CloseApplications），但不让 Setup
; 自己重启旧进程：静默自更新由下面的 [Run] 条目统一拉起新版本，避免双开。
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#MySourceDir}\{#MyAppExeName}"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#MySourceDir}\*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#MySourceDir}\data\*"; DestDir: "{app}\data"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
; 交互安装：用户在最后一页勾选「启动 Pacta」。
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent
; 静默覆盖安装（应用内自更新）：装完自动拉起新版本。
; 调用参数为 /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS；
; runasoriginaluser 让新进程回到发起更新的用户会话，不继承提权令牌。
Filename: "{app}\{#MyAppExeName}"; Flags: nowait runasoriginaluser; Check: WizardSilent
