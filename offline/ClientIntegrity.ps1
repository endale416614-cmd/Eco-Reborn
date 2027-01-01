# Verifies executable content against an independently trusted, local reference manifest.
# Hash agreement is NOT proof of publisher authenticity or absence of malware.
. (Join-Path $PSScriptRoot 'PathSafety.ps1')

function Get-OfflineClientCodeFiles {
    param([Parameter(Mandatory)][string] $Root)
    $rootPath = (Assert-OfflineSafePath -Root $Root -Path $Root).TrimEnd([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar)
    $pending = [Collections.Generic.Stack[string]]::new()
    $pending.Push($rootPath)
    while ($pending.Count) {
        $directory = $pending.Pop()
        foreach ($entry in @(Get-ChildItem -LiteralPath $directory -Force -ErrorAction Stop)) {
            $null = Assert-OfflineSafePath -Root $rootPath -Path $entry.FullName
            if ($entry.PSIsContainer) { $pending.Push($entry.FullName); continue }
            $relative = $entry.FullName.Substring($rootPath.Length + 1).Replace('\', '/')
            if ($relative -match '(^|/)([^/]*[. ]|con|prn|aux|nul|com[1-9]|lpt[1-9])($|/)' -or $relative -match '[:\x00-\x1f]') {
                throw 'Unsupported client filename.'
            }
            $isCode = $entry.Extension -match '^\.(exe|dll|ocx|drv|cpl|scr|com|sys|asi|pyd|bat|cmd|ps1|psm1|vbs|vbe|js|jse|wsf|wsh|hta|msi|msp|msix)$'
            # Also include PE files without a conventional extension. Never load/execute them.
            $stream = [IO.File]::Open($entry.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
            try { $isPE = ($stream.ReadByte() -eq 77 -and $stream.ReadByte() -eq 90) }
            finally { $stream.Dispose() }
            if ($isCode -or $isPE) {
                [pscustomobject]@{ Path = $relative; FullName = $entry.FullName }
            }
        }
    }
}

function Assert-OfflineClientIntegrity {
    param([Parameter(Mandatory)][string] $ClientRoot,
        [string] $ManifestPath = (Join-Path $PSScriptRoot 'security\client-integrity.local.json'))
    $null = Assert-OfflineSafePath -Root $ClientRoot -Path $ClientRoot
    $null = Assert-OfflineSafePath -Root (Split-Path -Parent $ManifestPath) -Path $ManifestPath
    $info = Get-Item -LiteralPath $ManifestPath -Force -ErrorAction Stop
    if ($info.Length -gt 4MB) { throw 'Client integrity manifest is too large.' }
    try { $manifest = [IO.File]::ReadAllText($ManifestPath) | ConvertFrom-Json -ErrorAction Stop }
    catch { throw 'Invalid client integrity manifest JSON.' }
    if ($manifest.schemaVersion -ne 1 -or $manifest.scope -cne 'client-executable-content' -or
        $manifest.trustAcknowledged -isnot [bool] -or $manifest.trustAcknowledged -ne $true -or $manifest.provenance -isnot [string] -or
        [string]::IsNullOrWhiteSpace($manifest.provenance) -or $manifest.files -isnot [array] -or
        $manifest.files.Count -lt 2 -or $manifest.files.Count -gt 10000) {
        throw 'A trusted-reference client integrity manifest is required. Read offline/security/README.md. No client will be started.'
    }
    $expected = @{}
    foreach ($file in $manifest.files) {
        if ($file.path -isnot [string] -or $file.sha256 -isnot [string] -or
            $file.sha256 -cnotmatch '^[a-fA-F0-9]{64}$' -or
            $file.path -match '(^/|\\|:|[\x00-\x1f]|(^|/)\.\.?(/|$)|(^|/)[^/]*[. ](/|$))' -or
            [string]::IsNullOrWhiteSpace($file.path) -or $expected.ContainsKey($file.path)) {
            throw 'Manifest contains an unsafe path, duplicate entry, or invalid SHA256.'
        }
        $expected[$file.path] = $file.sha256
    }
    if (-not $expected.ContainsKey('eco.exe') -or -not $expected.ContainsKey('eco_launch.exe')) {
        throw 'Manifest must cover eco.exe and eco_launch.exe.'
    }
    $actual = @(Get-OfflineClientCodeFiles -Root $ClientRoot)
    if ($actual.Count -ne $expected.Count) { throw 'Client executable content was added or removed. Do not launch; compare with your trusted reference.' }
    foreach ($file in $actual) {
        if (-not $expected.ContainsKey($file.Path)) { throw 'Client contains unapproved executable content.' }
        $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256 -ErrorAction Stop).Hash
        if ($hash -ine $expected[$file.Path]) { throw "Client integrity mismatch: $($file.Path). Restore from your trusted source; do not re-baseline this copy." }
    }
}
