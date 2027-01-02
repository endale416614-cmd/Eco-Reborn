$ErrorActionPreference = 'Stop'
$scriptPath = Join-Path $PSScriptRoot '..\Set-RebornIsolation.ps1'
$tokens = $null
$parseErrors = $null
[System.Management.Automation.Language.Parser]::ParseFile($scriptPath, [ref]$tokens, [ref]$parseErrors) | Out-Null
if ($parseErrors.Count) { throw ('Script parse failed: ' + ($parseErrors -join '; ')) }

. $scriptPath
$fakePaths = @('C:\workspace\eco.exe', 'C:\workspace\eco_launcher.exe')
$plan = @(Get-OfflineFirewallPlan -Paths $fakePaths)
if ($plan.Count -ne 4) { throw "Expected four directional rules, got $($plan.Count)." }
if (@($plan | Where-Object { $_.Action -ne 'Block' -or $_.Profile -ne 'Any' }).Count) {
    throw 'Every planned rule must block on every firewall profile.'
}
if (@($plan | Where-Object { $_.Direction -notin @('Inbound', 'Outbound') }).Count) {
    throw 'Rule plan contains an invalid direction.'
}
if (@($plan | Where-Object { $_.RemoteAddress -notcontains '0.0.0.0-126.255.255.255' -or
        $_.RemoteAddress -notcontains '128.0.0.0-255.255.255.255' -or
        $_.RemoteAddress -notcontains '::2-ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff' }).Count) {
    throw 'Rule ranges must exclude IPv4 loopback and IPv6 ::1.'
}
if (@($plan | Where-Object { $_.Program -notin $fakePaths }).Count) {
    throw 'A planned rule targets an unexpected executable.'
}

$duplicateBasenamePlan = @(Get-OfflineFirewallPlan -Paths @('C:\jp\eco.exe', 'C:\classic\eco.exe'))
if ($duplicateBasenamePlan.Count -ne 4 -or
    @($duplicateBasenamePlan.Name | Select-Object -Unique).Count -ne 4) {
    throw 'Paths with the same executable basename must receive distinct firewall rule names.'
}
$expectedRuleRows = @($duplicateBasenamePlan | ForEach-Object {
    [pscustomobject]@{ Name = $_.Name; Group = $_.Group }
})
if (-not (Test-OfflineRuleNames -Rules $expectedRuleRows -Plan $duplicateBasenamePlan)) {
    throw 'A complete firewall rule name set was rejected.'
}
if (Test-OfflineRuleNames -Rules $expectedRuleRows[1..3] -Plan $duplicateBasenamePlan) {
    throw 'A partial firewall rule set must be rejected.'
}
$mismatchedRows = @($expectedRuleRows | Select-Object -First 3) +
    @([pscustomobject]@{ Name = 'wrong'; Group = $script:RuleGroup })
if (Test-OfflineRuleNames -Rules $mismatchedRows -Plan $duplicateBasenamePlan) {
    throw 'A mismatched firewall rule set must be rejected.'
}
$sample = $duplicateBasenamePlan[0]
$rule = [pscustomobject]@{
    Enabled = 'True'; Action = 'Block'; Direction = $sample.Direction; Profile = 'Any'
}
$applicationFilter = [pscustomobject]@{ Program = $sample.Program }
$addressFilter = [pscustomobject]@{ RemoteAddress = $sample.RemoteAddress; LocalAddress = @('Any') }
$portFilter = [pscustomobject]@{ Protocol = 'Any'; LocalPort = 'Any'; RemotePort = 'Any' }
if (-not (Test-RuleMatchesPlan $rule $sample $applicationFilter $addressFilter $portFilter)) {
    throw 'A correctly configured firewall rule was rejected.'
}
$portFilter.Protocol = 'TCP'
if (Test-RuleMatchesPlan $rule $sample $applicationFilter $addressFilter $portFilter) {
    throw 'A rule with a mismatched protocol must be rejected.'
}
if (Test-OfflineProfilesEnabled -Profiles @()) { throw 'An empty active profile set must fail.' }
if (Test-OfflineProfilesEnabled -Profiles @([pscustomobject]@{ Name = 'Public'; Enabled = $false })) {
    throw 'A disabled active firewall profile must fail.'
}

# Mock firewall cmdlets to exercise first-time creation and cleanup without touching Windows rules.
$script:AddCalls = 0
$script:FailAddAt = -1
$script:MockEnforcementStatus = @('Full')
$script:OnAddEnforcementStatus = $null
$script:Removed = @()
$script:RemovedEvents = @()
$script:MockRules = @()
function Test-IsAdministrator { $true }
function Get-Process { param($Name); @() }
function Assert-OfflineFirewallPlatform { }
function Get-OfflineAppPaths { @('C:\mock\eco.exe', 'D:\mock\eco.exe') }
function Get-OfflineInstallPaths { @('C:\mock\eco.exe', 'D:\mock\eco.exe') }
function Get-NetFirewallProfile { @('Domain', 'Private', 'Public') | ForEach-Object { [pscustomobject]@{ Name = $_; Enabled = $true; AllowLocalFirewallRules = 'True'; DisabledInterfaceAliases = @('NotConfigured') } } }
function Get-NetFirewallRule {
    [CmdletBinding()]
    param([string] $PolicyStore, [string] $Name, [string] $Group)
    $result = @($script:MockRules)
    if ($Name) { $result = @($result | Where-Object Name -eq $Name) }
    if ($Group) { $result = @($result | Where-Object Group -eq $Group) }
    $result
}
function New-NetFirewallRule {
    [CmdletBinding()]
    param([string] $Name, [string] $DisplayName, [string] $Group, [string] $Program,
        [string] $Direction, [string] $Action, [string] $Profile, [string] $Protocol,
        [string[]] $RemoteAddress, [string] $Enabled, [string] $LocalAddress, [string] $InterfaceAlias, [string] $InterfaceType, [string] $Service)
    $script:AddCalls++
    if ($script:FailAddAt -eq $script:AddCalls) { throw 'Injected add failure' }
    $enforcement = if ($null -ne $script:OnAddEnforcementStatus) { & $script:OnAddEnforcementStatus $Name $script:AddCalls } else { $script:MockEnforcementStatus }
    $rule = [pscustomobject]@{
        Name = $Name; DisplayName = $DisplayName; Group = $Group; Program = $Program
        Direction = $Direction; Action = $Action; Profile = $Profile; Enabled = $Enabled
        Protocol = $Protocol; RemoteAddress = $RemoteAddress; EnforcementStatus = @($enforcement)
    }
    $script:MockRules += $rule
    $rule
}
function Get-NetFirewallApplicationFilter {
    [CmdletBinding()]
    param($AssociatedNetFirewallRule)
    [pscustomobject]@{ Program = $AssociatedNetFirewallRule.Program }
}
function Get-NetFirewallAddressFilter {
    [CmdletBinding()]
    param($AssociatedNetFirewallRule)
    [pscustomobject]@{ RemoteAddress = $AssociatedNetFirewallRule.RemoteAddress; LocalAddress = @('Any') }
}
function Get-NetFirewallPortFilter {
    [CmdletBinding()]
    param($AssociatedNetFirewallRule)
    [pscustomobject]@{
        Protocol = $AssociatedNetFirewallRule.Protocol; LocalPort = 'Any'; RemotePort = 'Any'
    }
}
function Get-NetFirewallInterfaceFilter { param($AssociatedNetFirewallRule); [pscustomobject]@{ InterfaceAlias = @('Any') } }
function Get-NetFirewallInterfaceTypeFilter { param($AssociatedNetFirewallRule); [pscustomobject]@{ InterfaceType = 'Any' } }
function Get-NetFirewallServiceFilter { param($AssociatedNetFirewallRule); [pscustomobject]@{ Service = 'Any' } }
function Remove-NetFirewallRule {
    [CmdletBinding()]
    param([Parameter(ValueFromPipeline)] $InputObject)
    process {
        $script:Removed += $InputObject.Name
        $script:RemovedEvents += [pscustomobject]@{
            Name = $InputObject.Name
            RemainingCanonicalCount = @($script:MockRules | Where-Object { $_.Group -eq $script:RuleGroup }).Count
        }
        $script:MockRules = @($script:MockRules | Where-Object Name -ne $InputObject.Name)
    }
}

$mockPlan = @(Get-OfflineFirewallPlan -Paths (Get-OfflineAppPaths))
Invoke-OfflineIsolation -SelectedAction Enable | Out-Null
if ($script:MockRules.Count -ne 4 -or -not (Test-OfflineRuleSet -Rules $script:MockRules -Plan $mockPlan)) {
    throw 'First-time Enable did not create and verify the complete rule set.'
}
$script:MockRules += [pscustomobject]@{ Name = 'KeepMe'; Group = 'Unrelated' }
function Get-OfflineAppPaths { throw 'Disable should not depend on installed executable paths.' }
Invoke-OfflineIsolation -SelectedAction Disable | Out-Null
if (@($script:MockRules | Where-Object Group -eq $script:RuleGroup).Count -ne 0 -or
    @($script:MockRules | Where-Object Name -eq 'KeepMe').Count -ne 1) {
    throw 'Disable must clean managed rules without touching unrelated rules or requiring executable paths.'
}
'Offline isolation self-check passed (syntax, app scope, duplicate basenames, complete rule set, profiles, and loopback-excluding ranges).'

function Expect-RepairRefusal {
    param([scriptblock] $Action)
    $refused = $false
    try { & $Action | Out-Null } catch { $refused = $true }
    if (-not $refused) { throw 'Expected repair refusal.' }
}
function Get-OfflineAppPaths { @('C:\mock\eco.exe', 'D:\mock\eco.exe') }
function Get-OfflineInstallPaths { @('C:\mock\eco.exe', 'D:\mock\eco.exe') }
$script:MockRules = @()
$script:Removed = @()
$script:AddCalls = 0
$script:FailAddAt = -1
Invoke-OfflineIsolation Repair | Out-Null
$originalNames = @($script:MockRules.Name | Sort-Object)
# A bad client/path or disabled profile must cause zero mutations.
function Get-OfflineAppPaths { throw 'Client preflight failed' }
$before = $script:AddCalls
Expect-RepairRefusal { Invoke-OfflineIsolation Repair }
if ($script:AddCalls -ne $before) { throw 'Repair modified rules before client validation.' }
function Get-OfflineAppPaths { @('C:\mock\eco.exe', 'D:\mock\eco.exe') }
function Get-OfflineInstallPaths { @('C:\mock\eco.exe', 'D:\mock\eco.exe') }
function Get-NetFirewallProfile { @([pscustomobject]@{ Name = 'Public'; Enabled = $false }) }
Expect-RepairRefusal { Invoke-OfflineIsolation Repair }
if ($script:AddCalls -ne $before) { throw 'Repair modified rules with firewall disabled.' }
function Get-NetFirewallProfile { @('Domain', 'Private', 'Public') | ForEach-Object { [pscustomobject]@{ Name = $_; Enabled = $true; AllowLocalFirewallRules = 'True'; DisabledInterfaceAliases = @('NotConfigured') } } }
# Failure during staging leaves EVERY original rule intact. No destructive pre-cleanup.
$script:MockRules[0].Enabled = 'False'
$script:Removed = @()
$script:FailAddAt = $script:AddCalls + 2
Expect-RepairRefusal { Invoke-OfflineIsolation Repair }
if ($script:Removed.Count -ne 0) { throw 'A staging failure removed existing protection.' }
foreach ($name in $originalNames) {
    if (@($script:MockRules | Where-Object Name -eq $name).Count -ne 1) { throw 'Original protection disappeared.' }
}
$script:FailAddAt = -1
Invoke-OfflineIsolation Repair | Out-Null
if (-not (Test-OfflineRuleSet -Rules $script:MockRules -Plan $mockPlan)) { throw 'Retry did not complete the exact rule set.' }
# Repair of a changed canonical rule must establish full staging before removing that rule.
$script:MockRules[0].Action = 'Allow'
$badName = $script:MockRules[0].Name
$script:FailAddAt = $script:AddCalls + $mockPlan.Count + 1
Expect-RepairRefusal { Invoke-OfflineIsolation Repair }
$stagedRules = @($script:MockRules | Where-Object Group -eq $script:StagingGroup)
if ($stagedRules.Count -ne $mockPlan.Count -or @($stagedRules | Where-Object Action -ne 'Block').Count) {
    throw 'Replacement failure must retain a full staged block set.'
}
$script:FailAddAt = -1
Invoke-OfflineIsolation Repair | Out-Null
if (-not (Test-OfflineRuleSet -Rules $script:MockRules -Plan $mockPlan)) { throw 'Replacement retry failed.' }
# Unknown rules in a managed group are not ours to delete, even during Disable.
$script:MockRules += [pscustomobject]@{ Name = 'Foreign'; Group = $script:RuleGroup; Program = 'C:\mock\eco.exe'; Direction = 'Outbound' }
$before = $script:AddCalls
$script:Removed = @()
Expect-RepairRefusal { Invoke-OfflineIsolation Repair }
Expect-RepairRefusal { Invoke-OfflineIsolation Disable }
if ($script:AddCalls -ne $before -or $script:Removed.Count) { throw 'Foreign rules were modified.' }
'Staged repair fault checks passed: preflight, disabled firewall, interrupted staging/replacement, safe retry, and foreign-rule refusal.'

# Two independent installations share the group label, but never each other's mutation scope.
$script:MockRules = @()
$script:AddCalls = 0
$script:FailAddAt = -1
$otherPaths = @('E:\other copy\eco.exe', 'E:\other copy\eco_launch.exe')
$otherPlan = @(Get-OfflineFirewallPlan -Paths $otherPaths)
Invoke-OfflineRepairPlan -Plan $otherPlan | Out-Null
$otherBefore = @($script:MockRules | ConvertTo-Json -Depth 5)
Invoke-OfflineRepairPlan -Plan $mockPlan | Out-Null
$otherAfter = @(Select-OfflineInstallRules -Rules $script:MockRules -Paths $otherPaths | ConvertTo-Json -Depth 5)
if (($otherBefore -join '') -cne ($otherAfter -join '')) { throw 'Repair changed another installation.' }
$current = @(Select-OfflineInstallRules -Rules $script:MockRules -Paths $mockPlan.Program)
$current[0].Enabled = 'False'
$script:FailAddAt = $script:AddCalls + 2
Expect-RepairRefusal { Invoke-OfflineRepairPlan -Plan $mockPlan }
$otherAfter = @(Select-OfflineInstallRules -Rules $script:MockRules -Paths $otherPaths | ConvertTo-Json -Depth 5)
if (($otherBefore -join '') -cne ($otherAfter -join '')) { throw 'Interrupted repair changed another installation.' }
$script:FailAddAt = -1
Invoke-OfflineIsolation Disable | Out-Null
if (-not (Test-OfflineRuleSet -Rules $script:MockRules -Plan $otherPlan)) { throw 'Disable removed another installation protection.' }
'Two-installation checks passed: repair, interrupted repair, and disable preserve the other copy byte-for-byte.'
$profiles = @(Get-NetFirewallProfile)
if (-not (Test-OfflineProfilesEnabled $profiles)) { throw 'Three complete enabled profiles must pass.' }
foreach ($badProfiles in @(@($profiles[0]), @($profiles[0], $profiles[0], $profiles[2]))) {
    if (Test-OfflineProfilesEnabled $badProfiles) { throw 'Missing/duplicate firewall profiles must fail.' }
}
$profiles[0].AllowLocalFirewallRules = 'False'
if (Test-OfflineProfilesEnabled $profiles) { throw 'Policy-disallowed local rules must fail.' }
$profiles[0].AllowLocalFirewallRules = 'True'
$profiles[0].DisabledInterfaceAliases = @('Ethernet')
if (Test-OfflineProfilesEnabled $profiles) { throw 'Firewall-disabled interfaces must fail.' }
$badStatuses = @($null, '', 'Invalid', 'LocalFirewallRulesDisallowed', 'Disabled', 'NotApplicable', 'OptimizedOut', 'RuleOptimizedOut', 0, 2, 16)
foreach ($status in $badStatuses + @('ProfileInactive', 'InactiveProfile', [uint16]5)) {
    if (Test-OfflineRuleEnforced ([pscustomobject]@{ EnforcementStatus = @($status) })) { throw "Non-enforced rule accepted: $status" }
}
if (Test-OfflineRuleEnforced ([pscustomobject]@{ EnforcementStatus = @() })) { throw 'Empty enforcement status accepted.' }
if (Test-OfflineRuleEnforced ([pscustomobject]@{ EnforcementStatus = $null })) { throw 'Null enforcement status accepted.' }
if (Test-OfflineRuleEnforced ([pscustomobject]@{ EnforcementStatus = @('ProfileInactive', 'InactiveProfile') })) {
    throw 'ProfileInactive without Enforced must fail.'
}
foreach ($valid in @(
    @('Enforced'), @('Full'), @([uint16]1), @('1'),
    @('ProfileInactive', 'Enforced'), @('Enforced', 'ProfileInactive'),
    @('InactiveProfile', 'Enforced'), @('ProfileInactive', 'Full'),
    @([uint16]5, [uint16]1)
)) {
    if (-not (Test-OfflineRuleEnforced ([pscustomobject]@{ EnforcementStatus = $valid }))) {
        throw ("Valid enforcement status rejected: " + ($valid -join ','))
    }
}
foreach ($bad in $badStatuses) {
    if (Test-OfflineRuleEnforced ([pscustomobject]@{ EnforcementStatus = @('Enforced', $bad) })) {
        throw "Compound status with bad flag accepted: Enforced + $bad"
    }
    if (Test-OfflineRuleEnforced ([pscustomobject]@{ EnforcementStatus = @('ProfileInactive', 'Enforced', $bad) })) {
        throw "Compound status with bad flag accepted: ProfileInactive + Enforced + $bad"
    }
}
$script:MockRules[0].EnforcementStatus = @('LocalFirewallRulesDisallowed')
if (Test-OfflineRuleSet -Rules $script:MockRules -Plan $otherPlan) { throw 'Matching but non-enforced rules must fail.' }
'Effective policy checks passed: all profiles, local-rule policy, interface exclusions, and Enforced/ProfileInactive validation.'

# Recovery from pre-existing staged rules (matches real Windows ActiveStore [ProfileInactive, Enforced]).
$script:MockEnforcementStatus = @('ProfileInactive', 'Enforced')
$script:OnAddEnforcementStatus = $null
$script:MockRules = @()
$script:Removed = @()
$script:RemovedEvents = @()
$script:AddCalls = 0
$script:FailAddAt = -1
$stagedPlan = @($mockPlan | ForEach-Object {
    $copy = $_ | Select-Object *
    $copy.Name += '_Staged'
    $copy.Group = $script:StagingGroup
    $copy
})
foreach ($entry in $stagedPlan) { Add-OfflinePlannedRule $entry }
$script:AddCalls = 0
Invoke-OfflineRepairPlan -Plan $mockPlan | Out-Null
if ($script:Removed.Count -ne $stagedPlan.Count) { throw 'Staged rules were not cleaned up after canonical promotion.' }
foreach ($ev in $script:RemovedEvents) {
    if ($ev.Name -like '*_Staged' -and $ev.RemainingCanonicalCount -ne $mockPlan.Count) {
        throw 'Staged rule was removed before all canonical rules existed.'
    }
}
if (-not (Test-OfflineRuleSet -Rules $script:MockRules -Plan $mockPlan) -or
    @($script:MockRules | Where-Object Group -eq $script:StagingGroup).Count -ne 0) {
    throw 'Recovery from full staged rule set did not produce the exact canonical rule set.'
}
Invoke-OfflineIsolation Status | Out-Null

# Partial staged rule set recovery.
$script:MockRules = @()
$script:Removed = @()
$script:RemovedEvents = @()
foreach ($entry in $stagedPlan[0..1]) { Add-OfflinePlannedRule $entry }
Invoke-OfflineRepairPlan -Plan $mockPlan | Out-Null
if (-not (Test-OfflineRuleSet -Rules $script:MockRules -Plan $mockPlan) -or
    @($script:MockRules | Where-Object Group -eq $script:StagingGroup).Count -ne 0) {
    throw 'Recovery from partial staged rule set failed.'
}
Invoke-OfflineIsolation Status | Out-Null

# Pre-existing staged rule missing Enforced or tampered Action must fail closed with zero mutations.
$script:MockRules = @()
foreach ($entry in $stagedPlan) { Add-OfflinePlannedRule $entry }
$script:MockRules[0].EnforcementStatus = @('ProfileInactive')
$before = $script:AddCalls
$script:Removed = @()
Expect-RepairRefusal { Invoke-OfflineRepairPlan -Plan $mockPlan }
if ($script:AddCalls -ne $before -or $script:Removed.Count -ne 0) {
    throw 'ProfileInactive-only staged rule must fail closed without mutating rules.'
}
$script:MockRules[0].EnforcementStatus = @('ProfileInactive', 'Enforced')
$script:MockRules[0].Action = 'Allow'
Expect-RepairRefusal { Invoke-OfflineRepairPlan -Plan $mockPlan }
if ($script:AddCalls -ne $before -or $script:Removed.Count -ne 0) {
    throw 'Tampered staged rule must fail closed without mutating rules.'
}

# Canonical promotion reporting RuleOptimizedOut or LocalFirewallRulesDisallowed must retain full staged block set.
foreach ($badPromo in @(@('Enforced', 'RuleOptimizedOut'), @('LocalFirewallRulesDisallowed'))) {
    $script:MockRules = @()
    $script:Removed = @()
    $script:OnAddEnforcementStatus = $null
    foreach ($entry in $stagedPlan) { Add-OfflinePlannedRule $entry }
    $script:OnAddEnforcementStatus = { param($name, $call) if ($name -notlike '*_Staged') { $badPromo } else { @('ProfileInactive', 'Enforced') } }
    Expect-RepairRefusal { Invoke-OfflineRepairPlan -Plan $mockPlan }
    $remainingStaged = @($script:MockRules | Where-Object Group -eq $script:StagingGroup)
    if ($remainingStaged.Count -ne $stagedPlan.Count -or $script:Removed.Count -ne 0) {
        throw "Bad canonical promotion status ($($badPromo -join ',')) removed staged protection."
    }
}
$script:OnAddEnforcementStatus = $null
$script:MockEnforcementStatus = @('Full')
'Staged-rule recovery checks passed: full/partial recovery, ProfileInactive+Enforced, tampered/incomplete refusal, and fail-closed promotion.'

function Get-Process { param($Name); [pscustomobject]@{ Path = 'C:\mock\eco.exe' } }
Expect-RepairRefusal { Invoke-OfflineIsolation Disable }
function Get-Process { param($Name); [pscustomobject]@{ Path = $null } }
Expect-RepairRefusal { Invoke-OfflineIsolation Disable }
'Explicit uninstall refuses running or unidentifiable matching processes.'

# Repair entrypoint execution-policy and exit-code error-reporting checks (no UAC, no result files, no real firewall changes).
$repairScript = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\Repair-Isolation.ps1'))
$repairCmd = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\Repair Isolation.cmd'))
$repairErrors = $null
[System.Management.Automation.Language.Parser]::ParseFile($repairScript, [ref]$tokens, [ref]$repairErrors) | Out-Null
if ($repairErrors.Count) { throw ('Repair script parse failed: ' + ($repairErrors -join '; ')) }

$repairCmdText = Get-Content -LiteralPath $repairCmd -Raw
if ($repairCmdText -notmatch '-NoProfile\s+-ExecutionPolicy\s+RemoteSigned\s+-File\s+"%~dp0offline\\Repair-Isolation\.ps1"') {
    throw 'Repair Isolation.cmd must invoke PowerShell with process-only RemoteSigned.'
}
if ($repairCmdText -match '(?i)\b(Bypass|Unrestricted)\b') {
    throw 'Repair Isolation.cmd must not use Bypass or Unrestricted.'
}

. $repairScript
$expectedChildArgs = '-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "E:\ECO Path\offline\Repair-Isolation.ps1" -Elevated'
$actualChildArgs = Get-OfflineRepairChildArguments -ScriptPath 'E:\ECO Path\offline\Repair-Isolation.ps1'
if ($actualChildArgs -cne $expectedChildArgs) {
    throw "Unexpected elevated repair child arguments: $actualChildArgs"
}

$codeCases = @(
    @{ Message = 'Administrator approval was not granted.'; Code = 10 },
    @{ Message = 'Required application executable was not found: E:\eco.exe'; Code = 11 },
    @{ Message = 'Symbolic links and reparse points are not supported: E:\eco'; Code = 11 },
    @{ Message = 'Client integrity mismatch: eco.exe.'; Code = 12 },
    @{ Message = 'Every Windows Firewall profile must already be enabled.'; Code = 13 },
    @{ Message = 'An earlier staged repair has been changed.'; Code = 14 },
    @{ Message = 'Conflicting firewall rule name. No rules were changed.'; Code = 14 },
    @{ Message = 'Staged repair did not become effective.'; Code = 15 },
    @{ Message = 'Final isolation verification failed.'; Code = 15 },
    @{ Message = 'Unexpected failure.'; Code = 1 }
)
foreach ($case in $codeCases) {
    $actual = Get-OfflineRepairExitCode -Message $case.Message
    if ($actual -ne $case.Code) {
        throw "Expected exit code $($case.Code) for '$($case.Message)', got $actual."
    }
}
foreach ($code in @(0, 1, 10, 11, 12, 13, 14, 15, 99)) {
    $msg = Get-OfflineRepairExitMessage -ExitCode $code
    if ([string]::IsNullOrWhiteSpace($msg)) { throw "Empty repair exit message for code $code." }
    if ($code -ne 0 -and $msg -notmatch "exit code $code") {
        throw "Exit message for code $code must name its exit code: $msg"
    }
}

$script:CapturedElevation = $null
$script:MockElevatedExitCode = 0
function Test-OfflineAdministrator { $false }
function Start-Process {
    param([string] $FilePath, [string] $ArgumentList, [string] $Verb, [switch] $Wait, [switch] $PassThru)
    $script:CapturedElevation = [pscustomobject]@{
        FilePath = $FilePath; ArgumentList = $ArgumentList; Verb = $Verb
        Wait = $Wait.IsPresent; PassThru = $PassThru.IsPresent
    }
    [pscustomobject]@{ ExitCode = $script:MockElevatedExitCode }
}

$expectedElevatedArgs = '-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "' + $repairScript + '" -Elevated'

# Success path: preserves RunAs/RemoteSigned with no result file and outputs confirmation.
$script:MockElevatedExitCode = 0
$repairOut = @(Invoke-OfflineRepairEntry -SelfPath $repairScript)
if (-not $script:CapturedElevation -or
    $script:CapturedElevation.Verb -cne 'RunAs' -or
    -not $script:CapturedElevation.Wait -or
    -not $script:CapturedElevation.PassThru -or
    $script:CapturedElevation.ArgumentList -cne $expectedElevatedArgs) {
    throw 'Elevated repair child invocation did not preserve exact RunAs and RemoteSigned arguments.'
}
if (($repairOut -join ' ') -notmatch 'Offline isolation repaired and verified\.') {
    throw 'Elevated repair success message was not surfaced.'
}

# Known elevated failure exit codes: surface clear static messages without writing files.
foreach ($case in @(
    @{ Code = 15; Pattern = 'ActiveStore firewall rule enforcement' },
    @{ Code = 12; Pattern = 'Client integrity verification' },
    @{ Code = 1;  Pattern = 'exit code 1' }
)) {
    $script:MockElevatedExitCode = $case.Code
    $capturedErrors = @()
    $repairExit = Invoke-OfflineRepairEntry -SelfPath $repairScript -ErrorAction SilentlyContinue -ErrorVariable capturedErrors
    $errorText = ($capturedErrors | ForEach-Object { $_.Exception.Message }) -join ' '
    if ($repairExit -ne $case.Code -or $errorText -notmatch $case.Pattern) {
        throw "Elevated exit code $($case.Code) did not surface expected message: [$errorText]"
    }
}
'Repair entrypoint checks passed: cmd and elevated child use process-only RemoteSigned and safe exit codes.'
