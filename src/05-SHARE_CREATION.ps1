#-----------------------------------------------------------
# Author:       : kittykrat
# FileName      : 05-SHARE_CREATION.ps1
# Version       : 1.0
# Revision      : 
# Created       : 2026-12-17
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
)

#-----------------------------------------------------------
# INITIALIZATION & DECLARATIVES
#-----------------------------------------------------------

$ErrorActionPreference = "Stop"
$Stats = [ordered]@{"Errors"=0; "Warnings"=0}
$Domain=$env:USERDOMAIN

#-----------------------------------------------------------
# FUNCTIONS
#-----------------------------------------------------------

#-----------------------------------------------------------
# SCRIPT BEGINS
#-----------------------------------------------------------

Add-LogEntry 'INFO' "Starting share creation for environment $Environment.`n"
Write-Host "`nStarting share creation for environment $Environment." -ForegroundColor DarkGreen


Add-LogEntry 'INFO' "Share creation finished with $($Stats.Errors) error(s) and $($Stats.Warnings) warning(s)."
