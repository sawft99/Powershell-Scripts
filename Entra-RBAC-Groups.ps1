#Generate role groups in Entra based on job titles

#Creates group name in all lower case. Set to $false to keep formatting. 'IT Admin' becomes 'it admin'
$AllLowerCase = $true
#Rreplace spaces with underscores in created groups. 'IT Admin' becomes 'IT_Admin'
$UnderscoreInsteadOfSpace = $true
#Excludes promotion positions, for example "Sysadmin I", "Sysadmin II", and "Sysadmin III" would just have a "Sysadmin" role group created
#If excluding promotions you may want to change the dynamic rule for these groups to "startwith" or something similar
$ExcludePromotions = $true
$Prefix = 'role-'
#Pretend to run if set to $true. Allows you to see groups that would be created, skipped, etc.
$DryRun = $true
$JobTitleExclusions = @(
    'external',
    'it_admin',
    'it_limited_admin',
    'mailbox_only',
    'service',
    'service_no_mfa',
    'testing',
    'visitor'
)

#---------

Clear-Host

Write-Host '===========================
Dynamic Role Group Creaiton
===========================
'

#Connect to MSGraph service with needed permissions
$GraphConnectionCheck = Get-MgContext
if ($null -eq $ConnectionCheck) {
    Write-Output 'No MgGraph session found, connecting...'
    Connect-MgGraph -NoWelcome -Scopes @(
    "AuditLog.Read.All",
    "Calendars.ReadWrite",
    "CustomSecAttributeAssignment.Read.All",
    "CustomSecAttributeAssignment.ReadWrite.All",
    "Directory.AccessAsUser.All",
    "Directory.Read.All",
    "Directory.ReadWrite.All",
    "Email",
    "Group.Read.All",
    "GroupMember.Read.All",
    "Organization.Read.All",
    "Openid",
    "Policy.Read.All",
    "Profile",
    "Reports.Read.All",
    "UserAuthenticationMethod.Read.All",
    "UserAuthenticationMethod.ReadWrite.All",
    "User.Read",
    "User.Read.All",
    "User.ReadWrite.All",
    "User.RevokeSessions.All"
)
    $GraphConnectionCheck = Get-MgContext
    if ($null -eq $GraphConnectionCheck) {
        Write-Output 'Issue connecting to Mg-Graph, exiting...'
        exit 1
    } else {
        Write-Output 'Mg-Graph connected!
        '
    }
}

#Collect Entra info about groups and job titles
Write-Host 'Gathering group and job title info...
'
$ExistingGroups = Get-MgGroup -Property DisplayName,Id -All | Sort-Object -Property DisplayName
$ExistingTitles = (Get-MgUser -All -Property JobTitle | Where-Object -Property JobTitle -ne $null | Select-Object -Unique -Property JobTitle | Sort-Object -Property JobTitle).JobTitle

#Exclude promotion titles if set to $true
if ($ExcludePromotions -eq $true) {
    $ExistingTitles = foreach ($JobTitle in $ExistingTitles) {
        $JobTitle.TrimEnd(' I ')
    }
    $ExistingTitles = $ExistingTitles | Select-Object -Unique
    Remove-Variable JobTitle
}

#Begin creating groups
foreach ($JobTitle in $ExistingTitles) {
    #Check if in exclusion
    if ($JobTitle -in $JobTitleExclusions) {
        Write-Host -ForegroundColor Yellow "Title: $($JobTitle) is in the exclusion group, skipping..."
    } else {
        #Create new group name and format with desired options
        $NewGroupName = @(
            $JobTitleForGroupName = $JobTitle
            if ($UnderscoreInsteadOfSpace -eq $true) {
                $JobTitleForGroupName = $JobTitleForGroupName.Replace(' ','_')
            }
            if ($AllLowerCase -eq $true) {
                $JobTitleForGroupName = $JobTitleForGroupName.ToLower()
            }
            $Prefix + $JobTitleForGroupName
        )
        #Check if group already exists in Entra
        if ($NewGroupName -in $ExistingGroups.DisplayName) {
            Write-Host -ForegroundColor Yellow "Title: $($JobTitle) already has a group, skipping..."
        } else {
            #Create group info
            $Params = @{
                DisplayName = "$NewGroupName"
                Description = "Role group for $($JobTitle)"
                MailEnabled = $false
                MailNickName = "$NewGroupName"
                SecurityEnabled = $true
                GroupTypes = @("DynamicMembership")
                MembershipRule = "(user.jobtitle -eq ""$JobTitle"")"
                MembershipRuleProcessingState = "On"
            }
            Write-Host "Title: $($JobTitle) is getting group $($Params.DisplayName)"
            if ($DryRun -eq $false) {
                New-MgGroup -BodyParameter $params | Out-Null
            }
        }
    }
}

Disconnect-MgGraph | Out-Null
