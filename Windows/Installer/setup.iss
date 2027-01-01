#define Site "https://github.com/lilkirkuz/Voxlet"
#ifdef Classic
  #define Title "Voxlet Classic"
  #define Id "Voxlet.Classic"
  #define Ver "0.6"
  #define Lock "Local\VoxletWindows03Compat"
  #define FileBase "Voxlet-Classic-0.6-Windows-x64-Setup"
#else
  #define Title "Voxlet"
  #define Id "Voxlet.Studio"
  #define Ver "0.8"
  #define Lock "Local\VoxletWindows05"
  #define FileBase "Voxlet-0.8-Windows-x64-Setup"
#endif
[Setup]
AppId={#Id}
AppName={#Title}
AppVersion={#Ver}
AppVerName={#Title} {#Ver}
AppPublisher=lilkirkuz
AppPublisherURL={#Site}
AppSupportURL={#Site}/issues
AppUpdatesURL={#Site}/#windows
#ifdef Isolated
AppMutex=Local\Voxlet.Test.{#Id}
#else
AppMutex={#Lock}
CreateUninstallRegKey=not PortableUpdate
UsePreviousAppDir=yes
UsePreviousTasks=yes
#endif
VersionInfoVersion={#Ver}.0.0
DefaultDirName={localappdata}\Programs\{#Title}
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableWelcomePage=no
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
Uninstallable=not PortableUpdate
UninstallDisplayIcon={app}\Voxlet.exe
UninstallDisplayName={#Title} {#Ver}
CloseApplications=no
RestartApplications=no
WizardStyle=modern
SetupIconFile=..\Voxlet.ico
#ifndef Isolated
OutputBaseFilename={#FileBase}
#endif
Compression=lzma2/fast
SolidCompression=yes
#ifdef Isolated
CreateUninstallRegKey=no
UsePreviousAppDir=no
UsePreviousTasks=no
OutputBaseFilename=QA-{#FileBase}
#endif

[Languages]
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"

[Tasks]
Name: "desktopicon"; Description: "Создать ярлык на рабочем столе"; GroupDescription: "Ярлыки"

[Files]
#include "files.generated.iss"

[Icons]
#ifdef Isolated
Name: "{app}\TestMenu\{#Title}"; Filename: "{app}\Voxlet.exe"; WorkingDir: "{app}"; Check: not PortableUpdate
Name: "{app}\TestDesktop\{#Title}"; Filename: "{app}\Voxlet.exe"; WorkingDir: "{app}"; Tasks: desktopicon; Check: not PortableUpdate
#else
Name: "{userprograms}\{#Title}"; Filename: "{app}\Voxlet.exe"; WorkingDir: "{app}"; Check: not PortableUpdate
Name: "{userdesktop}\{#Title}"; Filename: "{app}\Voxlet.exe"; WorkingDir: "{app}"; Tasks: desktopicon; Check: not PortableUpdate
#endif

[Run]
Filename: "{app}\Voxlet.exe"; Description: "Запустить {#Title}"; WorkingDir: "{app}"; Flags: postinstall nowait skipifsilent

#ifndef Isolated
Filename: "{app}\Voxlet.exe"; WorkingDir: "{app}"; Flags: nowait; Check: AutoUpdate
#endif

[Code]
function AutoUpdate(): Boolean;
begin
  Result := WizardSilent and (ExpandConstant('{param:VOXLETUPDATE|0}') = '1');
end;

function PortableUpdate(): Boolean;
begin
  Result := AutoUpdate and (ExpandConstant('{param:VOXLETPORTABLE|0}') = '1');
end;
#ifndef Classic
function HasRuntime(Root: Integer): Boolean;
var
  V: String;
begin
  Result := RegQueryStringValue(Root,
    'Software\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}', 'pv', V)
    and (V <> '') and (V <> '0.0.0.0');
end;
#endif

function InitializeSetup(): Boolean;
var
  Code: Integer;
begin
  Result := False;
  if not IsDotNetInstalled(net48, 0) then begin
    SuppressibleMsgBox('Для установки нужен .NET Framework 4.8 или новее.', mbError, MB_OK, IDOK);
    Exit;
  end;
#ifndef Classic
  if not (HasRuntime(HKLM32) or HasRuntime(HKCU32)) then begin
    if SuppressibleMsgBox('Для Voxlet требуется Microsoft Edge WebView2 Runtime. Открыть страницу Microsoft? После установки компонента запустите этот файл снова.', mbConfirmation, MB_YESNO, IDNO) = IDYES then
      ShellExec('open', 'https://developer.microsoft.com/microsoft-edge/webview2/', '', '', SW_SHOWNORMAL, ewNoWait, Code);
    Exit;
  end;
#endif
  Result := True;
end;

var
  Updating: Boolean;

procedure InitializeWizard();
var
  Existing, Previous: String;
begin
  Existing := AddBackslash(WizardDirValue) + 'Voxlet.exe';
  Updating := GetVersionNumbersString(Existing, Previous);
  if AutoUpdate then begin
    Log('Voxlet one-click update. Portable=' + IntToStr(Ord(PortableUpdate())));
    if not Updating then
      RaiseException('Не удалось найти предыдущую версию Voxlet в выбранной папке.');
  end;
  if Updating then begin
    Log('Voxlet upgrade: ' + Previous + ' -> {#Ver}');
    WizardForm.WelcomeLabel1.Caption := 'Обновление {#Title}';
    WizardForm.WelcomeLabel2.Caption :=
      'Установлена версия ' + Previous + '. Мастер установит {#Title} {#Ver} в ту же папку.' + #13#10#13#10 +
      'История, словарь, записи и настройки в папке Data сохранятся.';
  end;
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if Updating and (CurPageID = wpReady) then
    WizardForm.NextButton.Caption := 'Обновить';
end;
