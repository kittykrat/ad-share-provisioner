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
  HelpMEssage = "Please choose an environment. Allowed entries: 'TEST', 'STAGING', 'PRODUCTION'"
  )][ValidateSet("TEST", "STAGING", "PRODUCTION")][String] $Environment,
  [Switch] $Users,
  [Switch] $Admins,
  [Switch] $Apps,
  [String] $CSV,
  [String] $LogFile,
  [String] $InitialDirectory
)

#-----------------------------------------------------------
# INITIALIZATION & DECLARATIVES
#-----------------------------------------------------------

$ErrorActionPreference = "Stop"
$Stats = [ordered]@{"Valid-CSV"=@($false,$false); "Errors"=0; "Warnings"=0;}
$Domain = $env:USERDOMAIN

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
  [System.Reflection.Assembly]::LoadWithPartialName("System.windows.forms") | Out-Null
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
    $Stats["Valid-CSV"][0] += $true
    $Confirmation = Read-Host "`nLooks like that CSV file contains $NumberOfRoles roles in the following format:`n`n$Sample`n`nAre you sure you want to proceed? YES/NO"
  }
  Catch
  {
    $ErrorMessage = $_.Exception.Message
    Add-LogEntry "ERROR" "An error occurred while importing the CSV file : $ErrorMessage"
    Write-Host "An error occurred while importing the CSV file : $ErrorMessage"
    $Stats["Valid-CSV"] += $false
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

  ForEach($Role in $ADRoles) {

    # Get Name and Path from the source file
    $RoleName = $Role.role
    $RoleNote = $Role.notes
    $Members = $Role.members.Split(";")

    # Display the name and notes of the new Application Role
    Write-Host -Foregroundcolor Yellow "Creating Shared Mailbox $RoleName"
    Add-LogEntry "INFO" "Creating Shared Mailbox $RoleName"
    Try
    {
      # Check if the group already exists
      $GroupExists = Get-DistributionGroup -id $RoleName -ErrorAction Stop
      Write-Host -Foregroundcolor Red "$RoleName already exists ...skipping !`n"
      Add-LogEntry "INFO" "$RoleName already exists. Skipping."
    }
    Catch
    {
      Try
      {
        If ($Admins) 
        {
          $OU = "OU=Administration,OU=Roles,DC=$Domain,DC=example,DC=com"
        }
        Else
        {
          $OU = "OU=User,OU=Roles,DC=$Domain,DC=example,DC=com"
        }
        # Create Mail Enabled Security Group
        New-DistributionGroup -Name $RoleName `
        -Alias $RoleName `
        -Type security `
        -OrganizationalUnit $OU `
        -Notes $RoleNote
        $CreatedRole+=$RoleName
        $CreatedRoleNote+=$RoleNote
        $CreatedRoleMembers+=$Members

        Write-Host -Foregroundcolor Yellow "$RoleName Mail Enabled Security Group Created!`n"
        Add-LogEntry "INFO" "$RoleName mail Enabled Security Group Created."
      }
      Catch
      {
        $Message = "An error has occurred while creating Mail Enabled Secuirty Group $Rolename."
        $ErrorMessage = $_.Exception.MEssage
        Write-Host -Foregroundcolor Red "$Message : $ErrorMessage"
        Add-LogEntry "ERROR" "$Message : $ErrorMessage"
      }
    }
    Sleep(15)
    If ($Members -ne "") {
      ForEach ($Member in $Members) {
      Try
      {
        Get-ADGroup -filter 'name -eq $RoleName' | Add-ADGroupMember -Members $Member
        Add-LogEntry "INFO" "$Member added to $RoleName."
      }
      Catch
      {
        $Message = "An error has occurred while attempting to add $Member to $RoleName."
        $ErrorMessage = $_.Exception.MEssage
        Write-Host -Foregroundcolor Red "$Message : $ErrorMessage"
        Add-LogEntry "ERROR" "$Message : $ErrorMessage"
      }
    }
  }
}

#
# Wait 15 seconds for group to be available on the DC
#

Countdown .25

#
# Hide the groups from the Global Address List
#
ForEach($RoleName in $CreatedRole) {
  Try
  {
    Get-ADGroup -filter 'name -eq $RoleName' | Set-ADObject -ProtectedFromAccidentalDeletion $True
    Set-DistributionGroup $RoleName -HiddenFromAddressListsEnabled $true
    Write-Host -Foregroundcolor Yellow "$RoleName hidden from the Global address list !`n"
    Add-LogEntry "INFO" "$RoleName hidden from the Global Address list."
  }
  Catch
  {
    $Message = "An error has occurred while attempting to hide $RoleName from the Global Address List."
    $ErrorMessage = $_.Exception.Message
    Write-Host -Foregroundcolor Red $Message
    Add-LogEntry "ERROR" "$Message : $ErrorMessage"
  }
}

#
# Update the Group description
#
$Count=0
ForEach($RoleName in $CreatedRole) {
    Try
    {
      Get-ADGroup -filter 'name -eq $RoleName' | Set-ADGroup -Description $CreatedRoleNote[$Count]
      Write-Host -Foregroundcolor Yellow "$RoleName description updated"
      Add-LogEntry "INFO" "$RoleName description updated."
      $Count++
    }
    Catch
    {
      $Message = "An error has occurred while attempting to update the description for $RoleName."
      $ErrorMessage = $_.Exception.Message
      Add-LogEntry "ERROR" "$Message : $ErrorMessage"
      Write-Host -Foregroundcolor Red $Message
    }
  }
}

#-----------------------------------------------------------
# Script Begins
#-----------------------------------------------------------

# Add run to LogFile and add first message
Add-Content -Path $Logfile -Value "$(Get-TimeStamp) INFO: User $env:Username running 02-ROLE_INGESTION.ps1 from $env:computername"

If ($CSV -and (Test-Path $CSV)) {
  $ADRoles = ImportCSV $CSV
  Add-LogEntry "INFO" "Working with $CSV."
  $Stats["Valid-CSV"] += $true
}
Else
{
  Write-Host "No valid CSV was specified. Please select a valid CSV"
  If ($ValidCSV = Get-FileName($PSScriptROot)) 
  {
    $ADRoles = ImportCSV $ValidCSV
    Add-Content -Path $Logfile -Value "$(Get-TimeStamp) INFO: Working with $ValidCSV."

  }
  Else
  {
    Add-Content -Path $Logfile -Value "$(Get-TimeStamp) ERROR: No valid CSV was presented. Exiting."
    Write-Host "ERROR: No valid CSV was presented. Exiting."
    exit
  }
}

ImportRoles

Add-LogEntry "INFO" "02-ROLE_INGESTION.ps1 has successfully completed."
Add-Content -Path $LogFile -Value "----------------------------------------------------------------------------------------------"
