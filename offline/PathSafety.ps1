function Test-OfflineSupportedDriveType {
    param($DriveType)
    [string]$DriveType -eq 'Fixed'
}

# Local-path containment, not a sandbox against a hostile process running as this user.
function Assert-OfflineSafePath {
    param([Parameter(Mandatory)][string] $Root, [Parameter(Mandatory)][string] $Path,
        [switch] $AllowMissing)
    $rootPath = [IO.Path]::GetFullPath($Root).TrimEnd([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar)
    $full = [IO.Path]::GetFullPath($Path)
    if ($full.StartsWith('\\') -or $rootPath.StartsWith('\\') -or
        ($full -ne $rootPath -and -not $full.StartsWith($rootPath + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase))) {
        throw 'Path must be on a local disk inside the expected folder.'
    }
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        $drive = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($full))
        if (-not (Test-OfflineSupportedDriveType $drive.DriveType)) {
            throw 'Use a fixed local disk, not a mapped/network/removable drive.'
        }
    }
    # Walk ancestors too: Resolve-Path alone does not reject Windows junctions.
    $current = $full
    while ($current) {
        $item = $null
        try { $item = Get-Item -LiteralPath $current -Force -ErrorAction Stop }
        catch { if ($_.CategoryInfo.Category -ne [Management.Automation.ErrorCategory]::ObjectNotFound) { throw } }
        if ($null -ne $item) {
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "Symbolic links and reparse points are not supported: $current"
            }
        } elseif ($current -eq $full -and -not $AllowMissing) {
            throw "Required path does not exist: $full"
        }
        $parent = [IO.Path]::GetDirectoryName($current)
        if ($parent -eq $current) { break }
        $current = $parent
    }
    $full
}

function Test-OfflineAdministrator {
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { return $false }
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    try {
        $principal = [Security.Principal.WindowsPrincipal]::new($identity)
        $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } finally { $identity.Dispose() }
}

function Assert-OfflineStandardUser {
    if (Test-OfflineAdministrator) {
        $script:ElevatedLaunchRejected = $true
        throw 'Do not run the game as Administrator. Close this window and start Eco Reborn normally. Only firewall repair needs UAC.'
    }
}
