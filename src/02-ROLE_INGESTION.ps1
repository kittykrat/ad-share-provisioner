#-----------------------------------------------------------
# Author:       : kittykrat
# FileName      : 02-ROLE_INGESTION.ps1
# Version       : 1.1
# Revision      : 
# Created       : 2026-12-15
# Description   : 
#               :
# Remarks       : 
# Syntax        : 
#-----------------------------------------------------------
#requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('TEST', 'STAGING', 'PRODUCTION')]
    [string] $Environment,

    [switch] $Admins,

    [string] $CSV,
    [Parameter(Mandatory)]
    [string] $LogFile,

    [Parameter(Mandatory)]
    [string] $InitialDirectory
)

#-----------------------------------------------------------
# INITIALIZATION & DECLARATIVES
#-----------------------------------------------------------

$ErrorActionPreference = 'Stop'
$Stats = [ordered]@{
    'Valid-CSV' = @($false, $false)
    Errors      = 0
    Warnings    = 0
}

#-----------------------------------------------------------
# FUNCTIONS
#-----------------------------------------------------------

Function Get-RoleCsvPath {
    param([string] $StartDirectory)

    Add-Type -AssemblyName System.Windows.Forms

    $Dialog = New-Object System.Windows.Forms.OpenFileDialog
    $Dialog.InitialDirectory = $StartDirectory
    $Dialog.Filter = 'CSV files (*.csv)|*.csv'
    $Dialog.Title = 'Select the roles CSV'

    try {
        if ($Dialog.ShowDialog() -eq
            [System.Windows.Forms.DialogResult]::OK) {
            return $Dialog.FileName
        }

        return $null
    }
    finally {
        $Dialog.Dispose()
    }
}

Add-LogEntry 'INFO' "Starting role ingestion for environment $Environment."
Write-Host "Starting role ingestion for environment $Environment." -ForegroundColor DarkGreen

if ([string]::IsNullOrWhiteSpace($CSV)) {
    $CSV = Get-RoleCsvPath -StartDirectory $InitialDirectory
}

if ([string]::IsNullOrWhiteSpace($CSV)) {
    Add-LogEntry 'INFO' 'No CSV was selected; role ingestion was cancelled.'
    return
}

if (-not (Test-Path -LiteralPath $CSV -PathType Leaf)) {
    $Stats.Errors++
    Add-LogEntry 'ERROR' "CSV file does not exist: $CSV"
    return
}

try {
    $Roles = @(Import-Csv -LiteralPath $CSV -ErrorAction Stop)
}
catch {
    $Stats.Errors++
    Add-LogEntry 'ERROR' "Could not import CSV '$CSV': $($_.Exception.Message)"
    return
}

if ($Roles.Count -eq 0) {
    $Stats.Errors++
    Add-LogEntry 'ERROR' 'The CSV has no role rows.'
    return
}

$RequiredColumns = @('role', 'notes', 'members')
$ActualColumns = @($Roles[0].PSObject.Properties.Name)
$MissingColumns = @(
    $RequiredColumns | Where-Object { $ActualColumns -notcontains $_ }
)

if ($MissingColumns.Count -gt 0) {
    $Stats.Errors++
    Add-LogEntry 'ERROR' "CSV is missing required columns: $($MissingColumns -join ', ')"
    return
}

$InvalidRows = @(
    $Roles | Where-Object { [string]::IsNullOrWhiteSpace($_.role) }
)

if ($InvalidRows.Count -gt 0) {
    $Stats.Errors++
    Add-LogEntry 'ERROR' 'Every CSV row must have a role value.'
    return
}

$DuplicateNames = @(
    $Roles |
        Group-Object { $_.role.Trim() } |
        Where-Object Count -gt 1
)

if ($DuplicateNames.Count -gt 0) {
    $Stats.Errors++
    Add-LogEntry 'ERROR' "CSV contains duplicate role names: $($DuplicateNames.Name -join ', ')"
    return
}

Write-Host "Found $($Roles.Count) roles in $CSV."
$Sample = $Roles[0]
$Confirmation = Read-Host "`nThe roles are present in the following format:`n`n$Sample`n`nAre you sure you want to proceed? YES/NO"

if ($Confirmation -ine 'YES') {
    Add-LogEntry 'INFO' 'User cancelled role ingestion.'
    Write-Host 'User cancelled role ingestion.' -ForegroundColor DarkGray
    return
}

$Stats['Valid-CSV'][0] = $true

try {
    Import-Module ActiveDirectory -ErrorAction Stop
    $Domain = Get-ADDomain -ErrorAction Stop

    if ($Admins) {
        $OU = "OU=Administration,OU=Roles,$($Domain.DistinguishedName)"
    }
    else {
        $OU = "OU=User,OU=Roles,$($Domain.DistinguishedName)"
    }

    Get-ADOrganizationalUnit -Identity $OU -ErrorAction Stop | Out-Null
}
catch {
    $Stats.Errors++
    Add-LogEntry 'ERROR' "Could not verify the target OU '$OU': $($_.Exception.Message)"
    return
}

foreach ($Role in $Roles) {
    $RoleName = $Role.role.Trim()
    $RoleNotes = $Role.notes
    $Members = @()

    Write-Host "`nChecking whether [$RoleName] group already exists..." -ForegroundColor Cyan
    Add-LogEntry 'INFO' "Checking whether '$RoleName' already exists..."

    if (-not [string]::IsNullOrWhiteSpace($Role.members)) {
        $Members = @(
            $Role.members -split ';' |
                ForEach-Object { $_.Trim() } |
                Where-Object { $_ }
        )
    }

    try {
        try {
            Get-DistributionGroup -Identity $RoleName -ErrorAction Stop |
                Out-Null

            $GroupExists = $true
        }
        catch [Microsoft.Exchange.Configuration.Tasks.ManagementObjectNotFoundException] {
            Add-LogEntry 'WARNING' "Group '$RoleName' has not been created yet."
        }
        If ($GroupExists) {
            Add-LogEntry 'WARNING' "Group '$RoleName' already exists; skipping it."
            $Stats.Warnings++
            continue
        }

        $NewGroup = New-DistributionGroup `
            -Name $RoleName `
            -Alias $RoleName `
            -Type Security `
            -OrganizationalUnit $OU `
            -ErrorAction Stop
        Write-Host "[$RoleName] Waiting for 15 seconds for the group to replicate on the DC..." -ForegroundColor DarkCyan
        Start-Sleep -Seconds 15

        Write-Host "[$RoleName] Creating Role..."

        $Deadline = (Get-Date).AddSeconds(60)
        $VisibleGroup = $null

        do {
            $VisibleGroup = Get-DistributionGroup `
              -Identity $NewGroup.Identity `
              -ErrorAction SilentlyContinue

              If ($VisibleGroup) {
                break
              }

              Start-Sleep -Seconds 2
            } while ((Get-Date) -lt $Deadline)

            If (-not $VisibleGroup) {
              throw "Group '$RoleName' did not become visible in 60 seconds.
            }

        Set-DistributionGroup `
            -Identity $NewGroup.Identity `
            -HiddenFromAddressListsEnabled $true `
            -ErrorAction Stop

        Set-ADObject `
            -Identity $NewGroup.DistinguishedName `
            -ProtectedFromAccidentalDeletion $true `
            -ErrorAction Stop

        if (-not [string]::IsNullOrWhiteSpace($RoleNotes)) {
            Set-ADGroup `
                -Identity $NewGroup.DistinguishedName `
                -Description $RoleNotes `
                -ErrorAction Stop
        }

        foreach ($Member in $Members) {
            Add-ADGroupMember `
                -Identity $NewGroup.DistinguishedName `
                -Members $Member `
                -ErrorAction Stop
        }

        Add-LogEntry 'INFO' "Created group '$RoleName' and processed $($Members.Count) member(s)."
        Write-Host "Created $RoleName" -ForegroundColor Green
    }
    catch {
        $Stats.Errors++
        Add-LogEntry 'ERROR' "Failed to provision '$RoleName': $($_.Exception.Message)"
        Write-Host "Failed to provision $RoleName; see the log." -ForegroundColor Red
    }
}

Add-LogEntry 'INFO' "Role ingestion finished with $($Stats.Errors) error(s) and $($Stats.Warnings) warning(s)."
