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

    $startTime = get-date
    $endTime = $startTime.addMinutes($waitMinutes)
    $timeSpan = new-timespan $startTime $endTime

    write-host "`nWaiting for Group replication: $waitMinutes minutes..." -backgroundcolor black -foregroundcolor DarkCyan
    while ($timeSpan -gt 0)
        $timeSpan = new-timespan $(get-date) $endTime
        write-host "`r:.padright(40," ")
        write-host $([string]::Format("`rTime Remaining: {0:d2}:{1:d2}:{2:d2}", `
            $timeSpan.hours, `
            $timeSpan.minutes, `
            $timeSpan.seconds)) `
            -nonewline -backgroundcolor black -foregroundcolor DarkCyan
        sleep 1
    }
    write-host ""
}

#-----------------------------------------------------------
# SCRIPT BEGINS
#-----------------------------------------------------------

# Create LogFile and add first message
Add-Content -Path $LogFile -Value "$(Get-TimeStamp) INFO: User $env:Username running 03-SHARE_GROUPS.ps1 from $env:computername"

# Allow the user to pick input CSV
If ($ValidCSV = Get-FileName($PSScriptRoot)) {
    $groups = Import-CSV $ValidCSV
    $Stats["Valid-CSV"][1] =+ $true
    Add-Content -Path $LogFile -Value "$(Get-TimeStamp) INFO: Working with $ValidCSV."
    }
    Else {
        Add-Content -Path $LogFile -Value "$(Get-TimeStamp) ERROR: No valid CSV was presented. Exiting."
        Write-Host "ERROR: No valid CSV was presented. Exiting."
        exit
    }

Write-Host "$grouppath TEST"

# Loop through the CSV
    foreach ($group in $groups)
{
    $groupname=""
    $groupProps = @{

    Name          = $group.name
    Path          = $grouppath
    GroupScope    = "Universal"
    GroupCategory = "Security"
    Description   = $group.description


    }#end groupProps
    $groupname= $group.name
    Write-Host "Creating Group $groupname" -foregroundcolor yellow
    Add-LogEntry "INFO" "Creating Group $groupname"
    Try {
        # Check if Group already exists
        $GroupExists = Get-ADGroup -id $groupname -ErrorAction Stop
        Write-host -foregroundcolor red "$groupname already exists ...skipping !`n"
    }
    Catch {
        Try {
            New-ADGroup @groupProps
            Write-host "$groupname group created !`n" -foregrouncolor yellow
            Add-LogEntry "INFO" "$groupname group created"
            $GroupCount["Role-Created"]++
            Write-Host "Preventing accidental deletion of $Groupname" -foregroundcolor yellow
            Add-LogEntry "INFO" "Preventing accidental deletion of $GroupName"
            Get-ADObject -SearchBase $grouppath -filter {Name -eq $groupname} | Set-ADObject -ProtectedFromAccidentalDeletion $true
        }
        Catch {
            $Message = "An error has occurred while creating Security Group $groupname."
            $ErrorMessage = $_.Exception.Message
            Write-Host -foregroundcolor Red $Message $ErrorMessage
            Add-LogEntry "ERROR" "$Message : $ErrorMessage"
        }
    }
}
# Wait to allow groups to be visible in AD

If ($GroupCount.'Role-Created' -gt 1){
    Countdown .25
}
# Modify groups for Member of
# Loop through the CSV
    foreach ($group in $groups)
    {
        Write-Host "Adding" $group.name "as Member of" $group.memberof -foregroundcolor Green
        $Addmemberoflog = "Adding" $group.name "as Member of" $group.memberof
        Add-LogEntry "INFO" $Addmemberoflog
        Add-AdGroupMember -Identity $group.memberof -Members $group.name
    }
Write-host

# Add group Members
foreach ($group in $groups)
{
    $groupmembers=$group.members.Split(";")
        foreach ($member in $groupmembers)
        {
        If($member -ne ""){
        write-host "adding memebr" $member "to" $group.name -foregroundcolor cyan
        $Addmemberslog = "Adding member " + $member + " to " + $group.name
        Add-LogEntry "INFO" $Addmemberslog
        #
        # Get the SAMAccountname for the group to be able to add it
        #
        $memberSAMAccountName=get-adgroup -filter {name -eq $member} -Properties * |select -Property SamAccountname
        Add-AdGroupMember -Identity $group.name -Members $memberSamAccountName
        }
        Else {
            Write-host "Group" $group.name "has no members !" -forgroundcolor cyan
        }
    }
}

$Template = $group.template
return $Template
write-host $Template


Add-LogEntry "INFO" "03-SHARE_GROUPS.ps1 has successfully completed.
Add-Content -Path $LogFile -Value "--------------------------------------------------------------"
