#-----------------------------------------------------------
# Author:       : kittykrat
# FileName      : main.ps1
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

$Stats = [ordered]@{"PrereqPassed"=$false; "NumofChecks"=0; "Valid-CSV"=@{$false,$false); "Errors"=0; "Warnings"=0}
$Now = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$LogFile = "$PSScriptRoot\Log\$Now.log"
$CurrentRun Add-Content -Path $LogFile -Value "$(Get-TimeStamp) INFO: User $env:Username running 'main.ps1' from $env:computername`n-----------------------------------------------------------"
. "$PSScriptRoot\tools\helper.ps1"
$Domain=$env:USERDOMAIN
$InitialDirectory = "$PSScriptRoot/Samples"

#-----------------------------------------------------------
# FUNCTIONS
#-----------------------------------------------------------

Function Import-Modules
{
param(
  $Now,
  $LogFile,
  $Stats
  )
  . "$PSScriptRoot\src\01-IMPORT_MODULES.ps1" -LogFile $LogFile
  return $Stats
}

Function Ingest-Roles
{
param(
  $Now,
  $LogFile,
  $Stats
  )
  . "$PSScriptRoot\src\02-ROLE_INGESTION.ps1" -LogFile $LogFile
  return $Stats
}

Function Share-Group
{
  param(
  $Now,
  $LogFile,
  $Stats
  )
  . "$PSScriptRoot\src\03-SHARE_GROUPS.ps1" -LogFile $LogFile
  return $Stats
}

Function Create-Folder
{
  param(
  $Now,
  $LogFile,
  $Stats
  )
  . "$PSScriptRoot\src\04-CREATE_FOLDER.ps1" -LogFile $LogFile
  return $Stats
}

Function Start-Script
{
  Write-Host "`nRunning Prerequesite Checks" -BackgroundColor Black -ForegroundColor Yellow -NoNewline
  sleep 1
  Write-Host "." -BackgroundColor Black -ForegroundColor Yellow -NoNewline
  sleep 1
  Write-Host "." -BackgroundColor Black -ForegroundColor Yellow -NoNewline
  sleep 1
  Write-Host "." -BackgroundColor Black -ForegroundColor Yellow -NoNewline
  sleep 2
}

#-----------------------------------------------------------
# START SCRIPT
#-----------------------------------------------------------

Start-Script

# --- STEP 1: IMPORT_MODULES ---

$ImportModules = Import-Modules -Now $Now -LogFile $LogFile

Write-Host "`n`nPrerequesite Checks completed.`n" -ForegroundColor DarkGray

$ADDTOTAL = Calc-Stats -StepStats $ImportModules -StepName 'Import-Modules'

#-----------------------------------------------------------
