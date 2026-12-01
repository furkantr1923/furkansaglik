; FURKAN SAĞLIK MERKEZİ — Windows kurulum betiği (Inno Setup 6)
#define AppName "FURKAN SAĞLIK MERKEZİ"
#define AppVersion "1.0.0"
#define AppPublisher "Furkan Baykal"
#define AppExe "FurkanSaglik.exe"

[Setup]
AppId={{6B3C1F2E-8D4A-4F7B-9A51-2E0C7D9F4A11}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#AppPublisher}
AppPublisherURL=https://github.com/furkantr1923/furkansaglik
AppSupportURL=https://github.com/furkantr1923/furkansaglik
DefaultDirName={autopf}\FurkanSaglikMerkezi
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
OutputDir=..\dist
OutputBaseFilename=FurkanSaglik_Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequiredOverridesAllowed=dialog
LicenseFile=..\installer\LISANS_VE_BILGILENDIRME.txt
VersionInfoVersion={#AppVersion}
VersionInfoCompany={#AppPublisher}
VersionInfoDescription={#AppName} Kurulum

[Languages]
Name: "turkish"; MessagesFile: "compiler:Languages\Turkish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{group}\{cm:UninstallProgram,{#AppName}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

[Code]
// Kaldırırken kişisel sağlık verilerinin silinmesi kullanıcıya ayrıca sorulur (varsayılan: korunur).
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  DataDir: string;
begin
  if CurUninstallStep = usPostUninstall then
  begin
    DataDir := ExpandConstant('{userappdata}\Furkan Baykal\FURKAN SAGLIK MERKEZI');
    if DirExists(DataDir) then
      if MsgBox('Kişisel sağlık verileriniz (veritabanı, yüklenen belgeler ve fotoğraflar) bu bilgisayardan da silinsin mi?' + #13#10#13#10 +
                'Evet: tüm veriler kalıcı olarak silinir (geri alınamaz).' + #13#10 +
                'Hayır: veriler korunur, uygulamayı yeniden kurduğunuzda kaldığınız yerden devam edersiniz.',
                mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
        DelTree(DataDir, True, True, True);
  end;
end;
