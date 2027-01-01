[CmdletBinding()]
param([string] $ClientRoot = (Join-Path $PSScriptRoot '..\..\eco_jp'))

# Builds the English table archive from the reviewed batches and installs it into the client.
# The originals are copied to offline/backups/english-<time> first; copy them back to undo.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\ClientIntegrity.ps1')
Assert-OfflineStandardUser
$offline = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$expectedClient = [IO.Path]::GetFullPath((Join-Path $offline '..\eco_jp'))
$ClientRoot = Assert-OfflineSafePath -Root $expectedClient -Path $ClientRoot
if ($ClientRoot -ne $expectedClient) { throw 'Only the workspace eco_jp client can be patched.' }
Assert-OfflineClientIntegrity -ClientRoot $ClientRoot
$xls = Join-Path $ClientRoot 'data\xls'
$stamp = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [Guid]::NewGuid().ToString('N')
$build = Join-Path $offline "translations\build\english-$stamp"
$backup = Join-Path $offline "backups\english-$stamp"

foreach ($path in @($xls, $build, $backup, (Join-Path $offline 'target'))) {
    $null = Assert-OfflineSafePath -Root (Split-Path $offline) -Path $path -AllowMissing
}
foreach ($name in @('table.hed', 'table.dat')) { $null = Assert-OfflineSafePath -Root $ClientRoot -Path (Join-Path $xls $name) }

if (Get-Process -Name eco -ErrorAction SilentlyContinue) { throw 'Close the game first.' }
$exporter = Join-Path $offline 'target\export-client-text.exe'
$null = Assert-OfflineSafePath -Root $offline -Path $exporter -AllowMissing
[void](New-Item -ItemType Directory -Force -Path (Join-Path $offline 'target'))
# Rebuild our small source tool rather than trust an old executable found in target/.
& rustc --edition=2021 -O (Join-Path $PSScriptRoot 'Export-ClientText.rs') -o $exporter
if ($LASTEXITCODE -ne 0) { throw 'Could not compile Export-ClientText.rs (is Rust installed?).' }

$batches = Get-Content -Raw (Join-Path $offline 'translations\reviewed-batches.json') | ConvertFrom-Json
$inputs = @($batches.files | ForEach-Object { Join-Path (Split-Path $offline) $_.path })
$inputs += Join-Path $offline 'translations\font-overrides.jsonl'
$arguments = @((Join-Path $PSScriptRoot 'Build-EnglishUi.py'), $ClientRoot, '--output', $build)
foreach ($file in $inputs) { $arguments += '--translations'; $arguments += $file }
& python @arguments
if ($LASTEXITCODE -ne 0) { throw 'The English build failed; the client was not changed.' }

New-Item -ItemType Directory -Path $backup | Out-Null
# Validate and back up BOTH originals before the first client write.
$readOnly = @{}
foreach ($name in @('table.hed', 'table.dat')) {
    $target = Assert-OfflineSafePath -Root $ClientRoot -Path (Join-Path $xls $name)
    $source = Assert-OfflineSafePath -Root $offline -Path (Join-Path $build $name)
    $readOnly[$name] = (Get-Item -LiteralPath $target).IsReadOnly
    Copy-Item -LiteralPath $target -Destination $backup -ErrorAction Stop
}
try {
    foreach ($name in @('table.hed', 'table.dat')) {
        $target = Join-Path $xls $name
        Set-ItemProperty -LiteralPath $target -Name IsReadOnly -Value $false
        Copy-Item -LiteralPath (Join-Path $build $name) -Destination $target -Force -ErrorAction Stop
    }
} catch {
    $failure = $_.Exception.Message
    $rollbackFailures = @()
    foreach ($name in @('table.hed', 'table.dat')) {
        try {
            $target = Join-Path $xls $name
            Set-ItemProperty -LiteralPath $target -Name IsReadOnly -Value $false
            Copy-Item -LiteralPath (Join-Path $backup $name) -Destination $target -Force -ErrorAction Stop
        } catch { $rollbackFailures += $name }
    }
    if ($rollbackFailures.Count) { throw "Patch failed ($failure). Restore BOTH files manually from $backup before playing. Rollback failed for: $($rollbackFailures -join ', ')" }
    throw "Patch failed; both originals were restored. Backup remains at $backup. $failure"
} finally {
    foreach ($name in @('table.hed', 'table.dat')) {
        Set-ItemProperty -LiteralPath (Join-Path $xls $name) -Name IsReadOnly -Value $readOnly[$name]
    }
}
Write-Host "English installed. Originals backed up to $backup"
