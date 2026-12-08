; Instalador do Assistente para Windows (Inno Setup).
; O GitHub gera este instalador sozinho a cada versão nova.
#ifndef Versao
  #define Versao "0"
#endif

[Setup]
AppId={{6F1B2C3D-8A4E-4B7F-9C21-ASSISTENTEHUGO}
AppName=Assistente
AppVersion=1.0.{#Versao}
AppPublisher=Hugo
DefaultDirName={localappdata}\Programs\Assistente
DefaultGroupName=Assistente
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=lowest
OutputDir=..\saida
OutputBaseFilename=Assistente-Setup
Compression=lzma2
SolidCompression=yes
CloseApplications=force
RestartApplications=no
UninstallDisplayIcon={app}\Assistente.exe
WizardStyle=modern

[Languages]
Name: "pt"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Tasks]
Name: "atalho"; Description: "Criar atalho na Área de Trabalho"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Assistente"; Filename: "{app}\Assistente.exe"
Name: "{userdesktop}\Assistente"; Filename: "{app}\Assistente.exe"; Tasks: atalho

; O widget abre sozinho quando o computador liga.
[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "AssistenteWidget"; ValueData: """{app}\Assistente.exe"" --widget"; Flags: uninsdeletevalue

[Run]
Filename: "{app}\Assistente.exe"; Description: "Abrir o Assistente"; Flags: nowait postinstall
Filename: "{app}\Assistente.exe"; Parameters: "--widget"; Description: "Abrir o widget"; Flags: nowait postinstall
Filename: "{app}\Assistente.exe"; Flags: nowait; Check: WizardSilent
Filename: "{app}\Assistente.exe"; Parameters: "--widget"; Flags: nowait; Check: WizardSilent
