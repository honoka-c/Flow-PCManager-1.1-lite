[Setup]
AppId={{F3DDB6AF-A6A2-4E4E-B6D9-483D929C94E1}
AppName=FLOW PCManager Lite
AppVersion={#ReleaseVersion}
DefaultDirName={autopf}\FLOW PCManager Lite
DefaultGroupName=FLOW PCManager Lite
DisableDirPage=yes
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
PrivilegesRequired=admin
MinVersion=10.0
WizardStyle=modern
Compression=lzma2/fast
SolidCompression=yes
OutputDir={#OutputPath}
OutputBaseFilename=Flow-PCManager-Lite-{#ReleaseVersion}-Setup-local
UninstallDisplayIcon={app}\HwPcModMaintenance.exe
LicenseFile={#ProjectPath}\LICENSE

[Files]
Source: "{#PayloadPath}\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs
Source: "{#ProjectPath}\THIRD_PARTY_NOTICES.md"; DestDir: "{app}"

[Icons]
Name: "{group}\FLOW PCManager Lite"; Filename: "{app}\HwPcModMaintenance.exe"

[Code]
const
  LegacyFlowKey = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{C8F5A3B4-2D7E-4C19-9B63-5E7F8A90B1C2}_is1';
var
  InstallExitCode: Integer;
  InstallNeedsRestart: Boolean;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if RegKeyExists(HKLM32, LegacyFlowKey) or RegKeyExists(HKLM64, LegacyFlowKey) or
    FileExists(ExpandConstant('{commonpf64}\Huawei\PCManager\PCManager.exe')) or
    FileExists(ExpandConstant('{commonpf32}\Huawei\PCManager\PCManager.exe')) then
    Result := 'This clean-install candidate requires a PC without Huawei PC Manager or FLOW.';
end;

function RunInstallerScript(ScriptName: String; Arguments: String): Integer;
var
  PowerShellExe, PackageDir, Command: String;
begin
  PowerShellExe := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  PackageDir := ExpandConstant('{app}');
  Command := '-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File ' +
    AddQuotes(PackageDir + '\' + ScriptName) + ' -PackageDir ' + AddQuotes(PackageDir) + ' ' + Arguments;
  if not Exec(PowerShellExe, Command, PackageDir, SW_HIDE, ewWaitUntilTerminated, Result) then
    Result := -1;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Receipt: String;
  Lines: TArrayOfString;
  I: Integer;
  Success, ActualInstall: Boolean;
begin
  if CurStep <> ssPostInstall then Exit;
  WizardForm.StatusLabel.Caption := 'Installing Huawei PC Manager and FLOW Lite components...';
  Receipt := ExpandConstant('{tmp}\flow-lite-result.txt');
  InstallExitCode := RunInstallerScript('Run-Install-V2.ps1', '-Mode lite -ExitFile ' + AddQuotes(Receipt));
  if InstallExitCode < 0 then InstallExitCode := 4;
  if InstallExitCode <> 0 then Exit;
  Success := False;
  ActualInstall := False;
  if LoadStringsFromFile(Receipt, Lines) then begin
    for I := 0 to GetArrayLength(Lines) - 1 do begin
      if Lines[I] = 'Success=1' then Success := True;
      if Lines[I] = 'DryRun=0' then ActualInstall := True;
      if Lines[I] = 'RebootRequired=1' then InstallNeedsRestart := True;
    end;
  end;
  if not (Success and ActualInstall) then InstallExitCode := 4;
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if (CurPageID = wpFinished) and (InstallExitCode <> 0) then begin
    WizardForm.FinishedHeadingLabel.Caption := 'FLOW Lite installation failed';
    WizardForm.FinishedLabel.Caption := 'Installer exit ' + IntToStr(InstallExitCode) +
      '. See the installation log in ProgramData\HwPcMod\logs.';
  end;
end;

function GetCustomSetupExitCode: Integer;
begin
  Result := InstallExitCode;
end;

function NeedRestart: Boolean;
begin
  Result := (InstallExitCode = 0) and InstallNeedsRestart;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  ExitCode: Integer;
begin
  if CurUninstallStep <> usUninstall then Exit;
  ExitCode := RunInstallerScript('Uninstall-V2.ps1', '-Yes -NoElevate');
  if ExitCode <> 0 then begin
    MsgBox('FLOW Lite rollback failed (exit ' + IntToStr(ExitCode) + '). Keep the installation folder and its backups.', mbError, MB_OK);
    Abort;
  end;
end;
