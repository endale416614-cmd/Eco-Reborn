[CmdletBinding()]
param([switch] $Elevated)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'PathSafety.ps1')

function Get-OfflineRepairChildArguments {
    param([Parameter(Mandatory)][string] $ScriptPath)
    '-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "' + $ScriptPath + '" -Elevated'
}

function Get-OfflineRepairExitCode {
    param([string] $Message = '')
    if ($Message -match '(?i)Administrator approval was not granted|Only firewall repair requires Administrator|canceled by the user') { return 10 }
    if ($Message -match '(?i)client integrity|manifest|Client executable content|unapproved executable content|Unsupported client filename') { return 12 }
    if ($Message -match '(?i)fixed local disk|local disk inside the expected folder|Symbolic links and reparse points|Required path does not exist|Required application executable was not found|Executable path is outside') { return 11 }
    if ($Message -match '(?i)Every Windows Firewall profile must already be enabled|Windows Firewall cmdlets are unavailable|This script requires Windows') { return 13 }
    if ($Message -match '(?i)Unrecognized rule in managed isolation group|non-local policy rule|Conflicting firewall rule name|earlier staged repair has been changed') { return 14 }
    if ($Message -match '(?i)Staged repair did not become effective|Repair is incomplete|Final isolation verification failed') { return 15 }
    return 1
}

function Get-OfflineRepairExitMessage {
    param([Parameter(Mandatory)][int] $ExitCode)
    switch ($ExitCode) {
        0 { 'Offline isolation repaired and verified. Global firewall and Defender settings were not changed.' }
        10 { 'Isolation repair failed (exit code 10): Administrator approval was not granted. Existing or staged blocking rules may remain. Do not launch until Status passes.' }
        11 { 'Isolation repair failed (exit code 11): Unsafe path or missing required executable. Ensure the workspace is on a fixed local disk without reparse points and required binaries exist. Do not launch until Status passes.' }
        12 { 'Isolation repair failed (exit code 12): Client integrity verification or manifest check failed. Verify eco_jp against your trusted reference manifest; do not re-baseline a mismatched copy. Do not launch until Status passes.' }
        13 { 'Isolation repair failed (exit code 13): Windows Firewall profiles must all be enabled and cmdlets available (Domain, Private, Public; no disabled interfaces or disallowed local rules). Global settings were not changed. Do not launch until Status passes.' }
        14 { 'Isolation repair failed (exit code 14): Conflicting, unrecognized, non-local policy, or altered staged firewall rule detected. Inspect Windows Firewall rules; no rules were removed. Do not launch until Status passes.' }
        15 { 'Isolation repair failed (exit code 15): ActiveStore firewall rule enforcement or staged verification failed. Existing or staged blocking rules remain active. Do not launch until Status passes.' }
        default { "Isolation repair failed (exit code $ExitCode): Elevated repair did not complete. Existing or staged blocking rules may remain. Do not launch until Status passes." }
    }
}

function Invoke-OfflineRepairEntry {
    [CmdletBinding()]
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
            $message = Get-OfflineRepairExitMessage -ExitCode $child.ExitCode
            if ($child.ExitCode -eq 0) {
                Write-Output $message
                return 0
            }
            $PSCmdlet.WriteError([Management.Automation.ErrorRecord]::new(
                [InvalidOperationException]::new($message), 'IsolationRepairElevatedFailure',
                [Management.Automation.ErrorCategory]::NotSpecified, $null))
            return $child.ExitCode
        }
        . $scriptPath
        Invoke-OfflineIsolation -SelectedAction Repair
        return 0
    } catch {
        $code = Get-OfflineRepairExitCode -Message $_.Exception.Message
        $failure = "Isolation repair failed (exit code $code): $($_.Exception.Message) Existing or staged blocking rules may remain. Do not launch until Status passes."
        $PSCmdlet.WriteError([Management.Automation.ErrorRecord]::new(
            [InvalidOperationException]::new($failure), 'IsolationRepairFailure',
            [Management.Automation.ErrorCategory]::NotSpecified, $null))
        return $code
    }
}

if ($MyInvocation.InvocationName -ne '.') {
    exit (Invoke-OfflineRepairEntry -Elevated:$Elevated)
}
