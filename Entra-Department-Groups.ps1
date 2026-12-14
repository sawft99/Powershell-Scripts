#Generate department groups in Entra based on department names

#Creates group name in all lower case. Set to $false to keep formatting. 'IT Admin' becomes 'it admin'
$AllLowerCase = $true
#Rreplace spaces with underscores in created groups. 'IT Admin' becomes 'IT_Admin'
$UnderscoreInsteadOfSpace = $true
$Prefix = 'department-'
#Pretend to run if set to $true. Allows you to see groups that would be created, skipped, etc.
$DryRun = $true
$DepartmentExclusions = @(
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

Write-Host '=================================
Dynamic Department Group Creation
=================================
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

#Collect Entra info about groups and departments
Write-Host 'Gathering group and department info...
'
$ExistingGroups = Get-MgGroup -Property DisplayName,Id -All | Sort-Object -Property DisplayName
$ExistingDepartments = (Get-MgUser -All -Property Department | Where-Object -Property Department -ne $null | Select-Object -Unique -Property Department | Sort-Object -Property Department).Department

#Begin creating groups
foreach ($Department in $ExistingDepartments) {
    #Check if in exclusion
    if ($Department -in $DepartmentExclusions) {
        Write-Host -ForegroundColor Yellow "Department: $($Department) is in the exclusion group, skipping..."
    } else {
        #Create new group name and format with desired options
        $NewGroupName = @(
            $DepartmentForGroupName = $Department
            if ($UnderscoreInsteadOfSpace -eq $true) {
                $DepartmentForGroupName = $DepartmentForGroupName.Replace(' ','_')
            }
            if ($AllLowerCase -eq $true) {
                $DepartmentForGroupName = $DepartmentForGroupName.ToLower()
            }
            $Prefix + $DepartmentForGroupName
        )
        #Check if group already exists in Entra
        if ($NewGroupName -in $ExistingGroups.DisplayName) {
            Write-Host -ForegroundColor Yellow "Department: $($Department) already has a group, skipping..."
        } else {
            #Create group info
            $Params = @{
                DisplayName = "$NewGroupName"
                Description = "Department group for $($Department)"
                MailEnabled = $false
                MailNickName = "$NewGroupName"
                SecurityEnabled = $true
                GroupTypes = @("DynamicMembership")
                MembershipRule = "(user.department -eq ""$Department"")"
                MembershipRuleProcessingState = "On"
            }
            Write-Host "Department: $($Department) is getting group $($Params.DisplayName)"
            if ($DryRun -eq $false) {
                New-MgGroup -BodyParameter $params | Out-Null
            }
        }
    }
}

Disconnect-MgGraph | Out-Null
