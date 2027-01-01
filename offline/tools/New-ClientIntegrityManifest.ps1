<#
Creates a LOCAL manifest from an independently trusted REFERENCE copy, not the playable eco_jp.
Does not download, copy, certify, or run the client. See ../security/README.md first.
#>
[CmdletBinding()]
param(
    [string] $TrustedReferenceRoot,
    [ValidateNotNullOrEmpty()][string] $Provenance,
    [switch] $AcknowledgeTrustedSource
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\ClientIntegrity.ps1')
function New-OfflineClientIntegrityManifest {
    param([Parameter(Mandatory)][string] $TrustedReferenceRoot,
        [Parameter(Mandatory)][string] $Provenance, [switch] $AcknowledgeTrustedSource,
        [string] $OfflineRoot = ([IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))))
Assert-OfflineStandardUser
if (-not $AcknowledgeTrustedSource -or [string]::IsNullOrWhiteSpace($Provenance)) {
    throw 'Independently establish trust in the reference first, then explicitly acknowledge it. No manifest was written.'
}
$offline = [IO.Path]::GetFullPath($OfflineRoot)
$live = [IO.Path]::GetFullPath((Join-Path $offline '..\eco_jp'))
$reference = Assert-OfflineSafePath -Root $TrustedReferenceRoot -Path $TrustedReferenceRoot
if ($reference -eq $live -or $reference.StartsWith($live + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase) -or
    $live.StartsWith($reference + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Reference must be separate from the playable eco_jp tree. A hash of an unknown download is not a trusted reference.'
}
$directory = Assert-OfflineSafePath -Root $offline -Path (Join-Path $offline 'security')
$output = Assert-OfflineSafePath -Root $directory -Path (Join-Path $directory 'client-integrity.local.json') -AllowMissing
$files = @(Get-OfflineClientCodeFiles -Root $reference | Sort-Object Path | ForEach-Object {
    [ordered]@{ path = $_.Path; sha256 = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() }
})
$manifest = [ordered]@{ schemaVersion = 1; scope = 'client-executable-content'; trustAcknowledged = $true
    provenance = $Provenance; files = $files }
# CreateNew refuses to overwrite an established trust baseline, even on error/retry.
$stream = [IO.File]::Open($output, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
try {
    $bytes = [Text.UTF8Encoding]::new($false).GetBytes(($manifest | ConvertTo-Json -Depth 5))
    $stream.Write($bytes, 0, $bytes.Length)
} finally { $stream.Dispose() }
try { Assert-OfflineClientIntegrity -ClientRoot $reference -ManifestPath $output }
catch { Remove-Item -LiteralPath $output -Force; throw }
Write-Output 'Local reference manifest created. No client was launched or certified safe. Keep the reference and manifest protected from edits.'

}
if ($MyInvocation.InvocationName -ne '.') {
    New-OfflineClientIntegrityManifest -TrustedReferenceRoot $TrustedReferenceRoot -Provenance $Provenance -AcknowledgeTrustedSource:$AcknowledgeTrustedSource
}
