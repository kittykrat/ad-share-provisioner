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
