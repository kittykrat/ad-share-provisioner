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
    [object[]] $Sharegroups
)

#-----------------------------------------------------------
# INITIALIZATION & DECLARATIVES
#-----------------------------------------------------------

$ErrorActionPreference = "Stop"
$Stats = [ordered]@{"Errors"=0; "Warnings"=0}
$Domain=$env:USERDOMAIN
$Config = @{
    ShareRoot = 'C:\PATH\TO\TARGET\FOLDER\LOCATION'

    Templates = @{
        TEMPLATE-1 = "C:\PATH\TO\TEMPLATE\FOLDER\LOCATION\TEMPLATE-1"
        TEMPLATE-2 = "C:\PATH\TO\TEMPLATE\FOLDER\LOCATION\TEMPLATE-2"
    }
}

#-----------------------------------------------------------
# FUNCTIONS
#-----------------------------------------------------------

# Function that would validate paths, names, groups, and templates
Function Test-ShareProvisionRequest
{
    # Display available templates

    Write-Host "Available Templates:"

    $Config.Templates.Keys | Sort-Object | ForEach-Object {
        Write-Host "- $_"
    }

    # Select template
    $TemplateName = Read-Host "Select a template"

    If (-not $Config.Templates.ContainsKey($TemplateName)) {
        throw "Invalid template selected."
    }

    # Build paths
    $TemplatePath = $Config.Templates[$TemplateName]

    #Enter custom folder name
    $FolderName = Read-Host "Enter the new folder name"

    $DestinationPath = Join-Path -Path $Config.ShareRoot -ChildPath $FolderName

    # Validate folder name

    If (
        [string]::IsNullOrWhiteSpace($FolderName) -or
        $FolderName -in @(".", "..") -or
        $FolderName -match '[\\/:*?<>|]' -or
        $FolderName.EndsWith('.') -or
        $FolderName.EndsWith(' ')
    ) {
        throw "Invalid folder name"
    }

    # Validate template
    If (-not(Test-Path -LiteralPath $TemplatePath -PathType Container)) {
        throw "Template directory does not exist: $TemplatePath"
    }

    # Prevent accidental reuse
    If (Test-Path -LiteralPath $DestinationPath) {
        throw "Destination already exists: $DestinationPath"
    }
    return [pscustomobject]@{
        DestinationPath = $DestinationPath
        TemplatePath    = $TemplatePath
    }
}

# Create the root directory
Function New-ShareDirectory($DestinationPath)
{
    New-Item `
        -Path $DestinationPath `
        -ItemType Directory `
        -ErrorAction Stop | Out-Null

    If (-not (Test-Path -LiteralPath $DestinationPath -PathType Container)) {
        throw "Destination directory does not exist: $DestinationPath"
    }
}

# Configure inheritance and NTFS permissions
function Set-ShareDirectoryAcl {
    param(
        [Parameter(Mandatory)]
        [string] $Path
    )

    $acl = Get-Acl -LiteralPath $Path -ErrorAction Stop

    # Disable parent inheritance and keep existing inherited entries as explicit rules.
    $acl.SetAccessRuleProtection($true, $true)

    $identity = [System.Security.Principal.NTAccount]::new(
        "$Domain\Share_TEST_All_Users"
    )
    $sid = $identity.Translate(
        [System.Security.Principal.SecurityIdentifier]
    )

    $rule = [System.Security.AccessControl.FileSystemAccessRule]::new(
        $sid,
        [System.Security.AccessControl.FileSystemRights]::ReadAndExecute,
        [System.Security.AccessControl.InheritanceFlags]::None,
        [System.Security.AccessControl.PropagationFlags]::None,
        [System.Security.AccessControl.AccessControlType]::Allow
    )

    $acl.SetAccessRule($rule)
    Set-Acl -LiteralPath $Path -AclObject $acl -ErrorAction Stop
}

# Deploy the selected template's child folders
Function Copy-ShareTemplate($TemplatePath, $DestinationPath)
{
    # Copy all template contents
    Write-Host "Copying folder contents to: $DestinationPath"
    robocopy $TemplatePath $DestinationPath /E /COPY:DAT /DCOPY:DAT /R:2 /W:2 | Out-Null

    if ($LASTEXITCODE -ge 8) {
        throw "Robocopy failed with exit code $LASTEXITCODE"
    }
}

# Verify expected permissions
Function Test-ShareDirectoryAcl
{

}

# Coordinate the complete workflow
Function Invoke-ShareProvisioning
{
    $request = Test-ShareProvisionRequest
    New-ShareDirectory -DestinationPath $request.DestinationPath

    $allUsersGroups = @(
        $ShareGroups | Where-Object { $_.Name -like '*_ALL_USERS' }
    )

    If ($allUsersGroups.Count -ne 1) {
        throw "Expected one group ending in 'ALL_USERS'; found $($allUsersGroups.Count)."
    }
    
    Set-ShareDirectoryAcl -DestinationPath $request.DestinationPath -Groupsid $allUsersGroups[0].SID
    Copy-ShareTemplate -TemplatePath $request.TemplatePath -DestinationPath $request.DestinationPath
    Write-Host "Folder created successfully: $DestinationPath"
}

#-----------------------------------------------------------
# SCRIPT BEGINS
#-----------------------------------------------------------

Add-LogEntry 'INFO' "Role ingestion finished with $($Stats.Errors) error(s) and $($Stats.Warnings) warning(s)."
