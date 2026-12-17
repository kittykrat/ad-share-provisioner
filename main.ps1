#-----------------------------------------------------------
# Author:       : kittykrat
# FileName      : main.ps1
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
    [Parameter(Mandatory)]
    [ValidateSet('TEST', 'STAGING', 'PRODUCTION')]
    [string] $Environment,

    [string] $CSV
)

#-----------------------------------------------------------
# INITIALIZATION & DECLARATIVES
#-----------------------------------------------------------

$ErrorActionPreference = 'Stop'

# Load shared logging and run statistics.
. "$PSScriptRoot\tools\helper.ps1"
$LogFile = $script:LogFile
$InitialDirectory = Join-Path $PSScriptRoot 'samples'

Add-LogEntry 'INFO' "Starting as $env:USERNAME on $env:COMPUTERNAME"

#-----------------------------------------------------------
# FUNCTIONS
#-----------------------------------------------------------

function Invoke-ModuleChecks {
    param([Parameter(Mandatory)][string] $LogFile)

    . "$PSScriptRoot\src\01-IMPORT_MODULES.ps1" -LogFile $LogFile
    return $Stats
}

function Invoke-RoleIngestion {
    param(
        [Parameter(Mandatory)][string] $Environment,
        [Parameter(Mandatory)][string] $LogFile,
        [Parameter(Mandatory)][string] $InitialDirectory,
        [string] $CSV
    )

    . "$PSScriptRoot\src\02-ROLE_INGESTION.ps1" `
        -Environment $Environment `
        -CSV $CSV `
        -LogFile $LogFile `
        -InitialDirectory $InitialDirectory
    return $Stats
}

Function Invoke-ShareGroup {
    param(
        [Parameter(Mandatory)][string] $LogFile,
        [Parameter(Mandatory)][string] $InitialDirectory,
        [string] $CSV
    )

    . "$PSScriptRoot\src\03-SHARE_GROUPS.ps1" `
        -CSV $CSV `
        -LogFile $LogFile `
        -InitialDirectory $InitialDirectory
    return $Stats
}

Function Invoke-CreateFolder {
    param(
        [Parameter(Mandatory)][string] $LogFile,
        [Parameter(Mandatory)][object[]] $ShareGroup
    )

    . "$PSScriptRoot\src\04-CREATE_FOLDER.ps1" `
        -LogFile $LogFile `
        -Sharegroup $Sharegroup
    return $Stats
}

Function Write-StatusLine {
    param(
        [string] $Label,
        [bool] $Value
    )

    Write-Host "$Label " -foregroundcolor Gray -NoNewLine

    If ($Value) {
        Write-Host 'True' -foregroundcolor Green
    }
    Else {
        Write-Host 'False' -foregroundcolor Red
    }
}

#-----------------------------------------------------------
# START SCRIPT
#-----------------------------------------------------------

#-----------------------------------------------------------
# 01-IMPORT_MODULES.ps1 checks
#-----------------------------------------------------------

try {
    $ErrorsBeforeModuleChecks = [int] $script:Stats.Errors
    $ImportModules = Invoke-ModuleChecks -LogFile $LogFile
}
catch {
    Add-LogEntry 'ERROR' "Module checks failed: $($_.Exception.Message)"
    Write-Host "Module checks failed. See log: $LogFile" -ForegroundColor Red
    exit 1
}

$ModuleCheckErrors = [int] $script:Stats.Errors - $ErrorsBeforeModuleChecks
if ($null -eq $ImportModules -or
    -not $ImportModules.PrereqPassed -or
    $ImportModules.Errors -gt 0 -or
    $ModuleCheckErrors -gt 0) {
    Add-LogEntry 'ERROR' 'Prerequisite checks failed; stopping before role ingestion.'
    Write-Host "Prerequisite checks failed. See log: $LogFile" -ForegroundColor Red
    exit 1
}

$script:Stats['PrereqPassed'] = [bool] $ImportModules.PrereqPassed
$script:Stats['NumofChecks'] = [int] $ImportModules.NumofChecks
Write-Host "`nPrerequisite checks completed.`n" -ForegroundColor DarkGray

#-----------------------------------------------------------
# 02-ROLE_INGESTION.ps1 checks
#-----------------------------------------------------------

try {
    $ErrorsBeforeRoleIngestion = [int] $script:Stats.Errors
    $IngestRoles = Invoke-RoleIngestion `
        -Environment $Environment `
        -CSV $CSV `
        -LogFile $LogFile `
        -InitialDirectory $InitialDirectory
}
catch {
    Add-LogEntry 'ERROR' "Role ingestion failed: $($_.Exception.Message)"
    Write-Host "Role ingestion failed. See log: $LogFile" -ForegroundColor Red
    exit 1
}

$RoleIngestionErrors = [int] $script:Stats.Errors - $ErrorsBeforeRoleIngestion
$RoleCsvStatus = @($IngestRoles.'Valid-CSV')
if ($null -eq $IngestRoles -or
    $RoleCsvStatus.Count -lt 1 -or
    -not $RoleCsvStatus[0] -or
    $IngestRoles.Errors -gt 0 -or
    $RoleIngestionErrors -gt 0) {
    Add-LogEntry 'ERROR' 'Role ingestion did not complete successfully.'
    Write-Host "Role ingestion did not complete successfully. See log: $LogFile" -ForegroundColor Red
    exit 1
}

$script:Stats['Valid-CSV'][0] = [bool] $RoleCsvStatus[0]
Add-LogEntry 'INFO' 'Role ingestion completed successfully.'

#-----------------------------------------------------------
# 03-SHARE_GROUPS.ps1 checks
#-----------------------------------------------------------

try {
    $ErrorsBeforeShareGroup = [int] $script:Stats.Errors
    $ShareGroup = Invoke-ShareGroup `
        -Environment $Environment `
        -CSV $CSV `
        -LogFile $LogFile `
        -InitialDirectory $InitialDirectory
}
catch {
    Add-LogEntry 'ERROR' "Share Group creation failed: $($_.Exception.Message)"
    Write-Host "Share Group creation failed. See log: $LogFile" -ForegroundColor Red
    exit 1
}

$ShareGroupErrors = [int] $script:Stats.Errors - $ErrorsBeforeShareGroup
$ShareCsvStatus = @($ShareGroup.'Valid-CSV')
if ($null -eq $ShareGroup -or
    $ShareCsvStatus.Count -lt 1 -or
    -not $ShareCsvStatus[1] -or
    $ShareGroup.Errors -gt 0 -or
    $ShareGroupErrors -gt 0) {
    Add-LogEntry 'ERROR' 'Share Group creation did not complete successfully.'
    Write-Host "Share Group creation did not complete successfully. See log: $LogFile" -ForegroundColor Red
    exit 1
}

$script:Stats['Valid-CSV'][1] = [bool] $ShareCsvStatus[1]
Add-LogEntry 'INFO' 'Share Group creation completed successfully.'

#-----------------------------------------------------------
# 04-CREATE_FOLDER.ps1 checks
#-----------------------------------------------------------

try {
    $ErrorsBeforeFolderCreation = [int] $script:Stats.Errors
    $CreateFolder = Invoke-CreateFolder `
        -LogFile $LogFile `
        -Sharegroup $Sharegroup.Sharegroups
}
catch {
    Add-LogEntry 'ERROR' "Folder creation failed: $($_.Exception.Message)"
    Write-Host "Folder creation failed. See log: $LogFile" -ForegroundColor Red
    exit 1
}

$FolderCreationErrors = [int] $script:Stats.Errors - $ErrorsBeforeFolderCreation
if ($null -eq $CreateFolder -or
    $CreateFolder.Errors -gt 0 -or
    $FolderCreationErrors -gt 0) {
    Add-LogEntry 'ERROR' 'Folder creation did not complete successfully.'
    Write-Host "Folder creation did not complete successfully. See log: $LogFile" -ForegroundColor Red
    exit 1
}

Add-LogEntry 'INFO' 'Folder creation completed successfully.'

#-----------------------------------------------------------

$RunStats = $script:Stats
Write-Host "`nRun summary" -ForegroundColor Yellow
Write-Host "Prerequisite checks passed: $($RunStats.PrereqPassed)"
Write-Host "Prerequisite checks run:    $($RunStats.NumofChecks)"
Write-Host "Role CSV accepted:          $($RunStats['Valid-CSV'][0])"
Write-Host "Errors logged:              $($RunStats.Errors)"
Write-Host "Warnings logged:            $($RunStats.Warnings)"

Add-LogEntry 'INFO' 'main.ps1 completed.'
