<#
  ELECTRONIC FIX - Phone Clean-Up & Tune-Up (Android)
  Runs on a Windows PC. Talks to the phone over USB using Google's ADB tool.
  Start it by double-clicking "Start Phone Clean-Up.bat".
#>

param([switch]$NoGui)   # -NoGui loads the functions only (used for testing)

$ErrorActionPreference = 'Continue'
if (-not $NoGui) {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
}

# ===================== SETTINGS YOU CAN EDIT =====================

# App stores we trust. Apps installed by anything else count as "not from an app store".
$script:TrustedInstallers = @(
    'com.android.vending',            # Google Play
    'com.google.android.feedback',    # Google Play (older phones)
    'com.sec.android.app.samsungapps',# Galaxy Store
    'com.amazon.venezia',             # Amazon Appstore
    'com.huawei.appmarket', 'com.xiaomi.market', 'com.heytap.market', 'com.oppo.market'
)

# The phone maker's own home screens. "Reset to stock home screen" picks one of these.
$script:StockLaunchers = @(
    'com.sec.android.app.launcher',            # Samsung One UI Home
    'com.google.android.apps.nexuslauncher',   # Pixel
    'com.motorola.launcher3',                  # Motorola
    'com.android.launcher3', 'com.android.launcher',
    'com.miui.home', 'net.oneplus.launcher', 'com.oppo.launcher',
    'com.huawei.android.launcher', 'com.lge.launcher3', 'com.tcl.android.launcher'
)

# Words that often show up in adware / scam app names (small warning only).
$script:WatchWords = 'clean|boost|junk|antivirus|virus|optimi[sz]|battery|speed|cooler|vpn|flashlight|torch|wallpaper|launcher|theme|weather|qrcode|scanner|lockscreen|horoscope|reward|earn|cash|casino|lucky|coin'

# Browsers we can open notification settings for (first one found is used).
$script:Browsers = @('com.android.chrome', 'com.sec.android.app.sbrowser', 'org.mozilla.firefox', 'com.opera.browser', 'com.microsoft.emmx')

# ================================================================

$script:Version   = '1.1'
$script:UpdateUrl = 'https://raw.githubusercontent.com/tampaelectronicfix-alt/ef-pc-checkup/main/phone-cleanup'

$script:Root     = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:ToolsDir = Join-Path $script:Root 'platform-tools'
$script:Adb      = Join-Path $script:ToolsDir 'adb.exe'
$script:Serial   = $null
$script:Sdk      = 0
$script:DeviceName = ''
$script:Log      = New-Object System.Collections.ArrayList
$script:Results  = @()
$script:HomeApps = @()
$script:ReportDir = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Electronic Fix Clean-Ups'

# ---------------------------------------------------------------- helpers

function Split-Lines([string]$Text) {
    if (-not $Text) { return @() }
    return @(($Text -split "`r?`n") | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
}

function Write-Log([string]$Message) {
    $line = '{0}  {1}' -f (Get-Date -Format 'HH:mm:ss'), $Message
    [void]$script:Log.Add($line)
    if ($script:LogBox) {
        $script:LogBox.AppendText($line + [Environment]::NewLine)
        [System.Windows.Forms.Application]::DoEvents()
    }
}

function Set-Status([string]$Text) {
    if ($script:StatusLabel) {
        $script:StatusLabel.Text = $Text
        [System.Windows.Forms.Application]::DoEvents()
    }
}

function Show-Message([string]$Text, [string]$Title = 'Electronic Fix') {
    [void][System.Windows.Forms.MessageBox]::Show($Text, $Title, 'OK', 'Information')
}

function Confirm-Action([string]$Text) {
    $r = [System.Windows.Forms.MessageBox]::Show($Text, 'Please confirm', 'YesNo', 'Warning')
    return ($r -eq [System.Windows.Forms.DialogResult]::Yes)
}

# ---------------------------------------------------------------- ADB

function Install-Adb {
    if (Test-Path $script:Adb) { return $true }
    $ok = Confirm-Action ("The free Android tool from Google (ADB, about 7 MB) isn't installed yet.`n`nDownload it now into:`n$($script:ToolsDir)")
    if (-not $ok) { return $false }
    try {
        Set-Status 'Downloading ADB from Google...'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        # Save and unzip inside the program's own folder (avoids short "BACKPC~1" temp paths)
        $zip = Join-Path $script:Root 'platform-tools-download.zip'
        $wc = New-Object System.Net.WebClient
        $wc.DownloadFile('https://dl.google.com/android/repository/platform-tools-latest-windows.zip', $zip)
        $wc.Dispose()
        if (Test-Path $script:ToolsDir) { Remove-Item $script:ToolsDir -Recurse -Force -ErrorAction SilentlyContinue }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [System.IO.Compression.ZipFile]::ExtractToDirectory($zip, $script:Root)
        Remove-Item $zip -ErrorAction SilentlyContinue
        Write-Log 'ADB downloaded.'
        return (Test-Path $script:Adb)
    } catch {
        Show-Message ("Couldn't download ADB: $($_.Exception.Message)`n`nYou can download 'SDK Platform-Tools for Windows' from developer.android.com and unzip it next to this program so the folder is named 'platform-tools'.")
        return $false
    }
}

function Invoke-Adb([string[]]$Arguments) {
    if (-not (Test-Path $script:Adb)) { return '' }
    try {
        $out = & $script:Adb @Arguments 2>&1 | ForEach-Object { "$_" }
        return ($out -join "`n")
    } catch {
        return "ERROR: $($_.Exception.Message)"
    }
}

function Invoke-Shell([string]$Command) {
    return Invoke-Adb @('-s', $script:Serial, 'shell', $Command)
}

# ---------------------------------------------------------------- parsers (no phone needed)

function ConvertFrom-PackageList([string]$Text) {
    # "package:com.foo installer=com.android.vending"
    $map = @{}
    foreach ($l in (Split-Lines $Text)) {
        if ($l -match '^package:(\S+)(?:\s+installer=(\S*))?') {
            $inst = $Matches[2]
            if (-not $inst -or $inst -eq 'null') { $inst = '' }
            $map[$Matches[1]] = $inst
        }
    }
    return $map
}

function ConvertFrom-PackageDump([string]$Text, [hashtable]$Wanted) {
    # Reads "dumpsys package packages": install time + whether it can install other apps.
    $info = @{}
    $cur = $null
    foreach ($raw in ($Text -split "`r?`n")) {
        if ($raw -match '^\s{0,4}Package \[([^\]]+)\]') {
            $name = $Matches[1]
            if ($Wanted.ContainsKey($name) -and -not $info.ContainsKey($name)) {
                $cur = $name
                $info[$cur] = @{ Installed = $null; CanInstallApps = $false }
            } else { $cur = $null }
            continue
        }
        if (-not $cur) { continue }
        if ($raw -match 'firstInstallTime=(\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}(?::\d{2})?)') {
            $d = [datetime]::MinValue
            if ([datetime]::TryParse($Matches[1], [ref]$d)) { $info[$cur].Installed = $d }
        }
        if ($raw -match 'android\.permission\.REQUEST_INSTALL_PACKAGES') { $info[$cur].CanInstallApps = $true }
    }
    return $info
}

function Get-PackagesFromComponents([string]$Text) {
    # Pulls package names out of "com.foo/.Thing:com.bar/com.bar.Svc" or ComponentInfo{com.foo/...}
    $set = @{}
    foreach ($m in [regex]::Matches($Text, '([A-Za-z][\w]*(?:\.[\w]+)+)/[\w\.\$]+')) { $set[$m.Groups[1].Value] = $true }
    return $set
}

function Get-ActiveAdmins([string]$Text) {
    $set = @{}
    foreach ($m in [regex]::Matches($Text, 'ComponentInfo\{([^/\}]+)/')) { $set[$m.Groups[1].Value] = $true }
    return $set
}

function Get-NotificationCounts([string]$Text) {
    $counts = @{}
    foreach ($l in ($Text -split "`r?`n")) {
        if ($l -match 'NotificationRecord\(.*?pkg=([\w\.]+)') {
            $p = $Matches[1]
            if ($counts.ContainsKey($p)) { $counts[$p]++ } else { $counts[$p] = 1 }
        }
    }
    return $counts
}

function Get-RiskReport {
    param(
        [hashtable]$Packages,      # pkg -> installer
        [hashtable]$Disabled,
        [hashtable]$Dump,          # pkg -> @{Installed; CanInstallApps}
        [hashtable]$Admins,
        [hashtable]$Accessibility,
        [hashtable]$Listeners,
        [hashtable]$Overlay,
        [string]$HomePackage,
        [hashtable]$NotifCounts,
        [datetime]$Now = (Get-Date)
    )
    $rows = @()
    foreach ($pkg in $Packages.Keys) {
        $score = 0; $why = @()
        $inst = $Packages[$pkg]
        if ($Admins.ContainsKey($pkg))        { $score += 3; $why += 'Device admin (blocks uninstall)' }
        if ($pkg -eq $HomePackage)            { $score += 3; $why += 'Took over the home screen' }
        if ($Accessibility.ContainsKey($pkg)) { $score += 3; $why += 'Can read/control the screen' }
        if ($Listeners.ContainsKey($pkg))     { $score += 2; $why += 'Reads all notifications' }
        if ($Overlay.ContainsKey($pkg))       { $score += 2; $why += 'Can show pop-ups over other apps' }
        if ($TrustedInstallers -notcontains $inst) {
            $score += 2
            if ($inst -eq 'com.google.android.packageinstaller' -or $inst -eq 'com.android.packageinstaller') { $why += 'Installed from a downloaded file' }
            else { $why += 'Not from an app store (could be a carrier app)' }
        }
        $d = $Dump[$pkg]
        if ($d -and $d.CanInstallApps)        { $score += 1; $why += 'Can install other apps' }
        if ($NotifCounts.ContainsKey($pkg) -and $NotifCounts[$pkg] -ge 3) { $score += 1; $why += ("{0} notifications showing now" -f $NotifCounts[$pkg]) }
        if ($pkg -match $WatchWords)          { $score += 1; $why += 'Name looks like common adware' }
        $installed = $null
        if ($d -and $d.Installed)             { $installed = $d.Installed; if (($Now - $installed).TotalDays -le 14) { $score += 1; $why += 'Installed in the last 2 weeks' } }

        $risk = 'Low'
        if ($score -ge 4) { $risk = 'High' } elseif ($score -ge 2) { $risk = 'Medium' }
        $source = 'Unknown'
        switch ($inst) {
            'com.android.vending'             { $source = 'Google Play' }
            'com.google.android.feedback'     { $source = 'Google Play' }
            'com.sec.android.app.samsungapps' { $source = 'Galaxy Store' }
            'com.amazon.venezia'              { $source = 'Amazon' }
            'com.google.android.packageinstaller' { $source = 'Downloaded file (APK)' }
            'com.android.packageinstaller'    { $source = 'Downloaded file (APK)' }
            ''                                { $source = 'Preloaded / carrier' }
            default                           { $source = $inst }
        }
        $rows += [pscustomobject]@{
            Package   = $pkg
            Score     = $score
            Risk      = $risk
            Why       = ($why -join '; ')
            Installed = $(if ($installed) { $installed.ToString('yyyy-MM-dd') } else { '' })
            Source    = $source
            Status    = $(if ($Disabled.ContainsKey($pkg)) { 'Disabled' } else { 'On' })
        }
    }
    return @($rows | Sort-Object -Property @{Expression = 'Score'; Descending = $true }, Package)
}

# ---------------------------------------------------------------- phone actions

function Connect-Phone {
    if (-not (Install-Adb)) { return }
    Set-Status 'Looking for a phone...'
    [void](Invoke-Adb @('start-server'))
    $lines = Split-Lines (Invoke-Adb @('devices'))
    $found = @($lines | Where-Object { $_ -match '^(\S+)\s+(device|unauthorized|offline)$' })
    if ($found.Count -eq 0) {
        Set-Status 'No phone found'
        Show-Message ("No phone found. On the phone:`n`n1. Settings > About phone > Software information > tap 'Build number' 7 times.`n2. Settings > Developer options > turn on 'USB debugging'.`n3. Plug it into this PC with a data cable.`n4. Tap 'Allow' on the phone's pop-up.`n`nStill nothing? Try another cable/port, or install the phone maker's USB driver (Samsung USB Driver for Samsung phones).")
        return
    }
    $first = $found[0] -split '\s+'
    if ($first[1] -eq 'unauthorized') {
        Set-Status 'Waiting for the phone to allow USB debugging'
        Show-Message "The phone is asking for permission.`n`nUnlock the phone, tap 'Allow' on the USB debugging pop-up, then click Connect again."
        return
    }
    if ($first[1] -eq 'offline') {
        Show-Message "The phone shows as offline. Unplug it, plug it back in, and click Connect again."
        return
    }
    $script:Serial = $first[0]
    if ($found.Count -gt 1) { Write-Log "More than one phone plugged in - using $($script:Serial). Unplug the others to avoid mix-ups." }

    $brand = (Invoke-Shell 'getprop ro.product.manufacturer').Trim()
    $model = (Invoke-Shell 'getprop ro.product.model').Trim()
    $ver   = (Invoke-Shell 'getprop ro.build.version.release').Trim()
    $sdkT  = (Invoke-Shell 'getprop ro.build.version.sdk').Trim()
    [int]::TryParse($sdkT, [ref]$script:Sdk) | Out-Null
    $batt = ''
    if ((Invoke-Shell 'dumpsys battery') -match 'level:\s*(\d+)') { $batt = "$($Matches[1])%" }
    $free = ''
    $df = Split-Lines (Invoke-Shell 'df -h /data')
    if ($df.Count -ge 2) { $cols = $df[-1] -split '\s+'; if ($cols.Count -ge 4) { $free = "$($cols[3]) free of $($cols[1])" } }

    $script:DeviceName = "$brand $model"
    $script:DeviceLabel.Text = "$brand $model  |  Android $ver  |  Battery $batt  |  Storage $free"
    $script:DeviceLabel.ForeColor = [System.Drawing.Color]::DarkGreen
    Write-Log "Connected: $brand $model, Android $ver (serial $($script:Serial)), battery $batt, storage $free"
    Set-Status 'Connected - click Scan Phone'
    Invoke-Scan
}

function Test-Connected {
    if (-not $script:Serial) { Show-Message 'Connect a phone first.'; return $false }
    $state = (Invoke-Adb @('-s', $script:Serial, 'get-state')).Trim()
    if ($state -ne 'device') { Show-Message 'The phone is no longer connected. Plug it back in and click Connect.'; return $false }
    return $true
}

function Invoke-Scan {
    if (-not (Test-Connected)) { return }
    $script:Form.Cursor = 'WaitCursor'
    try {
        Set-Status 'Scanning apps (about 10-30 seconds)...'
        $pkgs      = ConvertFrom-PackageList (Invoke-Shell 'pm list packages -3 -i')
        $disabled  = ConvertFrom-PackageList (Invoke-Shell 'pm list packages -3 -d')
        Set-Status 'Reading app details...'
        $dump      = ConvertFrom-PackageDump (Invoke-Shell 'dumpsys package packages') $pkgs
        Set-Status 'Checking special permissions...'
        $admins    = Get-ActiveAdmins (Invoke-Shell 'dumpsys device_policy')
        $access    = Get-PackagesFromComponents (Invoke-Shell 'settings get secure enabled_accessibility_services')
        $listeners = Get-PackagesFromComponents (Invoke-Shell 'settings get secure enabled_notification_listeners')
        $overlay   = @{}
        if ($script:Sdk -ge 29) {
            foreach ($l in (Split-Lines (Invoke-Shell 'cmd appops query-op SYSTEM_ALERT_WINDOW allow'))) {
                if ($l -match '^[A-Za-z][\w]*(\.[\w]+)+$') { $overlay[$l] = $true }
            }
        }
        Set-Status 'Checking home screen and notifications...'
        Update-HomeScreens
        $homePkg = ''
        if ($script:CurrentHome) { $homePkg = ($script:CurrentHome -split '/')[0] }
        $notif = Get-NotificationCounts (Invoke-Shell 'dumpsys notification')

        $script:Results = Get-RiskReport -Packages $pkgs -Disabled $disabled -Dump $dump -Admins $admins `
            -Accessibility $access -Listeners $listeners -Overlay $overlay -HomePackage $homePkg -NotifCounts $notif
        Show-Results
        $hi = @($script:Results | Where-Object { $_.Risk -eq 'High' }).Count
        $md = @($script:Results | Where-Object { $_.Risk -eq 'Medium' }).Count
        Write-Log ("Scan done: {0} downloaded apps, {1} high risk, {2} medium." -f $script:Results.Count, $hi, $md)
        foreach ($r in ($script:Results | Where-Object { $_.Risk -eq 'High' })) { Write-Log "   HIGH  $($r.Package)  - $($r.Why)" }
        Set-Status ("Scan done - {0} high risk, {1} medium. Tick apps, then pick an action on the right." -f $hi, $md)
    } finally {
        $script:Form.Cursor = 'Default'
    }
}

function Show-Results {
    $g = $script:Grid
    $g.Rows.Clear()
    foreach ($r in $script:Results) {
        $i = $g.Rows.Add($false, $r.Risk, $r.Package, $r.Why, $r.Installed, $r.Source, $r.Status)
        $row = $g.Rows[$i]
        if ($r.Risk -eq 'High')       { $row.DefaultCellStyle.BackColor = [System.Drawing.Color]::FromArgb(255, 214, 214) }
        elseif ($r.Risk -eq 'Medium') { $row.DefaultCellStyle.BackColor = [System.Drawing.Color]::FromArgb(255, 238, 200) }
        if ($r.Status -eq 'Disabled') { $row.DefaultCellStyle.ForeColor = [System.Drawing.Color]::Gray }
    }
}

function Get-CheckedPackages {
    $list = @()
    foreach ($row in $script:Grid.Rows) {
        if ($row.Cells[0].Value -eq $true) { $list += [string]$row.Cells[2].Value }
    }
    if ($list.Count -eq 0) { Show-Message 'Tick the box next to one or more apps first.' }
    return $list
}

function Invoke-OnChecked([string]$Verb, [scriptblock]$Action, [string]$ConfirmText = '') {
    if (-not (Test-Connected)) { return }
    $pkgs = Get-CheckedPackages
    if ($pkgs.Count -eq 0) { return }
    if ($ConfirmText) {
        $listText = ($pkgs | Select-Object -First 15) -join "`n"
        if ($pkgs.Count -gt 15) { $listText += "`n...and $($pkgs.Count - 15) more" }
        if (-not (Confirm-Action ("$ConfirmText`n`n$listText"))) { return }
    }
    $script:Form.Cursor = 'WaitCursor'
    try {
        foreach ($p in $pkgs) {
            Set-Status "$Verb $p..."
            & $Action $p
        }
    } finally { $script:Form.Cursor = 'Default' }
    Invoke-Scan
}

function Disable-App([string]$Pkg) {
    [void](Invoke-Shell "am force-stop $Pkg")
    $out = Invoke-Shell "pm disable-user --user 0 $Pkg"
    if ($out -match 'disabled-user') { Write-Log "Disabled $Pkg (can be turned back on)" }
    else { Write-Log "Could not disable $Pkg : $out"; Write-AdminTip $out }
}

function Uninstall-App([string]$Pkg) {
    [void](Invoke-Shell "am force-stop $Pkg")
    $out = Invoke-Adb @('-s', $script:Serial, 'uninstall', $Pkg)
    if ($out -match 'Success') { Write-Log "Uninstalled $Pkg"; return }
    $out2 = Invoke-Shell "pm uninstall --user 0 $Pkg"
    if ($out2 -match 'Success') { Write-Log "Removed $Pkg for this user"; return }
    Write-Log "Could not uninstall $Pkg : $out $out2"
    Write-AdminTip "$out $out2"
}

function Write-AdminTip([string]$Out) {
    if ($Out -match 'DEVICE_POLICY|device admin|admin') {
        Write-Log "   TIP: this app is a device admin. Click 'Open device admin settings', turn it off for this app, then try again."
    }
}

function Enable-App([string]$Pkg) {
    $out = Invoke-Shell "pm enable $Pkg"
    if ($out -match 'enabled') { Write-Log "Turned $Pkg back on" } else { Write-Log "Could not re-enable $Pkg : $out" }
}

function Stop-AppNotifications([string]$Pkg) {
    if ($script:Sdk -ge 33) { [void](Invoke-Shell "pm revoke $Pkg android.permission.POST_NOTIFICATIONS") }
    [void](Invoke-Shell "appops set $Pkg POST_NOTIFICATION ignore")
    [void](Invoke-Shell "cmd notification cancel_all_for_package $Pkg")   # ignored on phones that don't support it
    Write-Log "Notifications turned off for $Pkg"
}

function Block-AppPopups([string]$Pkg) {
    [void](Invoke-Shell "appops set $Pkg SYSTEM_ALERT_WINDOW deny")
    Write-Log "Pop-ups over other apps blocked for $Pkg"
}

function Remove-SpecialAccess([string]$Pkg) {
    # Accessibility services
    $acc = (Invoke-Shell 'settings get secure enabled_accessibility_services').Trim()
    if ($acc -and $acc -ne 'null') {
        $keep = @($acc -split ':' | Where-Object { $_ -and -not $_.StartsWith("$Pkg/") })
        if ($keep.Count -ne @($acc -split ':' | Where-Object { $_ }).Count) {
            if ($keep.Count -gt 0) { [void](Invoke-Shell ("settings put secure enabled_accessibility_services " + ($keep -join ':'))) }
            else {
                [void](Invoke-Shell 'settings delete secure enabled_accessibility_services')
                [void](Invoke-Shell 'settings put secure accessibility_enabled 0')
            }
            Write-Log "Removed screen-reading (accessibility) access from $Pkg"
        }
    }
    # Notification access
    $lis = (Invoke-Shell 'settings get secure enabled_notification_listeners').Trim()
    if ($lis -and $lis -ne 'null') {
        foreach ($c in ($lis -split ':' | Where-Object { $_.StartsWith("$Pkg/") })) {
            [void](Invoke-Shell "cmd notification disallow_listener $c")
            Write-Log "Removed notification access from $Pkg"
        }
    }
    Block-AppPopups $Pkg
}

# ---------------------------------------------------------------- home screen

function Update-HomeScreens {
    $script:HomeApps = @()
    $script:CurrentHome = ''
    $q = Invoke-Shell 'cmd package query-activities --brief -a android.intent.action.MAIN -c android.intent.category.HOME'
    foreach ($l in (Split-Lines $q)) {
        if ($l -match '^([A-Za-z][\w\.]+)/([\w\.\$]+)$' -and $l -notmatch 'FallbackHome|Provisioning|SetupWizard|setupwizard') {
            if ($script:HomeApps -notcontains $l) { $script:HomeApps += $l }
        }
    }
    $r = Split-Lines (Invoke-Shell 'cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME')
    if ($r.Count -gt 0 -and $r[-1] -match '^[\w\.]+/[\w\.\$]+$' -and $r[-1] -notmatch 'ResolverActivity') { $script:CurrentHome = $r[-1] }

    if ($script:HomeCombo) {
        $script:HomeCombo.Items.Clear()
        foreach ($h in $script:HomeApps) {
            $tag = ''
            $p = ($h -split '/')[0]
            if ($StockLaunchers -contains $p) { $tag = '  (stock)' }
            if ($h -eq $script:CurrentHome) { $tag += '  <- current' }
            [void]$script:HomeCombo.Items.Add($h + $tag)
        }
        $cur = if ($script:CurrentHome) { ($script:CurrentHome -split '/')[0] } else { 'none set (phone will ask)' }
        $script:HomeLabel.Text = "Current home screen: $cur"
        if ($script:CurrentHome -and ($StockLaunchers -notcontains (($script:CurrentHome -split '/')[0]))) {
            $script:HomeLabel.ForeColor = [System.Drawing.Color]::Firebrick
        } else { $script:HomeLabel.ForeColor = [System.Drawing.Color]::Black }
    }
}

function Set-HomeScreen([string]$Component) {
    $out = Invoke-Shell "cmd package set-home-activity --user 0 $Component"
    if ($out -match 'Error|Exception|Unknown') { $out = Invoke-Shell "cmd package set-home-activity $Component" }
    [void](Invoke-Shell 'input keyevent KEYCODE_HOME')
    Write-Log "Home screen set to $Component  $out"
    Update-HomeScreens
}

function Reset-StockHome {
    if (-not (Test-Connected)) { return }
    Update-HomeScreens
    $stock = $script:HomeApps | Where-Object { $StockLaunchers -contains (($_ -split '/')[0]) } | Select-Object -First 1
    if (-not $stock) {
        Show-Message "Couldn't recognise this phone's stock home screen. Pick it from the list (it's usually the one from the phone maker) and click 'Set as home screen'."
        return
    }
    Set-HomeScreen $stock
    Invoke-Scan
}

# ---------------------------------------------------------------- tools

function Open-DeviceAdminSettings {
    if (-not (Test-Connected)) { return }
    $tries = @(
        'am start -n ''com.android.settings/.Settings$DeviceAdminSettingsActivity''',
        'am start -n ''com.android.settings/.DeviceAdminSettings''',
        'am start -a android.settings.SECURITY_SETTINGS'
    )
    foreach ($t in $tries) {
        $o = Invoke-Shell $t
        if ($o -notmatch 'Error|Exception|does not exist') { Write-Log 'Opened device admin settings on the phone - turn off any app you want to remove.'; return }
    }
    Show-Message "Open it by hand on the phone: Settings > Security (or Biometrics and security) > Other security settings > Device admin apps."
}

function Open-BrowserNotificationSettings {
    if (-not (Test-Connected)) { return }
    $installed = ConvertFrom-PackageList (Invoke-Shell 'pm list packages')
    $b = $Browsers | Where-Object { $installed.ContainsKey($_) } | Select-Object -First 1
    if (-not $b) { Show-Message 'No common browser found.'; return }
    [void](Invoke-Shell "am start -a android.settings.APP_NOTIFICATION_SETTINGS --es android.provider.extra.APP_PACKAGE $b")
    Write-Log "Opened notification settings for $b - turn off 'Sites' notifications (this is where most fake virus alerts come from)."
    Show-Message "On the phone: turn off the 'Sites' (website) notifications for $b.`n`nFor Chrome you can also go to Chrome > Settings > Notifications and remove each spam site."
}

function Clear-AppCaches {
    if (-not (Test-Connected)) { return }
    [void](Invoke-Shell 'pm trim-caches 999G')
    Write-Log 'Cleared temporary app cache files (no personal data touched).'
    Connect-Phone
}

function Restart-Phone {
    if (-not (Test-Connected)) { return }
    if (-not (Confirm-Action 'Restart the phone now?')) { return }
    [void](Invoke-Adb @('-s', $script:Serial, 'reboot'))
    Write-Log 'Phone restarting. Click Connect again once it is back on.'
    $script:Serial = $null
    $script:DeviceLabel.Text = 'Restarting - click Connect when the phone is back on'
}

function Save-Report {
    if (-not (Test-Path $script:ReportDir)) { New-Item -ItemType Directory -Path $script:ReportDir | Out-Null }
    $ticket = $script:TicketBox.Text.Trim()
    $safeName = ($script:DeviceName -replace '[^\w\- ]', '').Trim()
    $name = '{0} - Ticket {1} - {2}.txt' -f (Get-Date -Format 'yyyy-MM-dd HHmm'), $(if ($ticket) { $ticket } else { 'none' }), $safeName
    $path = Join-Path $script:ReportDir $name
    $head = @(
        'ELECTRONIC FIX - Phone Clean-Up Report',
        ('Date:   ' + (Get-Date -Format 'yyyy-MM-dd h:mm tt')),
        ('Ticket: ' + $ticket),
        ('Phone:  ' + $script:DeviceLabel.Text),
        '----------------------------------------'
    )
    ($head + $script:Log) | Set-Content -Path $path -Encoding UTF8
    Write-Log "Report saved: $path"
    return $path
}

function Complete-CleanUp {
    if (-not $script:Serial) { [void](Save-Report); return }
    if (-not (Confirm-Action "Finish up?`n`nThis saves the report, then turns OFF USB debugging and Developer options on the phone so it's back to normal for the customer.")) { return }
    $path = Save-Report
    [void](Invoke-Shell 'settings put global development_settings_enabled 0')
    [void](Invoke-Shell 'settings put global adb_enabled 0')
    $script:Serial = $null
    $script:DeviceLabel.Text = 'Finished - safe to unplug'
    $script:DeviceLabel.ForeColor = [System.Drawing.Color]::Black
    Set-Status 'Finished - USB debugging turned off. Safe to unplug.'
    Show-Message "All done. USB debugging is off and the report is saved:`n`n$path"
}


# ---------------------------------------------------------------- auto update

function Get-UpdateText([string]$Name) {
    $url = '{0}/{1}?t={2}' -f $script:UpdateUrl, [uri]::EscapeDataString($Name), [DateTime]::UtcNow.Ticks
    $req = [System.Net.HttpWebRequest]::Create($url)
    $req.Timeout = 8000; $req.ReadWriteTimeout = 15000
    $req.Headers.Add('Cache-Control', 'no-cache')
    $resp = $req.GetResponse()
    try {
        $sr = New-Object System.IO.StreamReader($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
        return $sr.ReadToEnd()
    } finally { $resp.Close() }
}

function Update-Tool([switch]$Manual) {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $remoteText = (Get-UpdateText 'version.txt').Trim()
    } catch {
        if ($Manual) { Show-Message "Couldn't reach the update location. Check the internet connection and try again." 'Updates' }
        return
    }
    $rv = $null; $lv = $null
    if (-not [version]::TryParse($remoteText, [ref]$rv) -or -not [version]::TryParse($script:Version, [ref]$lv)) {
        if ($Manual) { Show-Message "The update location has no valid version number." 'Updates' }
        return
    }
    if ($rv -le $lv) {
        if ($Manual) { Show-Message "You have the latest version (v$($script:Version))." 'Updates' }
        return
    }
    if (-not (Confirm-Action "A new version of Phone Clean-Up is available.`n`nYou have v$($script:Version). New: v$rv`n`nUpdate now? The program will restart.")) { return }

    try {
        Set-Status "Downloading v$rv..."
        $names = @('PhoneCleanUp.ps1')
        try {
            $names += @((Get-UpdateText 'files.txt') -split "`r?`n" | ForEach-Object { $_.Trim() } |
                Where-Object { $_ -and $_ -notmatch '[\\/:]' -and $_ -ne 'PhoneCleanUp.ps1' })
        } catch {}
        $staged = @{}
        foreach ($n in $names) {
            $text = Get-UpdateText $n
            if (-not $text) { throw "$n came back empty" }
            $staged[$n] = $text
        }
        # Never install a broken main script
        $perr = $null
        [void][System.Management.Automation.Language.Parser]::ParseInput($staged['PhoneCleanUp.ps1'], [ref]$null, [ref]$perr)
        if ($perr.Count -gt 0 -or $staged['PhoneCleanUp.ps1'] -notmatch 'ELECTRONIC FIX - Phone Clean-Up') { throw 'the downloaded program looks damaged' }

        $enc = New-Object System.Text.UTF8Encoding($true)   # UTF-8 with BOM so Windows PowerShell reads it right
        foreach ($n in $staged.Keys) {
            $dest = Join-Path $script:Root $n
            $tmp  = $dest + '.new'
            [System.IO.File]::WriteAllText($tmp, ($staged[$n] -replace "`r?`n", "`r`n"), $enc)
            if (Test-Path $dest) { Copy-Item $dest ($dest + '.old') -Force }
            Move-Item $tmp $dest -Force
        }
        Write-Log "Updated to v$rv"
        Show-Message "Updated to v$rv. The program will now restart." 'Updates'
        Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden', '-File', ('"{0}"' -f (Join-Path $script:Root 'PhoneCleanUp.ps1')))
        $script:Restarting = $true
        if ($script:Form) { $script:Form.Close() }
    } catch {
        Set-Status 'Update failed - still on the current version'
        Show-Message "The update didn't finish ($($_.Exception.Message)). You're still on v$($script:Version), which keeps working." 'Updates'
    }
}

# ================================================================ GUI

if ($NoGui) { return }

[System.Windows.Forms.Application]::EnableVisualStyles()

$Red   = [System.Drawing.Color]::FromArgb(206, 17, 38)
$Font  = New-Object System.Drawing.Font('Segoe UI', 9.5)
$Bold  = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)

$script:Form = New-Object System.Windows.Forms.Form
$Form.Text = "Electronic Fix - Phone Clean-Up & Tune-Up  v$($script:Version)"
$Form.Size = New-Object System.Drawing.Size(1300, 820)
$Form.MinimumSize = New-Object System.Drawing.Size(1000, 600)
$Form.StartPosition = 'CenterScreen'
$Form.Font = $Font
$Form.BackColor = [System.Drawing.Color]::White

# --- main grid
$script:Grid = New-Object System.Windows.Forms.DataGridView
$Grid.Dock = 'Fill'
$Grid.AllowUserToAddRows = $false
$Grid.AllowUserToDeleteRows = $false
$Grid.RowHeadersVisible = $false
$Grid.SelectionMode = 'FullRowSelect'
$Grid.BackgroundColor = [System.Drawing.Color]::White
$Grid.BorderStyle = 'None'
$Grid.AutoSizeRowsMode = 'AllCells'
$Grid.DefaultCellStyle.WrapMode = 'True'
$Grid.ColumnHeadersDefaultCellStyle.Font = $Bold
$Grid.EnableHeadersVisualStyles = $false
$Grid.ColumnHeadersDefaultCellStyle.BackColor = [System.Drawing.Color]::FromArgb(240, 240, 240)
$chk = New-Object System.Windows.Forms.DataGridViewCheckBoxColumn
$chk.HeaderText = 'Pick'; $chk.Width = 45
[void]$Grid.Columns.Add($chk)
foreach ($c in @(@('Risk', 70), @('App (package name)', 260), @('Why it was flagged', 330), @('Installed', 90), @('Came from', 140), @('Status', 70))) {
    $col = New-Object System.Windows.Forms.DataGridViewTextBoxColumn
    $col.HeaderText = $c[0]; $col.Width = $c[1]; $col.ReadOnly = $true
    [void]$Grid.Columns.Add($col)
}
$Grid.Columns[3].AutoSizeMode = 'Fill'
$Grid.Add_CellDoubleClick({
    param($s, $e)
    if ($e.RowIndex -ge 0) {
        $p = [string]$Grid.Rows[$e.RowIndex].Cells[2].Value
        Start-Process "https://play.google.com/store/apps/details?id=$p"
    }
})
$Grid.Add_CurrentCellDirtyStateChanged({ if ($Grid.IsCurrentCellDirty) { $Grid.CommitEdit('CurrentCellChange') } })

# --- right-hand action panel
$Right = New-Object System.Windows.Forms.FlowLayoutPanel
$Right.Dock = 'Right'; $Right.Width = 300
$Right.FlowDirection = 'TopDown'; $Right.WrapContents = $false; $Right.AutoScroll = $true
$Right.Padding = New-Object System.Windows.Forms.Padding(8)
$Right.BackColor = [System.Drawing.Color]::FromArgb(248, 248, 248)

function New-Group([string]$Title) {
    $g = New-Object System.Windows.Forms.GroupBox
    $g.Text = $Title; $g.Font = $Bold; $g.Width = 270; $g.AutoSize = $true; $g.AutoSizeMode = 'GrowAndShrink'
    $f = New-Object System.Windows.Forms.FlowLayoutPanel
    $f.FlowDirection = 'TopDown'; $f.WrapContents = $false; $f.AutoSize = $true; $f.Dock = 'Fill'
    $f.Padding = New-Object System.Windows.Forms.Padding(2, 4, 2, 4)
    $g.Controls.Add($f)
    [void]$Right.Controls.Add($g)
    return $f
}
function Add-Button($Panel, [string]$Text, [scriptblock]$OnClick, [bool]$Primary = $false) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $Text; $b.Width = 250; $b.Height = 32; $b.Font = $Font
    $b.FlatStyle = 'Flat'; $b.FlatAppearance.BorderColor = [System.Drawing.Color]::Silver
    if ($Primary) { $b.BackColor = $Red; $b.ForeColor = [System.Drawing.Color]::White; $b.FlatAppearance.BorderColor = $Red }
    else { $b.BackColor = [System.Drawing.Color]::White }
    $b.Add_Click($OnClick)
    [void]$Panel.Controls.Add($b)
    return $b
}

$g1 = New-Group '1. Clean up apps (tick them first)'
[void](Add-Button $g1 'Tick all HIGH risk apps' {
    foreach ($row in $Grid.Rows) { if ($row.Cells[1].Value -eq 'High') { $row.Cells[0].Value = $true } }
})
[void](Add-Button $g1 'Disable (safe - can undo)' { Invoke-OnChecked 'Disabling' ${function:Disable-App} 'Disable these apps? They stop running and disappear, but can be turned back on.' } $true)
[void](Add-Button $g1 'Uninstall (permanent)' { Invoke-OnChecked 'Uninstalling' ${function:Uninstall-App} 'UNINSTALL these apps? The app and its data are removed. This cannot be undone.' })
[void](Add-Button $g1 'Remove screen && notification access' { Invoke-OnChecked 'Removing access from' ${function:Remove-SpecialAccess} })
[void](Add-Button $g1 'Stop notifications' { Invoke-OnChecked 'Silencing' ${function:Stop-AppNotifications} })
[void](Add-Button $g1 'Block pop-ups over other apps' { Invoke-OnChecked 'Blocking pop-ups for' ${function:Block-AppPopups} })
[void](Add-Button $g1 'Turn back on (undo disable)' { Invoke-OnChecked 'Re-enabling' ${function:Enable-App} })

$g2 = New-Group '2. Home screen takeover'
$script:HomeLabel = New-Object System.Windows.Forms.Label
$HomeLabel.Text = 'Current home screen: -'; $HomeLabel.Width = 250; $HomeLabel.Height = 36; $HomeLabel.Font = $Font
[void]$g2.Controls.Add($HomeLabel)
[void](Add-Button $g2 'Reset to stock home screen' { Reset-StockHome } $true)
$script:HomeCombo = New-Object System.Windows.Forms.ComboBox
$HomeCombo.Width = 250; $HomeCombo.DropDownStyle = 'DropDownList'; $HomeCombo.Font = $Font
[void]$g2.Controls.Add($HomeCombo)
[void](Add-Button $g2 'Set picked one as home screen' {
    if (-not (Test-Connected)) { return }
    if ($HomeCombo.SelectedItem) { Set-HomeScreen ((([string]$HomeCombo.SelectedItem) -split '\s+')[0]); Invoke-Scan }
})

$g3 = New-Group '3. More clean-up'
[void](Add-Button $g3 'Open device admin settings' { Open-DeviceAdminSettings })
[void](Add-Button $g3 'Open browser notification settings' { Open-BrowserNotificationSettings })
[void](Add-Button $g3 'Clear temporary cache files' { Clear-AppCaches })
[void](Add-Button $g3 'Restart phone' { Restart-Phone })

$g4 = New-Group '4. Finish'
[void](Add-Button $g4 'Save report only' { $p = Save-Report; Show-Message "Saved:`n$p" })
[void](Add-Button $g4 'Finish && turn off USB debugging' { Complete-CleanUp } $true)
[void](Add-Button $g4 'Check for program updates' { Update-Tool -Manual })

# --- log box
$script:LogBox = New-Object System.Windows.Forms.TextBox
$LogBox.Multiline = $true; $LogBox.ReadOnly = $true; $LogBox.ScrollBars = 'Vertical'
$LogBox.Dock = 'Bottom'; $LogBox.Height = 150
$LogBox.Font = New-Object System.Drawing.Font('Consolas', 9)
$LogBox.BackColor = [System.Drawing.Color]::FromArgb(250, 250, 250)

# --- status bar
$Status = New-Object System.Windows.Forms.StatusStrip
$script:StatusLabel = New-Object System.Windows.Forms.ToolStripStatusLabel
$StatusLabel.Text = 'Plug in the phone (USB debugging on) and click Connect.'
[void]$Status.Items.Add($StatusLabel)

# --- top bar
$Top = New-Object System.Windows.Forms.Panel
$Top.Dock = 'Top'; $Top.Height = 52; $Top.BackColor = [System.Drawing.Color]::FromArgb(245, 245, 245)
$btnConnect = New-Object System.Windows.Forms.Button
$btnConnect.Text = 'Connect'; $btnConnect.Location = New-Object System.Drawing.Point(10, 10); $btnConnect.Size = New-Object System.Drawing.Size(100, 32)
$btnConnect.BackColor = $Red; $btnConnect.ForeColor = [System.Drawing.Color]::White; $btnConnect.FlatStyle = 'Flat'; $btnConnect.Font = $Bold
$btnConnect.Add_Click({ Connect-Phone })
$btnScan = New-Object System.Windows.Forms.Button
$btnScan.Text = 'Scan again'; $btnScan.Location = New-Object System.Drawing.Point(118, 10); $btnScan.Size = New-Object System.Drawing.Size(100, 32); $btnScan.FlatStyle = 'Flat'
$btnScan.Add_Click({ Invoke-Scan })
$lblT = New-Object System.Windows.Forms.Label
$lblT.Text = 'Ticket #'; $lblT.Location = New-Object System.Drawing.Point(232, 17); $lblT.AutoSize = $true
$script:TicketBox = New-Object System.Windows.Forms.TextBox
$TicketBox.Location = New-Object System.Drawing.Point(290, 14); $TicketBox.Width = 110
$script:DeviceLabel = New-Object System.Windows.Forms.Label
$DeviceLabel.Text = 'No phone connected'; $DeviceLabel.Location = New-Object System.Drawing.Point(415, 17); $DeviceLabel.AutoSize = $true; $DeviceLabel.Font = $Bold
$Top.Controls.AddRange(@($btnConnect, $btnScan, $lblT, $TicketBox, $DeviceLabel))

# --- header
$Header = New-Object System.Windows.Forms.Panel
$Header.Dock = 'Top'; $Header.Height = 54; $Header.BackColor = $Red
$hl = New-Object System.Windows.Forms.Label
$hl.Text = 'ELECTRONIC FIX   |   Phone Clean-Up & Tune-Up'
$hl.ForeColor = [System.Drawing.Color]::White; $hl.Font = New-Object System.Drawing.Font('Segoe UI', 16, [System.Drawing.FontStyle]::Bold)
$hl.AutoSize = $true; $hl.Location = New-Object System.Drawing.Point(12, 11)
$Header.Controls.Add($hl)
$tip = New-Object System.Windows.Forms.Label
$tip.Text = 'Tip: double-click an app to look it up on Google Play'
$tip.ForeColor = [System.Drawing.Color]::White; $tip.AutoSize = $true; $tip.Anchor = 'Top,Right'
$tip.Location = New-Object System.Drawing.Point(930, 20)
$Header.Controls.Add($tip)

# Order matters for docking: fill first, header last.
$Form.Controls.Add($Grid)
$Form.Controls.Add($Right)
$Form.Controls.Add($LogBox)
$Form.Controls.Add($Status)
$Form.Controls.Add($Top)
$Form.Controls.Add($Header)

$Form.Add_FormClosing({ if (-not $script:Restarting -and $script:Log.Count -gt 1) { try { [void](Save-Report) } catch {} } })

Write-Log "Ready (v$($script:Version)). Plug in the phone with USB debugging on, then click Connect."
$Form.Add_Shown({ Update-Tool })
[void]$Form.ShowDialog()
