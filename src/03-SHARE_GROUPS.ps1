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
    [string] $LogFile
    [string] $InitialDirectory
)

#-----------------------------------------------------------
# INITIALIZATION & DECLARATIVES
#-----------------------------------------------------------

$Stats = [ordered]@{"Valid-CSV"=@($true,$false); "Errors"=0; "Warnings"=0}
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
$grouppath= "OU=Groups,OU="? # Need example OU to put here...
.

#-----------------------------------------------------------
# FUNCTIONS
#-----------------------------------------------------------

Function Get-FileName($InitialDirectory)
{



}

