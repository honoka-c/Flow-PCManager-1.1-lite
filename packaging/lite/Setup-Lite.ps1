#requires -Version 5.1
[CmdletBinding()]
param([ValidateSet('Check','Install','Restore')][string]$Mode = 'Check')
$ErrorActionPreference = 'Stop'

if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -or ![Environment]::Is64BitProcess) {
    throw '请在 64 位 Windows PowerShell 中运行此安装包。'
}

if ($Mode -ne 'Check') {
    $principal = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
    if (!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        try {
            $windowsPowerShell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
            $child = Start-Process -FilePath $windowsPowerShell -Verb RunAs -Wait -PassThru -ArgumentList @(
                '-NoProfile','-ExecutionPolicy','RemoteSigned','-File',('"' + $PSCommandPath + '"'),'-Mode',$Mode
            )
            exit $child.ExitCode
        } catch {
            Write-Host '已取消或无法请求管理员权限。' -ForegroundColor Red
            exit 1
        }
    }
}

$factory = Join-Path $PSScriptRoot 'lite\Lite.ps1'
if (!(Test-Path -LiteralPath $factory -PathType Leaf)) {
    $factory = Join-Path $PSScriptRoot '..\..\src\deployment-scripts\mods-orchestration\lite\Lite.ps1'
}
. $factory
. (Join-Path $PSScriptRoot 'LiteSetupCore.ps1')

$result = 0
$mutex = $null
$locked = $false
try {
    $programFiles = [Environment]::GetFolderPath('ProgramFiles')
    $root = Get-SafeLitePath $programFiles 'Huawei\PCManager'
    $stateRoot = Get-SafeLitePath $programFiles 'FlowPCManagerLite'
    $manager = Get-SafeLitePath $root 'PCManager.exe'
    if (!(Test-Path -LiteralPath $manager -PathType Leaf)) {
        throw '默认目录中没有已安装的华为电脑管家。请先从华为官方渠道安装支持的版本。'
    }
    $signature = Get-AuthenticodeSignature -LiteralPath $manager
    if ($signature.Status -ne 'Valid' -or !$signature.SignerCertificate -or
        $signature.SignerCertificate.GetNameInfo([Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false) -notmatch '(?i)^Huawei(?: Device| Technologies)?\b') {
        throw '华为电脑管家程序签名未通过检查。'
    }
    $uninstallKeys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'
    )
    $record = foreach ($key in $uninstallKeys) {
        Get-ChildItem -LiteralPath $key -ErrorAction SilentlyContinue | ForEach-Object {
            $reg = Get-ItemProperty -LiteralPath $_.PSPath -ErrorAction SilentlyContinue
            if ($reg.Publisher -match '(?i)^Huawei\b' -and $reg.DisplayName -match '(?i)^华为电脑管家|^Huawei\s+PC\s*Manager' -and
                (!$reg.InstallLocation -or $reg.InstallLocation.Trim(' ', '"').TrimEnd('\') -eq $root)) { $reg }
        }
    }
    $versions = @($record.DisplayVersion | Where-Object { $_ } | Sort-Object -Unique)
    if ($versions.Count -ne 1 -or $versions[0] -ne '14.0.7.310') {
        throw ('只支持官方电脑管家 14.0.7.310。当前登记版本为 ' + ($versions -join ', '))
    }
    if ($Mode -ne 'Check') {
        if (Get-Process -Name PCManager,HwSettings,HwMirror,HwExScreen -ErrorAction SilentlyContinue) {
            throw '请退出电脑管家、设置中心和当前协同窗口后重试。'
        }
        $mutex = [Threading.Mutex]::new($false, 'Global\FlowPCManagerLiteSetup')
        try { $locked = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
        if (!$locked) { throw '已有 Lite 安装或还原操作正在执行。' }
    }
    Invoke-LiteSetupOperation -Root $root -StateRoot $stateRoot -Mode $Mode
    if ($Mode -ne 'Check') { Write-Host '请重新打开电脑管家查看效果。' -ForegroundColor Green }
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    $result = 1
} finally {
    if ($mutex) {
        if ($locked) { $mutex.ReleaseMutex() }
        $mutex.Dispose()
    }
    if ($Mode -ne 'Check' -and ![Console]::IsInputRedirected) { [void](Read-Host '按 Enter 关闭') }
}
exit $result
