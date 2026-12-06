<#
.SYNOPSIS
    Turns on push notifications (D-061) on the API server: installs the Firebase service-account key, lets only the
    IIS app pool read it, points the API at it, restarts the API and reports whether push started.

.DESCRIPTION
    Run on the server in Windows PowerShell 5.1 (the built-in one, "Run as administrator"), after the API is deployed.
    Safe to run again, e.g. to replace a leaked key. Never prints the key or the database password.

    Steps:
      1. Checks the key file is a service-account key for the apps' Firebase project.
      2. Copies it to <DataRoot>\secrets\firebase-service-account.json. The secrets folder is limited to
         Administrators, SYSTEM and the app pool (read only).
      3. Sets Firebase:ServiceAccountKeyPath in <SitePath>\appsettings.Production.json (backup kept in the secrets
         folder, since the file holds the database password).
      4. Restarts the app pool, waits for /health, and reads the API's start-up messages about push from the
         Windows Application event log.

.PARAMETER KeyFile
    The JSON key downloaded from Firebase console > Project settings > Service accounts > Generate new private key.

.PARAMETER SitePath
    The IIS site folder of the API. Default D:\VehicleManagementDM\site.

.PARAMETER DataRoot
    The data folder outside the site. Default D:\VehicleManagementDM\data.

.PARAMETER Port
    HTTPS port of the API, for the health check. Default 8445.

.PARAMETER DeleteKeyFile
    Delete the downloaded key file after it has been installed (recommended: one copy of the secret only).

.EXAMPLE
    .\setup-push.ps1 -KeyFile "$env:USERPROFILE\Downloads\dm-vehicle-management-firebase-adminsdk.json" -DeleteKeyFile
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)] [string] $KeyFile,
    [string] $SitePath = 'D:\VehicleManagementDM\site',
    [string] $DataRoot = 'D:\VehicleManagementDM\data',
    [int] $Port = 8445,
    [switch] $DeleteKeyFile
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# The Firebase project both apps are built for (google-services.json).
$ExpectedProject = 'dm-vehicle-management'

function Write-Step([string] $Text) { Write-Host "`n== $Text" -ForegroundColor Cyan }
function Write-Ok([string] $Text) { Write-Host "   OK  $Text" -ForegroundColor Green }
function Stop-Setup([string] $Text) { Write-Host "   FAILED  $Text" -ForegroundColor Red; exit 1 }

# --- 0. Preconditions --------------------------------------------------------------------------------------------
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Stop-Setup 'Run this in PowerShell opened with "Run as administrator".'
}

Import-Module WebAdministration -ErrorAction Stop

$SitePath = [IO.Path]::GetFullPath($SitePath).TrimEnd('\')
if (-not (Test-Path -LiteralPath (Join-Path $SitePath 'VehicleManagementDM.Api.dll'))) {
    Stop-Setup "No API found in $SitePath (VehicleManagementDM.Api.dll missing). Pass -SitePath with the site folder."
}

# The IIS site whose folder is $SitePath, and its app pool.
$site = Get-Website | Where-Object {
    [IO.Path]::GetFullPath([Environment]::ExpandEnvironmentVariables($_.PhysicalPath)).TrimEnd('\') -ieq $SitePath
} | Select-Object -First 1
if ($null -eq $site) {
    Write-Host '   IIS sites:'; Get-Website | ForEach-Object { Write-Host "     $($_.Name)  ->  $($_.PhysicalPath)" }
    Stop-Setup "No IIS site points at $SitePath. Pass -SitePath with the folder of the API site above."
}
$pool = $site.applicationPool
$poolIdentity = "IIS AppPool\$pool"
Write-Ok "Site '$($site.Name)', app pool '$pool'"

# --- 1. Check the key ------------------------------------------------------------------------------------------
Write-Step 'Checking the key file'
if (-not (Test-Path -LiteralPath $KeyFile -PathType Leaf)) { Stop-Setup "Key file not found: $KeyFile" }
$KeyFile = (Resolve-Path -LiteralPath $KeyFile).ProviderPath
try {
    $key = Get-Content -LiteralPath $KeyFile -Raw | ConvertFrom-Json
} catch {
    Stop-Setup 'The key file is not valid JSON. Download it again from Firebase.'
}
$missing = @('type', 'project_id', 'private_key', 'client_email') | Where-Object { -not ($key.PSObject.Properties.Name -contains $_) -or [string]::IsNullOrWhiteSpace([string]$key.$_) }
if ($missing -or $key.type -ne 'service_account') {
    Stop-Setup 'This is not a Firebase service-account key (use Project settings > Service accounts > Generate new private key, not google-services.json).'
}
if ($key.project_id -ne $ExpectedProject) {
    Stop-Setup "The key is for project '$($key.project_id)', but the apps use '$ExpectedProject'."
}
Write-Ok "Service-account key for '$ExpectedProject' ($($key.client_email))"
$key = $null

# --- 2. Install the key, readable only by admins, SYSTEM and the app pool --------------------------------------
Write-Step 'Installing the key'
$secrets = Join-Path $DataRoot 'secrets'
$target = Join-Path $secrets 'firebase-service-account.json'
New-Item -ItemType Directory -Force -Path $secrets | Out-Null

# Folder: no inherited rights; admins and SYSTEM full, the app pool read. Files inside inherit this.
& icacls $secrets /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' "${poolIdentity}:(OI)(CI)RX" | Out-Null
if ($LASTEXITCODE -ne 0) { Stop-Setup "Could not set permissions on $secrets (icacls exit $LASTEXITCODE)." }

if ([IO.Path]::GetFullPath($KeyFile) -ine [IO.Path]::GetFullPath($target)) {
    Copy-Item -LiteralPath $KeyFile -Destination $target -Force
}
# The file itself: drop any rights it carried over, take the folder's.
& icacls $target /reset | Out-Null
if ($LASTEXITCODE -ne 0) { Stop-Setup "Could not set permissions on $target (icacls exit $LASTEXITCODE)." }
Write-Ok "$target (Administrators, SYSTEM: full; $poolIdentity`: read)"

# --- 3. Point the API at the key -------------------------------------------------------------------------------
Write-Step 'Updating appsettings.Production.json'
$settingsFile = Join-Path $SitePath 'appsettings.Production.json'
if (Test-Path -LiteralPath $settingsFile) {
    $raw = Get-Content -LiteralPath $settingsFile -Raw
    try {
        $settings = $raw | ConvertFrom-Json
    } catch {
        Stop-Setup "$settingsFile is not valid JSON (comments or a typo?). Fix it, or add the Firebase line by hand (DEPLOYMENT.md 3.3)."
    }
} else {
    $raw = $null
    $settings = New-Object PSObject
}

$current = $null
if ($settings.PSObject.Properties.Name -contains 'Firebase' -and $null -ne $settings.Firebase -and
    $settings.Firebase.PSObject.Properties.Name -contains 'ServiceAccountKeyPath') {
    $current = $settings.Firebase.ServiceAccountKeyPath
}

if ($current -eq $target) {
    Write-Ok 'Already set'
} else {
    if ($null -ne $raw) {
        # Holds the database password: the backup goes to the locked-down secrets folder, not the site.
        $backup = Join-Path $secrets ("appsettings.Production.{0:yyyyMMdd-HHmmss}.json.bak" -f (Get-Date))
        Copy-Item -LiteralPath $settingsFile -Destination $backup
        Write-Ok "Backup: $backup"
    }
    $firebase = New-Object PSObject -Property @{ ServiceAccountKeyPath = $target }
    $settings | Add-Member -NotePropertyName 'Firebase' -NotePropertyValue $firebase -Force
    $json = $settings | ConvertTo-Json -Depth 20
    # UTF-8 without BOM, like the rest of the config.
    [IO.File]::WriteAllText($settingsFile, $json, (New-Object Text.UTF8Encoding($false)))
    Write-Ok "Firebase:ServiceAccountKeyPath = $target"
}
$settings = $null; $raw = $null

# --- 4. Restart and check ---------------------------------------------------------------------------------------
Write-Step "Restarting app pool '$pool'"
$restartedAt = Get-Date
if ((Get-WebAppPoolState -Name $pool).Value -eq 'Started') { Restart-WebAppPool -Name $pool } else { Start-WebAppPool -Name $pool }

# The health check talks to this server only; its certificate is self-signed (D-036).
$healthUrl = "https://localhost:$Port/health"
$healthy = $false
$previousCallback = [Net.ServicePointManager]::ServerCertificateValidationCallback
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
[Net.ServicePointManager]::ServerCertificateValidationCallback = { $true }
try {
    # A cold start (database connection, migrations check) can take a few minutes on a small server.
    for ($i = 0; $i -lt 90 -and -not $healthy; $i++) {
        Start-Sleep -Seconds 2
        try {
            $response = Invoke-WebRequest -Uri $healthUrl -UseBasicParsing -TimeoutSec 10
            $healthy = $response.StatusCode -eq 200 -and $response.Content -match '"status"\s*:\s*"Healthy"'
        } catch {
            # Still starting (503 while migrations run) or not up yet.
        }
    }
} finally {
    [Net.ServicePointManager]::ServerCertificateValidationCallback = $previousCallback
}
if ($healthy) {
    Write-Ok "$healthUrl is Healthy"
} else {
    # Not fatal for push: the binding may not answer on localhost, or the API is still starting. Push is still checked.
    Write-Host "   WARNING  $healthUrl did not answer Healthy within 3 min. Check /health from a phone or browser; if it stays down, check the site in IIS and the ErrorLogs table." -ForegroundColor Yellow
}

Write-Step 'Checking that push started'
Start-Sleep -Seconds 3
# The API logs to the Application event log (source ".NET Runtime") only when push is NOT on.
$events = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = '.NET Runtime'; StartTime = $restartedAt } -ErrorAction SilentlyContinue |
    Where-Object { $_.Message -match 'Firebase|push notifications are off' })
if ($events.Count -gt 0) {
    $events | ForEach-Object { Write-Host "   $($_.TimeCreated)  $($_.Message)" -ForegroundColor Yellow }
    Stop-Setup 'Push did not start; see the message above.'
}
Write-Ok 'No push errors since the restart: push is on.'

if ($DeleteKeyFile -and ([IO.Path]::GetFullPath($KeyFile) -ine [IO.Path]::GetFullPath($target))) {
    Remove-Item -LiteralPath $KeyFile -Force
    Write-Ok "Deleted the downloaded copy $KeyFile"
} elseif ([IO.Path]::GetFullPath($KeyFile) -ine [IO.Path]::GetFullPath($target)) {
    Write-Host "`n   Delete the downloaded copy when done: $KeyFile" -ForegroundColor Yellow
}

Write-Host "`nDone. Open each app once on the phones (signed in, notifications allowed); pushes then arrive." -ForegroundColor Green
