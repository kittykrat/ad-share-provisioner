#-----------------------------------------------------------
# Author:       : 
# FileName      : 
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

Get-ADGroup -Filter "Name -like 'Share_TEST_*'" | Set-ADObject -ProtectedFromAccidentalDeletion $false
Get-ADGroup -Filter "Name -like 'Role_TEST_*'" | Set-ADObject -ProtectedFromAccidentalDeletion $false
