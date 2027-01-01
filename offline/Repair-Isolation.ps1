[CmdletBinding()]
param([switch] $Elevated)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'PathSafety.ps1')

function Get-OfflineRepairChildArguments {
    param([Parameter(Mandatory)][string] $ScriptPath)
    '-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "' + $ScriptPath + '" -Elevated'
}

function Invoke-OfflineRepairEntry {
    param([switch] $Elevated, [string] $SelfPath = $PSCommandPath)
    try {
        $root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
        $self = Assert-OfflineSafePath -Root $root -Path $SelfPath
        $scriptPath = Assert-OfflineSafePath -Root $root -Path (Join-Path $PSScriptRoot 'Set-RebornIsolation.ps1')
        if (-not (Test-OfflineAdministrator)) {
            if ($Elevated) { throw 'Administrator approval was not granted.' }
            # Pass a quoted -File argument, NOT a path interpolated into PowerShell source code.
            # Windows filenames cannot contain a double quote; apostrophes/&/spaces stay literal.
            $powershell = Join-Path ([Environment]::GetFolderPath('System')) 'WindowsPowerShell\v1.0\powershell.exe'
            $arguments = Get-OfflineRepairChildArguments -ScriptPath $self
            $child = Start-Process -FilePath $powershell -ArgumentList $arguments -Verb RunAs -Wait -PassThru
            return $child.ExitCode
        }
        . $scriptPath
        Invoke-OfflineIsolation -SelectedAction Repair
        return 0
    } catch {
        Write-Error ('Isolation repair failed: ' + $_.Exception.Message + ' Existing or staged blocking rules may remain. Do not launch until Status passes.')
        return 1
    }
}

if ($MyInvocation.InvocationName -ne '.') {
    exit (Invoke-OfflineRepairEntry -Elevated:$Elevated)
}
