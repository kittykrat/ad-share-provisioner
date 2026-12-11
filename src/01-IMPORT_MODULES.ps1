#-----------------------------------------------------------
# Author:       : kittykrat
# FileName      : 01-IMPORT_MODULES.ps1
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
  [String] $LogFile
)

#-----------------------------------------------------------
# INITIALIZATION & DECLARATIVES
#-----------------------------------------------------------

$Stats = [ordered]@{"PrereqPassed"=$false; "NumofChecks"=0; "Errors"=0; "Warnings"=0;}

#-----------------------------------------------------------
# FUNCTIONS
#-----------------------------------------------------------

Function CheckPrerequisites
{
  $PrerequesitesFailed = 0

  # 1: This script needs to run with elevated privileges.
  $CurrentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
  If (!$CurrentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator))
  {
    Add-LogEntry "ERROR" "[PREREQUISITES] Script must be run with elevated privileges."
    $PrerequesitesFailed++
  }
  Else
  {
    Add-LogEntry "INFO" "[PREREQUISITES] Script is running with elevated privileges."
    $Stats["NumofChecks"]++
  }
  # 2: The Active Directory module is required for the proper execution of this script.
  If (Get-Module -ListAvailable -Name ActiveDirectory)
  {
    Import-Module ActiveDirectory
    Add-LogEntry "INFO" "[PREREQUISITES] Active Directory module imported."
    $Stats["NumofChecks"]++
  }
  Else
  {
    Add-LogEntry "ERROR" "[PREREQUISITES] Active Directory module not available."
    $PrerequesitesFailed++
  }
  # 3: The Exchange Powershell Snap-In is required for the proper execution of this script.
  Try
  {
    Add-PSSnapin Microsoft.Exchange.Management.PowerShell.SnapIn
    Add-LogEntry "INFO" "[PREREQUISITES] Exchange Powershell Snap-In loaded."
    $Stats["NumofChecks"]++
  }
  Catch
  {
    Add-LogEntry "ERROR" "[PREREQUISITES] Exchange Snap-In not available."
    $PrerequesitesFailed++
  }

  # 4: The Exchange Library Microsoft.Exchange.ManagedLexRuntime.MppgRruntime.dll is required for the proper execution of this script.
  # Replace $ExchangeDLLPath with your actual 'Microsoft.Exchange.ManagedLexRuntime.MppgRruntime.dll' file."
  $ExchangeDLL = "$ExchangeDLLPath"
  If ((!(Test-Path $ExchangeDLL)) -and $EnableMailbox)
  {
    Add-LogEntry "ERROR" "[PREREQUISITES] $ExchangeDLL doesn't exist and mailbox creation was requested."
    $PrerequesitesFailed++
  }
  Else
  {
    Add-LogEntry "INFO" "[PREREQUISITES] $ExchangeDLL is present."
    $Stats["NumofChecks"]++
  }
  # If one or more prerequisites haven't been met, stop the execution of the script.
  If ($PrerequisitesFailed -ne 0)
  {
    Write-Host "Some prerequisites haven't been met. Stopping Execution. Check $LogFile for more details."
    exit
  }
  $Stats["PrereqPassed"]=$true
}

#-----------------------------------------------------------

# Create LogFile and add first message
Add-Content -Path $LogFile -Value "$(Get-TimeStamp) INFO: User $env:Username running 01-IMPORT_MODULES.ps1 from $env:computername"
CheckPrerequisites
Add-LogEntry "INFO" "01-IMPORT_MODULES.ps1 has successfully completed."
