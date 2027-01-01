$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\ClientIntegrity.ps1')
. (Join-Path $PSScriptRoot '..\tools\New-ClientIntegrityManifest.ps1')
function Expect-Refusal {
    param([scriptblock] $Action)
    $refused = $false
    try { & $Action | Out-Null } catch { $refused = $true }
    if (-not $refused) { throw 'Expected security refusal, but the operation succeeded.' }
}
$root = Join-Path ([IO.Path]::GetTempPath()) ('eco-security-' + [Guid]::NewGuid().ToString('N'))
$reference = Join-Path $root "trusted reference 'quoted' & space"
$client = Join-Path $root 'workspace\eco_jp'
$offline = Join-Path $root 'workspace\offline'
$manifest = Join-Path $offline 'security\client-integrity.local.json'
[void](New-Item -ItemType Directory -Force -Path $reference, $client, (Join-Path $offline 'security'))
try {
    # These are plain text dummy files, never executable client software.
    foreach ($name in @('eco.exe', 'eco_launch.exe', 'helper.dll')) {
        [IO.File]::WriteAllText((Join-Path $reference $name), ('test fixture ' + $name))
        Copy-Item -LiteralPath (Join-Path $reference $name) -Destination $client
    }
    function Test-OfflineAdministrator { $false }
    Expect-Refusal { Assert-OfflineClientIntegrity -ClientRoot $client -ManifestPath $manifest }
    Expect-Refusal { New-OfflineClientIntegrityManifest -TrustedReferenceRoot $reference -Provenance 'Synthetic test fixture' -OfflineRoot $offline }
    if (Test-Path -LiteralPath $manifest) { throw 'No automatic trust baseline is allowed.' }
    Expect-Refusal { New-OfflineClientIntegrityManifest -TrustedReferenceRoot $client -Provenance 'Untrusted live client' -AcknowledgeTrustedSource -OfflineRoot $offline }
    New-OfflineClientIntegrityManifest -TrustedReferenceRoot $reference -Provenance 'Synthetic test fixture, not ECO binaries' -AcknowledgeTrustedSource -OfflineRoot $offline | Out-Null
    $originalManifest = [IO.File]::ReadAllText($manifest)
    Assert-OfflineClientIntegrity -ClientRoot $client -ManifestPath $manifest
    Expect-Refusal { New-OfflineClientIntegrityManifest -TrustedReferenceRoot $reference -Provenance 'overwrite attempt' -AcknowledgeTrustedSource -OfflineRoot $offline }
    if ([IO.File]::ReadAllText($manifest) -cne $originalManifest) { throw 'Trust baseline was overwritten.' }
    [IO.File]::AppendAllText((Join-Path $client 'eco.exe'), 'changed')
    Expect-Refusal { Assert-OfflineClientIntegrity -ClientRoot $client -ManifestPath $manifest }
    Copy-Item -LiteralPath (Join-Path $reference 'eco.exe') -Destination $client -Force
    [IO.File]::WriteAllText((Join-Path $client 'extra.dll'), 'unexpected code')
    Expect-Refusal { Assert-OfflineClientIntegrity -ClientRoot $client -ManifestPath $manifest }
    Remove-Item -LiteralPath (Join-Path $client 'extra.dll')
    [IO.File]::WriteAllText((Join-Path $client 'hidden.dat'), 'MZ disguised PE fixture')
    Expect-Refusal { Assert-OfflineClientIntegrity -ClientRoot $client -ManifestPath $manifest }
    Remove-Item -LiteralPath (Join-Path $client 'hidden.dat')
    Remove-Item -LiteralPath (Join-Path $client 'helper.dll')
    Expect-Refusal { Assert-OfflineClientIntegrity -ClientRoot $client -ManifestPath $manifest }
    Copy-Item -LiteralPath (Join-Path $reference 'helper.dll') -Destination $client
    foreach ($bad in @('../eco.exe', '/eco.exe', 'sub/../../eco.exe', 'eco.exe:stream', 'eco.exe ', 'sub\eco.exe')) {
        $object = $originalManifest | ConvertFrom-Json
        $object.files[0].path = $bad
        [IO.File]::WriteAllText($manifest, ($object | ConvertTo-Json -Depth 5))
        Expect-Refusal { Assert-OfflineClientIntegrity -ClientRoot $client -ManifestPath $manifest }
    }
    $object = $originalManifest | ConvertFrom-Json
    $object.files += $object.files[0]
    [IO.File]::WriteAllText($manifest, ($object | ConvertTo-Json -Depth 5))
    Expect-Refusal { Assert-OfflineClientIntegrity -ClientRoot $client -ManifestPath $manifest }
    [IO.File]::WriteAllText($manifest, $originalManifest)
    $link = Join-Path $client 'linked'
    $linkType = if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) { 'Junction' } else { 'SymbolicLink' }
    $null = New-Item -ItemType $linkType -Path $link -Target $reference
    Expect-Refusal { Assert-OfflineClientIntegrity -ClientRoot $client -ManifestPath $manifest }
    Expect-Refusal { Assert-OfflineSafePath -Root $client -Path (Join-Path $link 'missing.txt') -AllowMissing }
    # Remove only the junction/link, not its target.
    [IO.Directory]::Delete($link)
    Assert-OfflineClientIntegrity -ClientRoot $client -ManifestPath $manifest
    Expect-Refusal { Assert-OfflineSafePath -Root $client -Path (Join-Path $root 'outside.txt') -AllowMissing }
    function Test-OfflineAdministrator { $true }
    Expect-Refusal { Assert-OfflineStandardUser }
    'Client integrity checks passed: explicit trust, separate reference, no overwrite, missing/added/modified code, disguised PE, unsafe paths, duplicates, links, and elevated launch.'
} finally { Remove-Item -LiteralPath $root -Recurse -Force }
foreach ($kind in @('Network', 'Removable', 'Unknown', 'NoRootDirectory', 'CDRom', 'Ram')) {
    if (Test-OfflineSupportedDriveType $kind) { throw 'Unsafe/non-fixed volume type accepted.' }
}
if (-not (Test-OfflineSupportedDriveType 'Fixed')) { throw 'Fixed local disk should be supported.' }
