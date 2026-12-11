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
#requires -Modules ActiveDirectory
#requires -Version 5.1
[CmdletBinding()]
param()

#-----------------------------------------------------------
# INITIALIZATION & DECLARATIVES
#-----------------------------------------------------------

$Stats = [ordered]@{"PrereqPassed"=false; "NumofChecks"=0; "Valid-CSV"=@($false,$false); "Errors"=0; "Warnings"=0}
$Now Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$LogFile = "$PSScriptRoot\Log\$Now.log"
Add-Content -Path $LogFile -Value "$(Get-TimeStamp) INFO: helper.ps1 loaded`n-----------------------------------------------------------"
#-----------------------------------------------------------
# FUNCTIONS
#-----------------------------------------------------------

# Function to add log entries, then increment the count of 'WARNING' and 'ERROR' count.
Function Add-LogEntry($Level, $Message)
{
  $LogMessage = "$(Get-TimeStamp) ${Level}: $Message"
  Add-Content -Path $LogFile -Value $LogMessage
  Switch ($Level) {
    "WARNING" { $Stats["Warnings"]++ ; Break}
    "ERROR" { $Stats["Errors"]++ ; Break}
  }
}

# Function to grab the current timestamp for the running log.
Function Get-TimeStamp
{
  Return "[{0:MM/dd/yy} {0:HH:mm:ss}]" -f (Get-Date)
}

# Function for testing purposes, to put breakpoints in the script in-case the script keeps running without an error message stopping the execution.
Function Confirmation-Check()
{
  Write-Host "`nCheckpoint Reached.`n" -BackgroundColor Black -ForegroundColor Green
  $Confirmation = Read-Host "`nProceed to next step? YES/NO"

  If ($Confirmation -ne 'YES')
  {
    Add-LogEntry "INFO" "User aborted the execution of the script."
  }
}

Function Calc-Stats 
{
  param($StepStats, $StepName)

  If ($StepName -eq 'Import-Modules')
  {
    $script:Stats["PrereqPassed"]  = [bool]$StepStats.PrereqPassed
    $script:Stats["NumofChecks"]   = [int]$StepStats.NumofChecks
    $script:Stats["Errors"]       += [int]$StepStats.Errors
    $script:Stats["Warnings"]     += [int]$StepStats.Warnings
  }
  If ($StepName -eq 'Ingest-Roles')
  {
    $script:Stats[""] =
    $script:Stats["Valid-CSV"][0] = [bool]($StepStats.'Valid-CSV'[0])
    $script:Stats["Errors"]   += [int]$StepStats.Errors
    $script:Stats["Warnings"] += [int]$StepStats.Warnings
  }
  If ($StepName -eq 'Share-Group')
  {
    $script:Stats["Valid-CSV"][1] = [bool]($StepStats.'Valid-CSV'[1])
    $script:Stats["Errors"]   += [int]$StepStats.Errors
    $script:Stats["Warnings"] += [int]$StepStats.Warnings
  }
  $script:Stats
}
