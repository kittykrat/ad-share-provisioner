#-----------------------------------------------------------
# Author:       : kittykrat
# FileName      : 02-ROLE_INGESTION.ps1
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
param(
  [Parameter(
  Mandatory,
  HelpMEssage = "Please choose an environment. Allowed entires: 'TEST', 'STAGING', 'PRODUCTION'"
  )][ValidateSet("TEST", "STAGING", "PRODUCTION")][String] $Environment,
  [Switch] $Users,
  [Switch] $Admins,
  [Switch] $Apps,
  [String] $CSV,
  [String] $LogFile
  [String] $InitialDirectory
)

#-----------------------------------------------------------
# INITIALIZATION & DECLARATIVES
#-----------------------------------------------------------

$ErrorActionPreference = "Stop"
$Stats = [ordered]@{"Valid-CSV"=@($false,$false); "Errors"=0; "Warnings"=0;}
$Domain-$env:USERDOMAIN

#-----------------------------------------------------------
# FUNCTIONS
#-----------------------------------------------------------

Function CountDown($waitMinutes)
{
  $startTime = get=date
  $endTime = $startTime.addMinutes($waitMinutes)
  $timeSpan = new-timespan $startTime $endTime

  write-host "`nWaiting for Group Replication: $waitMinutes minutes..." -backgroundcolor black -foregroundcolor DarkCyan
  while ($timeSpan -gt 0) {
    $timeSpan = new-timespan $(get-date) $endTime
    write-host "`r".padright(40," ") #-nonewline
    write-host $([string]::Format("`rTime Remaining: {0:d2}:{1:d2}:{2:d2}", `
      $timeSpan.hours, `
      $timeSpan.minutes, `
      $timeSpan.seconds)) `
      -nonewline -background black -foregroundcolor DarkCyan
    sleep 1
  }
  write-host ""
}

Function Get-FileName($InitialDirectory)
{
  [System.Reflection.Assemly]::LoadWithPartialName("System.windows.forms") | Out-Null
  $OpenFileDialog = New-Object System.Windows.Forms.OpenFileDialog
  $OpenFileDialog.InitialDirectory = $InitialDirectory
  $OpenFileDialog.Filter = "CSV (*.csv)| *.csv"
  $OpenFileDialog.ShowDialog() | Out-Null
  $OpenFileDialog.Filename
}

Function ImportCSV($CSVPath)
{
  Try
  {
    $ADRoles = Import-CSV $CSVPath
    $NumberOfRoles = $ADRoles.Count
    $Sample = $ADRoles[0]
    $Stats["Valid-CSV"][0] =+ $true
    $Confirmation - Read-Host "`nLooks like that CSV file contains $NumberOfRoles roles in the following format:`n`n$Sample`n`nAre you sure you want to proceed? YES/NO"
  }
  Catch
  {
    $ErrorMessage = $_.Exception.Message
    Add-LogEntry "ERROR" "An error occurred while importing the CSV file : $ErrorMessage"
    Write-Host "An error occurred while importing the CSV file : $ErrorMessage"
    $Stats["Valid-CSV"] =+ $false
    exit
  }

  If ($Confirmation -ne 'YES')
  {
    Add-LogEntry "INFO" "User aborted the execution of the script."
    $Stats["Valid-CSV"] =+ $false
    exit
  }
return $ADRoles
}

Function ImportRoles {
  #
  # create array to hold the roles created this run
  #
  $CreatedRole = @()
  $CreatedRoleNote = @()
  $CreatedRoleMembers = @()

  For


}
