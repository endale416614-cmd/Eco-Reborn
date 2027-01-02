[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('Enable', 'Repair', 'Disable', 'Status')]
    [string] $Action = 'Status'
)

. (Join-Path $PSScriptRoot 'PathSafety.ps1')
. (Join-Path $PSScriptRoot 'ClientIntegrity.ps1')

$script:RuleGroup = 'Eco Reborn Isolation (managed by Set-RebornIsolation.ps1)'
$script:StagingGroup = $script:RuleGroup + ' [staged repair]'
# Legacy rules are never deleted automatically; inspect them separately in Windows Firewall.
$script:RemoteRanges = @(
    '0.0.0.0-126.255.255.255',
    '128.0.0.0-255.255.255.255',
    '::2-ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff'
)

function Get-OfflineInstallPaths {
    # Fixed names also allow explicit uninstall when client/build files were removed.
    $root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
    @('eco_jp/eco.exe', 'eco_jp/eco_launch.exe', 'offline/target/debug/eco-reborn.exe', 'offline/target/release/eco-reborn.exe') |
        ForEach-Object { [IO.Path]::GetFullPath((Join-Path $root $_)) }
}

function Select-OfflineInstallRules {
    param([object[]] $Rules, [string[]] $Paths)
    foreach ($rule in @($Rules | Where-Object { $_.Group -in @($script:RuleGroup, $script:StagingGroup) })) {
        $app = Get-NetFirewallApplicationFilter -AssociatedNetFirewallRule $rule -ErrorAction Stop
        if ($app.Program -in $Paths) { $rule }
    }
}

function Get-OfflineAppPaths {
    $root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
    $jpDir = Join-Path $root 'eco_jp'
    $paths = @((Join-Path $jpDir 'eco.exe'), (Join-Path $jpDir 'eco_launch.exe'))
    foreach ($configuration in @('debug', 'release')) {
        $optional = Join-Path $PSScriptRoot "target\$configuration\eco-reborn.exe"
        if (Test-Path -LiteralPath $optional -PathType Leaf) { $paths += $optional }
    }

    Assert-OfflineClientIntegrity -ClientRoot $jpDir
    foreach ($path in $paths) {
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
            throw "Required application executable was not found: $path"
        }
        $resolved = Assert-OfflineSafePath -Root $root -Path $path
        if ([IO.Path]::GetExtension($resolved) -ne '.exe' -or
            -not $resolved.StartsWith($root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Executable path is outside the expected workspace or is not an .exe: $resolved"
        }
        $resolved
    }
}

function Get-OfflineFirewallPlan {
    param([string[]] $Paths)
    foreach ($path in $Paths) {
        $normalizedPath = [IO.Path]::GetFullPath($path).ToUpperInvariant()
        $hash = [Security.Cryptography.SHA256]::Create()
        try { $pathId = ([BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($normalizedPath))).Replace('-', '').Substring(0, 12)) }
        finally { $hash.Dispose() }
        foreach ($direction in @('Inbound', 'Outbound')) {
            [pscustomobject]@{
                Name          = 'EcoReborn_' + $pathId + '_' + $direction
                Group         = $script:RuleGroup
                Program       = $path
                Direction     = $direction
                Action        = 'Block'
                Profile       = 'Any'
                Protocol      = 'Any'
                RemoteAddress = $script:RemoteRanges
            }
        }
    }
}

function Test-IsAdministrator { Test-OfflineAdministrator }

function Test-RuleMatchesPlan {
    param($Rule, $Plan, $ApplicationFilter, $AddressFilter, $PortFilter)
    $Rule.Enabled -eq 'True' -and $Rule.Action -eq 'Block' -and
        $Rule.Direction -eq $Plan.Direction -and $Rule.Profile -eq 'Any' -and
        $ApplicationFilter.Program -eq $Plan.Program -and
        @($AddressFilter.LocalAddress).Count -eq 1 -and @($AddressFilter.LocalAddress)[0] -eq 'Any' -and
        $AddressFilter.RemoteAddress.Count -eq $Plan.RemoteAddress.Count -and
        (@($AddressFilter.RemoteAddress | Sort-Object) -join ',') -eq (@($Plan.RemoteAddress | Sort-Object) -join ',') -and
        $PortFilter.Protocol -eq 'Any' -and $PortFilter.LocalPort -eq 'Any' -and $PortFilter.RemotePort -eq 'Any'
}

function Test-OfflineRuleNames {
    param([object[]] $Rules, [object[]] $Plan)
    if ($Rules.Count -ne $Plan.Count) { return $false }
    foreach ($entry in $Plan) {
        $matches = @($Rules | Where-Object { $_.Name -eq $entry.Name -and $_.Group -eq $entry.Group })
        if ($matches.Count -ne 1) { return $false }
    }
    return $true
}

function Test-OfflineProfilesEnabled {
    param([object[]] $Profiles)
    if ($Profiles.Count -ne 3) { return $false }
    foreach ($name in @('Domain', 'Private', 'Public')) {
        $matches = @($Profiles | Where-Object Name -eq $name)
        if ($matches.Count -ne 1 -or $matches[0].Enabled -ne 'True') { return $false }
        if ([string]$matches[0].AllowLocalFirewallRules -notin @('True', 'NotConfigured')) { return $false }
        $disabled = @($matches[0].DisabledInterfaceAliases | Where-Object { $_ -and $_ -ne 'NotConfigured' })
        if ($disabled.Count) { return $false }
    }
    return $true
}

function Test-OfflineRuleEnforced {
    param($Rule)
    # MSFT_NetFirewallRule ActiveStore: Enforced/Full=1, ProfileInactive/InactiveProfile=5.
    # ProfileInactive is valid for Profile=Any rules only alongside an enforcing status
    # (and Assert-OfflineProfilesEnabled separately requires all three profiles enabled).
    # Empty, null, unknown, disabled, disallowed, or optimized-out statuses fail closed.
    if ($null -eq $Rule -or $null -eq $Rule.EnforcementStatus) { return $false }
    $statuses = @($Rule.EnforcementStatus)
    if ($statuses.Count -eq 0) { return $false }
    $enforcing = @('1', 'Full', 'Enforced')
    $inactiveProfile = @('5', 'ProfileInactive', 'InactiveProfile')
    $hasEnforcing = $false
    foreach ($status in $statuses) {
        if ($null -eq $status) { return $false }
        $text = [string]$status
        if ($text -cin $enforcing) {
            $hasEnforcing = $true
        } elseif ($text -cnotin $inactiveProfile) {
            return $false
        }
    }
    return $hasEnforcing
}

function Test-OfflineRuleSet {
    param([object[]] $Rules, [object[]] $Plan)
    if (-not (Test-OfflineRuleNames -Rules $Rules -Plan $Plan)) { return $false }
    foreach ($entry in $Plan) {
        $matches = @($Rules | Where-Object { $_.Name -eq $entry.Name })
        if ($matches.Count -ne 1 -or $matches[0].Group -ne $entry.Group) { return $false }
        if (-not (Test-OfflineRuleEnforced $matches[0])) { return $false }
        $app = Get-NetFirewallApplicationFilter -AssociatedNetFirewallRule $matches[0] -ErrorAction Stop
        $address = Get-NetFirewallAddressFilter -AssociatedNetFirewallRule $matches[0] -ErrorAction Stop
        $port = Get-NetFirewallPortFilter -AssociatedNetFirewallRule $matches[0] -ErrorAction Stop
        $interface = Get-NetFirewallInterfaceFilter -AssociatedNetFirewallRule $matches[0] -ErrorAction Stop
        $interfaceType = Get-NetFirewallInterfaceTypeFilter -AssociatedNetFirewallRule $matches[0] -ErrorAction Stop
        $service = Get-NetFirewallServiceFilter -AssociatedNetFirewallRule $matches[0] -ErrorAction Stop
        if (@($interface.InterfaceAlias).Count -ne 1 -or @($interface.InterfaceAlias)[0] -ne 'Any' -or
            $interfaceType.InterfaceType -ne 'Any' -or $service.Service -ne 'Any') { return $false }
        if (-not (Test-RuleMatchesPlan $matches[0] $entry $app $address $port)) { return $false }
    }
    return $true
}

function Get-OfflineOwnedRules {
    param([object[]] $Rules)
    # A group label alone is not proof of ownership. Require our exact path-derived name.
    foreach ($rule in @($Rules | Where-Object { $_.Group -in @($script:RuleGroup, $script:StagingGroup) })) {
        $app = Get-NetFirewallApplicationFilter -AssociatedNetFirewallRule $rule -ErrorAction Stop
        if ([string]::IsNullOrWhiteSpace($app.Program) -or $app.Program -eq 'Any') { throw 'Unrecognized rule in managed isolation group; no rules were changed.' }
        $expected = @(Get-OfflineFirewallPlan -Paths @($app.Program) | Where-Object Direction -eq $rule.Direction)
        $suffix = if ($rule.Group -eq $script:StagingGroup) { '_Staged' } else { '' }
        if ($expected.Count -ne 1 -or $rule.Name -cne ($expected[0].Name + $suffix)) {
            throw 'Unrecognized rule in managed isolation group; no rules were changed.'
        }
        $rule
    }
}

function Add-OfflinePlannedRule {
    param($Entry)
    New-NetFirewallRule -Name $Entry.Name -DisplayName ('Eco Reborn isolation: ' + [IO.Path]::GetFileName($Entry.Program) + ' ' + $Entry.Direction) `
        -Group $Entry.Group -Program $Entry.Program -Direction $Entry.Direction -Action Block `
        -Profile Any -Protocol Any -LocalAddress Any -InterfaceAlias Any -InterfaceType Any -Service Any -RemoteAddress $Entry.RemoteAddress -Enabled True -ErrorAction Stop | Out-Null
}

function Assert-OfflineProfilesEnabled {
    $profiles = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop)
    if (-not (Test-OfflineProfilesEnabled -Profiles $profiles)) {
        throw 'Every Windows Firewall profile must already be enabled. Global settings were not changed.'
    }
}

function Invoke-OfflineRepairPlan {
    param([object[]] $Plan)
    if (-not $Plan.Count) { throw 'Cannot repair an empty isolation plan.' }
    Assert-OfflineProfilesEnabled
    $persistent = @(Get-NetFirewallRule -PolicyStore PersistentStore -ErrorAction Stop)
    $active = @(Get-NetFirewallRule -PolicyStore ActiveStore -ErrorAction Stop)
    $owned = @(Get-OfflineOwnedRules -Rules @(Select-OfflineInstallRules -Rules $persistent -Paths $Plan.Program))
    $activeOwned = @(Get-OfflineOwnedRules -Rules @(Select-OfflineInstallRules -Rules $active -Paths $Plan.Program))
    # Refuse GPO/foreign conflicts rather than changing policy we do not own.
    foreach ($rule in $activeOwned) {
        if (@($owned | Where-Object { $_.Name -eq $rule.Name }).Count -ne 1) {
            throw 'Isolation includes a non-local policy rule. No rules were changed.'
        }
    }
    if (Test-OfflineRuleSet -Rules $activeOwned -Plan $Plan) {
        'Offline isolation is already complete and effective. No rules were changed.'
        return
    }
    $staged = @($Plan | ForEach-Object {
        $copy = $_ | Select-Object *
        $copy.Name += '_Staged'
        $copy.Group = $script:StagingGroup
        $copy
    })
    # Complete all conflict validation before the first mutation.
    foreach ($entry in @($Plan) + @($staged)) {
        $existing = @($active | Where-Object Name -eq $entry.Name)
        $local = @($persistent | Where-Object Name -eq $entry.Name)
        if ($existing.Count -gt 1 -or $local.Count -gt 1 -or
            @($existing | Where-Object Group -ne $entry.Group).Count -or
            @($local | Where-Object Group -ne $entry.Group).Count) {
            throw 'Conflicting firewall rule name. No rules were changed.'
        }
        if ($entry.Group -eq $script:StagingGroup -and $existing.Count -and
            -not (Test-OfflineRuleSet -Rules $existing -Plan @($entry))) {
            throw 'An earlier staged repair has been changed. Inspect it in Windows Firewall; no rules were changed.'
        }
    }
    # Establish a complete second block set BEFORE replacing/removing any original rules.
    foreach ($entry in $staged) {
        if (-not @($active | Where-Object Name -eq $entry.Name).Count) { Add-OfflinePlannedRule $entry }
    }
    $active = @(Get-NetFirewallRule -PolicyStore ActiveStore -ErrorAction Stop)
    $stagedActive = @($active | Where-Object { $_.Name -in $staged.Name })
    if (-not (Test-OfflineRuleSet -Rules $stagedActive -Plan $staged)) {
        throw 'Staged repair did not become effective. Original rules were retained; any added blocking rules were also retained.'
    }
    Assert-OfflineProfilesEnabled
    # Protection is now provided by the verified staged block set throughout replacement.
    foreach ($entry in $Plan) {
        $existing = @($active | Where-Object Name -eq $entry.Name)
        if ($existing.Count -and (Test-OfflineRuleSet -Rules $existing -Plan @($entry))) { continue }
        $local = @($owned | Where-Object Name -eq $entry.Name)
        if ($local.Count) { $local | Remove-NetFirewallRule -ErrorAction Stop }
        Add-OfflinePlannedRule $entry
    }
    $active = @(Get-NetFirewallRule -PolicyStore ActiveStore -ErrorAction Stop)
    $current = @($active | Where-Object { $_.Name -in $Plan.Name })
    if (-not (Test-OfflineRuleSet -Rules $current -Plan $Plan)) {
        throw 'Repair is incomplete. Staged blocking rules remain active; do not launch until Status passes.'
    }
    # Only known path-derived managed rules; never blanket-delete a group or legacy rules.
    $persistent = @(Get-NetFirewallRule -PolicyStore PersistentStore -ErrorAction Stop)
    $obsolete = @(Get-OfflineOwnedRules -Rules @(Select-OfflineInstallRules -Rules $persistent -Paths $Plan.Program) | Where-Object { $_.Name -notin $Plan.Name })
    if ($obsolete.Count) { $obsolete | Remove-NetFirewallRule -ErrorAction Stop }
    Assert-OfflineProfilesEnabled
    $active = @(Get-NetFirewallRule -PolicyStore ActiveStore -ErrorAction Stop)
    $final = @(Select-OfflineInstallRules -Rules $active -Paths $Plan.Program)
    if (-not (Test-OfflineRuleSet -Rules $final -Plan $Plan)) { throw 'Final isolation verification failed. Check Windows policy; do not launch.' }
    'Offline isolation repaired and verified. Global firewall and Defender settings were not changed.'
}

function Assert-OfflineFirewallPlatform {
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw 'This script requires Windows.' }
    if (-not (Get-Command Get-NetFirewallRule -ErrorAction SilentlyContinue)) { throw 'Windows Firewall cmdlets are unavailable.' }
}

function Assert-OfflineInstallStopped {
    $paths = @(Get-OfflineInstallPaths)
    foreach ($process in @(Get-Process -Name 'eco', 'eco_launch', 'eco-reborn' -ErrorAction SilentlyContinue)) {
        $path = $process.Path
        if ([string]::IsNullOrWhiteSpace($path) -or $path -in $paths) {
            throw 'Close the client, vendor launcher, and local servers before removing isolation. An unidentifiable matching process also prevents removal.'
        }
    }
}

function Invoke-OfflineIsolation {
    param([string] $SelectedAction)
    Assert-OfflineFirewallPlatform
    if ($SelectedAction -eq 'Disable') {
        if (-not (Test-IsAdministrator)) { throw 'Only this firewall action requires Administrator. No rules were changed.' }
        Assert-OfflineInstallStopped
        $rules = @(Get-NetFirewallRule -PolicyStore PersistentStore -ErrorAction Stop)
        $owned = @(Get-OfflineOwnedRules -Rules @(Select-OfflineInstallRules -Rules $rules -Paths (Get-OfflineInstallPaths)))
        if ($owned.Count) { $owned | Remove-NetFirewallRule -ErrorAction Stop }
        'Recognized local isolation rules removed. Game launch remains blocked until isolation is repaired. Legacy rules were not modified.'
        return
    }
    # Integrity/path checks happen before firewall mutations, including on elevated repair.
    $plan = @(Get-OfflineFirewallPlan -Paths (Get-OfflineAppPaths))
    if ($SelectedAction -eq 'Status') {
        Assert-OfflineProfilesEnabled
        $rules = @(Get-NetFirewallRule -PolicyStore ActiveStore -ErrorAction Stop)
        $owned = @(Select-OfflineInstallRules -Rules $rules -Paths $plan.Program)
        if (-not (Test-OfflineRuleSet -Rules $owned -Plan $plan)) { throw 'Isolation is missing, incomplete, or mismatched. Do not launch.' }
        'Complete isolation rule set is active.'
        return
    }
    if ($SelectedAction -notin @('Enable', 'Repair')) { throw 'Invalid isolation action.' }
    if (-not (Test-IsAdministrator)) { throw 'Only firewall repair requires Administrator. No rules were changed.' }
    Invoke-OfflineRepairPlan -Plan $plan
}

if ($MyInvocation.InvocationName -ne '.') {
    try { Invoke-OfflineIsolation -SelectedAction $Action }
    catch { Write-Error $_.Exception.Message; exit 1 }
}
