#-----------------------------------------------------------
# Author:       : kittykrat
# FileName      : Helper.ps1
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
    [string] $LogFile
)

# Initialize the shared state if it does not already exist.
if ($null -eq $script:Stats) {
    $script:Stats = [ordered]@{
        PrereqPassed = $false
        NumofChecks  = 0
        'Valid-CSV'  = @($false, $false)
        Errors       = 0
        Warnings     = 0
    }
}

# Create a log beside the repository's tools directory.
if ([string]::IsNullOrWhiteSpace($LogFile)) {
    $RepositoryRoot = Split-Path -Parent $PSScriptRoot
    $LogDirectory = Join-Path $RepositoryRoot 'Log'

    if (-not (Test-Path $LogDirectory)) {
        New-Item -ItemType Directory -Path $LogDirectory | Out-Null
    }

    $Now = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
    $LogFile = Join-Path $LogDirectory "$Now.log"
}

$script:LogFile = $LogFile
New-Item -ItemType File -Path $script:LogFile -Force | Out-Null

Function Get-TimeStamp {
    return '[{0:MM/dd/yy} {0:HH:mm:ss}]' -f (Get-Date)
}

Function Add-LogEntry {
    param(
        [ValidateSet('INFO', 'WARNING', 'ERROR')]
        [string] $Level,

        [Parameter(Mandatory)]
        [string] $Message
    )

    $LogMessage = "$(Get-TimeStamp) ${Level}: $Message"
    Add-Content -Path $script:LogFile -Value $LogMessage -Encoding UTF8

    switch ($Level) {
        'WARNING' { $script:Stats['Warnings']++ }
        'ERROR'   { $script:Stats['Errors']++ }
    }
}

Function Confirmation-Check {
    Write-Host "`nCheckpoint Reached.`n" -ForegroundColor Green
    $Confirmation = Read-Host 'Proceed to next step? YES/NO'

    if ($Confirmation -ne 'YES') {
        Add-LogEntry 'INFO' 'User aborted the execution of the script.'
        return $false
    }

    return $true
}

Function Calc-Stats {
    param(
        [Parameter(Mandatory)]
        [object] $StepStats,

        [Parameter(Mandatory)]
        [string] $StepName,

        [object] $Stats
    )

    switch ($StepName) {
        'Import-Modules' {
            $script:Stats['PrereqPassed'] =
                [bool] $StepStats.PrereqPassed
            $script:Stats['NumofChecks'] =
                [int] $StepStats.NumofChecks
        }

        'Ingest-Roles' {
            $ValidCsvValues = @($StepStats.'Valid-CSV')
            $script:Stats['Valid-CSV'][0] =
                [bool] $ValidCsvValues[0]
        }

        'Share-Group' {
            $ValidCsvValues = @($StepStats.'Valid-CSV')
            $script:Stats['Valid-CSV'][1] =
                [bool] $ValidCsvValues[1]
        }
    }

    $script:Stats['Errors'] += [int] $StepStats.Errors
    $script:Stats['Warnings'] += [int] $StepStats.Warnings

    return $script:Stats
}

Add-LogEntry 'INFO' 'helper.ps1 loaded'
