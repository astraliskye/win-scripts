# Script for bulk user creation using CSV data
# Script version 0.1 - Updated July 2026

# Define cli arguments
param (
  [Parameter(Mandatory=$true)][ValidateLength(1, 256)][string]$filePath,
  [Parameter(Mandatory=$true)][ValidateLength(1, 256)]$domain,
  [bool]$whatIf = $true,
  [PSCredential]$cred=Get-Credential
  [ValidateLength(1, 256)][string]$server = 'windows-dc'
)

# Import users from CSV
$users = Import-Csv -Path $filePath

# Accumulate failed users for later export
$failedUsers = @()

foreach ($user in $users) {
  try {
    # Check for invalid input per row
    if ([string]::IsNullOrWhiteSpace($user.GivenName) -or [string]::IsNullOrWhiteSpace($user.Surname)) {
      Write-Error "Either GivenName or Surname was blank for $($user.GivenName) $($user.Surname)"
      $failedUsers += $user
      continue
    }

    # Construct SamAccountName and UserPrincipalName
    $fullName = $user.GivenName + $user.Surname
    $samAccountName = $user.GivenName.Substring(0, [Math]::Min($user.GivenName.Length, 1)) + $user.Surname
    $userPrincipalName = $samAccountName + "@" + $domain

    $newUser = @{
      GivenName = $user.GivenName
      Surname = $user.Surname
      Name = $fullname
      DisplayName = $fullName
      SamAccountName = $samAccountName
      UserPrincipalName = $userPrincipalName
      Enabled = $true
      ChangePasswordAtLogon = $true
      Server = $server
      Credential = $cred
    }

    # Attempt to create user
    if ($whatIf) {
      New-ADUser @newUser -WhatIf
      Write-Host "User $($userPrincipalName) is valid."
    } else {
      New-ADUser @newUser
      Write-Host "Successfully added user $($userPrincipalName)"
    }
  }
  catch {
    # Catch misc errors
    Write-Error "Failed to create user: $($user.GivenName + " " + $user.Surname) - $_"
    $failedUsers += $user
  }
}

# Export path for serious runs
if (!$whatIf -and $failedUsers.Count -gt 0) {
  $failedUsersPath = Join-Path -Path (Split-Path -Path $filePath) -ChildPath 'failed-users.csv'
  $failedUsers | Export-Csv -Path $failedUsersPath -NoTypeInformation
}
