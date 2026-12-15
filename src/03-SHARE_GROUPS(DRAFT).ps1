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
    'Valid-CSV' = @($true, $false)
    Errors      = 0
    Warnings    = 0
}
$GroupCount = [ordered]@{"Role-Created"=0}
$Domain=$env:USERDOMAIN
$group=$null
$groups=$null
$ValidCSV=$null
$groupsmembers=$null
$Now=$null
$grouppath=$null
$memberSamAccountName=$null
$GroupExists=$null
$groupProps=$null
$grouppath= "OU=Groups,OU=File_Shares,OU=Applications,DC=$Domain,DC=EXAMPLE,DC=COM

#-----------------------------------------------------------
# FUNCTIONS
#-----------------------------------------------------------

Function Get-FileName($InitialDirectory)
{
  [System.Reflection.Assembly]::LoadWithPartialName("System.windows.forms") | Out-Null

  $OpenFileDialog = New-Object System.Windows.Forms.OpenFileDialog
  $OpenFileDialog.InitialDirectory = $InitialDirectory
  $OpenFileDialog.ShowDialog() | Out-Null
  $OpenFileDialog.filename
}

Function CountDown($waitMinutes) {

