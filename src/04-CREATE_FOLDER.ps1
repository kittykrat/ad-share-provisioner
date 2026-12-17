#-----------------------------------------------------------
# Author:       : kittykrat
# FileName      : 04-CREATE_FOLDER.ps1
# Version       : 1.0
# Revision      : 
# Created       : 2026-12-16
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
    [string] $ParentPath,
    [Parameter(Mandatory)]
    [string] $FolderName,
    [Parameter(Mandatory)]
    [string] $TemplatePath,
    [Parameter(Mandatory)]
    [string[]] $ShareGroups
)

#-----------------------------------------------------------
# INITIALIZATION & DECLARATIVES
#-----------------------------------------------------------


#-----------------------------------------------------------
# FUNCTIONS
#-----------------------------------------------------------


Add-LogEntry 'INFO' "Role ingestion finished with $($Stats.Errors) error(s) and $($Stats.Warnings) warning(s)."
