#-----------------------------------------------------------
# Author:       : kittykrat
# FileName      : 03-SHARE_GROUPS.ps1
# Version       : 1.0
# Revision      : 
# Created       : 2026-12-11
# Description   : 
#               :
# Remarks       : 
# Syntax        : 
#-----------------------------------------------------------
#requires -Version 5.1
[CmdletBinding()]
param(
    [string] $CSV,
    [Parameter(Mandatory)]
    [string] $LogFile,
    [Parameter(Mandatory)]
    [string] $InitialDirectory
)

#-----------------------------------------------------------
# INITIALIZATION & DECLARATIVES
#-----------------------------------------------------------

$ErrorActionPreference = "Stop"
$Stats = [ordered]@{
    'Valid-CSV' = @($true, $false)
    Errors      = 0
    Warnings    = 0
}

#-----------------------------------------------------------
# FUNCTIONS
#-----------------------------------------------------------

Function Get-ShareCsvPath {
    param([string] $StartDirectory)

    Add-Type -AssemblyName System.Windows.Forms

    $Dialog = New-Object System.Windows.Forms.OpenFileDialog
    $Dialog.InitialDirectory = $StartDirectory
    $Dialog.Filter = 'CSV files (*.csv)|*.csv'
    $Dialog.Title = 'Select the Share Group CSV'

    try {
        If ($Dialog.ShowDialog() -eq
            [System.Windows.Forms.DiaglogResult]::OK) {
            return $Dialog.FileName
        }

        return $null
    }
    finally {
        $Dialog.Dispose()
    }
}

Add-LogEntry 'INFO' "Starting share group creation for environment $Environment.`n"
Write-Host "Starting share group creation for environment $Environment." -ForegroundColor DarkGreen

if ([string]::IsNullOrWhiteSpace($CSV)) {
    $CSV = Get-ShareCsvPath -StartDirectory $InitialDirectory
}

if ([string]::IsNullOrWhiteSpace($CSV)) {
    Add-LogEntry 'INFO' 'No CSV was selected; share group creation was cancelled.'
    return
}

if (-not (Test-Path -LiteralPath $CSV -PathType Leaf)) {
    $Stats.Errors++
    Add-LogEntry 'ERROR' "CSV file does not exist: $CSV"
    return
}

try {
    $ShareGroups = @(Import-Csv -LiteralPath $CSV -ErrorAction Stop)
}
catch {
    $Stats.Errors++
    Add-LogEntry 'ERROR' "Could not import CSV '$CSV': $($_.Exception.Message)"
    return
}

if ($ShareGroups.Count -eq 0) {
    $Stats.Errors++
    Add-LogEntry 'ERROR' 'The CSV has no share group rows.'
    return
}

$RequiredColumns = @('name', 'description', 'memberof', 'members', 'template')
$ActualColumns = @($ShareGroups[0].PSObject.Properties.Name)
$MissingColumns = @(
    $RequiredColumns | Where-Object { $ActualColumns -notcontains $_ }
)

if ($MissingColumns.Count -gt 0) {
    $Stats.Errors++
    Add-LogEntry 'ERROR' "CSV is missing required columns: $($MissingColumns -join ', ')"
    $CanContinue = $false
    return
}

If ($CanContinue) {

    $RowsWithoutName @(
        $ShareGroups | Where-Object { [string]::IsNullOrWhiteSpace($_.name) }
    )

    If ($RowsWithoutName.Count -gt 0) {
        $Stats.Errors++
        Add-LogEntry 'ERROR' 'Every CSV row must have a share-group name.'
        $CanContinue = $false
        return
        }
}

$DuplicateNames = @(
    $ShareGroups |
        Group-Object { $_.name.Trim() } |
        Where-Object Count -gt 1
)

if ($DuplicateNames.Count -gt 0) {
    $Stats.Errors++
    Add-LogEntry 'ERROR' "CSV contains duplicate share-group names: $($DuplicateNames.Name -join ', ')"
    return
}

Write-Host "Found $($ShareGroups.Count) groups in $CSV."
$Sample = $ShareGroups[0]
$Confirmation = Read-Host "`nThe groups are present in the following format:`n`n$Sample`n`nAre you sure you want to proceed? YES/NO"

if ($Confirmation -ine 'YES') {
    Add-LogEntry 'INFO' 'User cancelled share group creation.'
    Write-Host 'User cancelled share group creation.' -ForegroundColor DarkGray
    return
}

$Stats['Valid-CSV'][1] = $true

try {
    Import-Module ActiveDirectory -ErrorAction Stop
    $Domain = Get-ADDomain -ErrorAction Stop

    $OU = "OU=Groups,OU=File_Shares,OU=Applications,$($Domain.DistinguishedName)"
    
    Get-ADOrganizationalUnit -Identity $OU -ErrorAction Stop | Out-Null
}
catch {
    $Stats.Errors++
    Add-LogEntry 'ERROR' "Could not verify the target OU '$OU': $($_.Exception.Message)"
    return
}

$ShareGroupsByName = @{}

foreach ($ShareGroup in $ShareGroups) {
    $GroupName = ([string] $ShareGroup.name).Trim()

    If ([string]::IsNullOrWhiteSpace($GroupName)) {
        $Stats.Errors++
        Add-LogEntry 'ERROR' 'Skipping a CSV row with a blank name.'
        continue
    }

    try {
        $Existing = @(
            Get-ADGroup `
                -Filter { SamAccountName -eq $GroupName } `
                -SearchBase $OU `
                -ErrorAction Stop
        )

        If ($Existing.Count -gt 1) {
            throw "More than one group matched '$GroupName' in '$OU'."
        }
        If ($Existing.Count -eq 1) {
            $ExistingGroup = $Existing[0]
            $Stats.Warnings++
            Write-Host "`n[$GroupName] Already exists; will process its memberships." `
                -foregroundcolor Yellow
        }
        Else {
            $Parameters = @{
                Name            = $GroupName
                SamAccountName  = $GroupName
                GroupScope      = 'Universal'
                GroupCategory   = 'Security'
                Path            = $OU
                PassThru        = $true
                ErrorAction     = 'Stop'
        }
        If (-not [string]::IsNullOrWhiteSpace($ShareGroup.description)) {
            $Parameters.Description = $ShareGroup.description
        }
        Write-Host "`n[$GroupName] Creating universal security group..." `
            -ForegroundColor Cyan
        $ExistingGroup = New-ADGroup @Parameters

        Set-ADObject `
            -Identity $ExistingGroup.DistinguishedName `
            -ProtectedFromAccidentalDeletion $true `
            -ErrorAction Stop
      }
      $ShareGroupsByName[$GroupName] = $ExistingGroup
    }
    catch {
        $Stats.Errors++
        Add-LogEntry 'ERROR' "Could not prepare '$GroupName': $($_.Exception.Message)"
        Write-Host "[$GroupName] Failed; see the log." -ForegroundColor Red
    }
}

# Pass 2: Process both membership columns.
ForEach ($ShareGroup in $ShareGroups) {
    $GroupName = ([string] $ShareGroup.name).Trim()

    If (-not $ShareGroupsByName.ContainsKey($GroupName)) {
        continue
    }

    $ExistingGroup = $ShareGroupsByName[$GroupName]

    # "members" are added to this share group.
    If (-not [string]::IsNullOrWhiteSpace($ShareGroup.members)) {
        foreach ($Member in $(Sharegroup.members -split ';')) {
            $Member = $Member.Trim()
            If (-not $Member) { continue }

            $RoleMatches =@(
                Get-ADGroup -Filter { Name -eq $Member } -ErrorAction Stop
            )

            If ($RoleMatches.Count -ne 1) {
                throw "Expected on role group named '$Member'; found $($RoleMatches.Count)."
            }
            Add-ADGroupMember `
                -Identity $ExistingGroup.DistinguishedName `
                -Members $RoleMatches[0].DistinguishedName `
                -ErrorAction Stop
            Write-Host "Added role group '$Member' to share group '$GroupName'." -ForegroundColor Cyan
    }
}

# "memberof" means this share group becomes a member of that other group.
If (-not [string]::IsNullOrWhiteSpace($ShareGroup.memberof)) {
    $ParentName = $ShareGroup.memberof.Trim()

    try {
        If ($ShareGroupsByName.ContainsKey($ParentName)) {
            $ParentGroup = $ShareGroupsByName[$ParentName]
        }
        Else {
            $ParentGroup = Get-ADGroup `
                -Identity $ParentName
                -ErrorAction Stop
        }

        Add-ADGroupMember `
            -Identity $ParentGroup.DistinguishedName `
            -Members $ExistingGroup.DistinguishedName `
            -ErrorAction Stop

        Write-Host "Added share group '$GroupName' to parent group '$ParentName'." -ForegroundColor Cyan

    }
    Catch {
        $Stats.Errors++
        Add-LogEntry 'ERROR' 'Could not add $GroupName' to '$ParentName': $($_.Exception.Message"
    }
  }
}

$Stats['ShareGroups'] = @(
    $ShareGroupsByName.Values | ForEach-Object {
        [pscustomobject]@{
            Name = $_.Name
            SID  = $_.SID.Value
        }
    }
)

return $Stats

Add-LogEntry 'INFO' "Share group creation finished with $($Stats.Errors) error(s) and $($Stats.Warnings) warning(s)."
