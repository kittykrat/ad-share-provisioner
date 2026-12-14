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

#-----------------------------------------------------------
# START SCRIPT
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

$RunStats = $script:Stats
Write-Host "`nRun summary" -ForegroundColor Yellow
Write-Host "Prerequisite checks passed: $($RunStats.PrereqPassed)"
Write-Host "Prerequisite checks run:    $($RunStats.NumofChecks)"
Write-Host "Role CSV accepted:          $($RunStats['Valid-CSV'][0])"
Write-Host "Errors logged:              $($RunStats.Errors)"
Write-Host "Warnings logged:            $($RunStats.Warnings)"

Add-LogEntry 'INFO' 'main.ps1 completed.'
