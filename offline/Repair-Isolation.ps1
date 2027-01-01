[CmdletBinding()]
param([switch] $Elevated)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'PathSafety.ps1')
try {
    $root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
    $self = Assert-OfflineSafePath -Root $root -Path $PSCommandPath
    $scriptPath = Assert-OfflineSafePath -Root $root -Path (Join-Path $PSScriptRoot 'Set-RebornIsolation.ps1')
    if (-not (Test-OfflineAdministrator)) {
        if ($Elevated) { throw 'Administrator approval was not granted.' }
        # Pass a quoted -File argument, NOT a path interpolated into PowerShell source code.
        # Windows filenames cannot contain a double quote; apostrophes/&/spaces stay literal.
        $powershell = Join-Path ([Environment]::GetFolderPath('System')) 'WindowsPowerShell\v1.0\powershell.exe'
        $child = Start-Process -FilePath $powershell -ArgumentList ('-NoProfile -NonInteractive -File "' + $self + '" -Elevated') -Verb RunAs -Wait -PassThru
        exit $child.ExitCode
    }
    . $scriptPath
    Invoke-OfflineIsolation -SelectedAction Repair
    exit 0
} catch {
    Write-Error ('Isolation repair failed: ' + $_.Exception.Message + ' Existing or staged blocking rules may remain. Do not launch until Status passes.')
    exit 1
}
