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
$script:Removed = @()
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
    $rule = [pscustomobject]@{
        Name = $Name; DisplayName = $DisplayName; Group = $Group; Program = $Program
        Direction = $Direction; Action = $Action; Profile = $Profile; Enabled = $Enabled
        Protocol = $Protocol; RemoteAddress = $RemoteAddress; EnforcementStatus = @('Full')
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
    process { $script:Removed += $InputObject.Name; $script:MockRules = @($script:MockRules | Where-Object Name -ne $InputObject.Name) }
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
foreach ($status in @($null, 'Invalid', 'LocalFirewallRulesDisallowed', 'InactiveProfile', 0, 16)) {
    if (Test-OfflineRuleEnforced ([pscustomobject]@{ EnforcementStatus = @($status) })) { throw 'Non-enforced rule accepted.' }
}
if (-not (Test-OfflineRuleEnforced ([pscustomobject]@{ EnforcementStatus = @([uint16]1) }))) { throw 'Full numeric enforcement should pass.' }
$script:MockRules[0].EnforcementStatus = @('LocalFirewallRulesDisallowed')
if (Test-OfflineRuleSet -Rules $script:MockRules -Plan $otherPlan) { throw 'Matching but non-enforced rules must fail.' }
'Effective policy checks passed: all profiles, local-rule policy, interface exclusions, and Full rule enforcement.'

function Get-Process { param($Name); [pscustomobject]@{ Path = 'C:\mock\eco.exe' } }
Expect-RepairRefusal { Invoke-OfflineIsolation Disable }
function Get-Process { param($Name); [pscustomobject]@{ Path = $null } }
Expect-RepairRefusal { Invoke-OfflineIsolation Disable }
'Explicit uninstall refuses running or unidentifiable matching processes.'

# Repair entrypoint execution-policy checks (no UAC or real firewall changes).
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

$script:CapturedElevation = $null
function Test-OfflineAdministrator { $false }
function Start-Process {
    param([string] $FilePath, [string] $ArgumentList, [string] $Verb, [switch] $Wait, [switch] $PassThru)
    $script:CapturedElevation = [pscustomobject]@{
        FilePath = $FilePath; ArgumentList = $ArgumentList; Verb = $Verb
        Wait = $Wait.IsPresent; PassThru = $PassThru.IsPresent
    }
    [pscustomobject]@{ ExitCode = 0 }
}
$repairExit = Invoke-OfflineRepairEntry -SelfPath $repairScript
$expectedElevatedArgs = '-NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "' + $repairScript + '" -Elevated'
if ($repairExit -ne 0 -or -not $script:CapturedElevation -or
    $script:CapturedElevation.Verb -cne 'RunAs' -or
    -not $script:CapturedElevation.Wait -or
    -not $script:CapturedElevation.PassThru -or
    $script:CapturedElevation.ArgumentList -cne $expectedElevatedArgs) {
    throw 'Elevated repair child invocation did not preserve RunAs and process-only RemoteSigned.'
}
'Repair entrypoint checks passed: cmd and elevated child use process-only RemoteSigned.'
