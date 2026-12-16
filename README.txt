ELECTRONIC FIX - PC CHECKUP  v8.3
==================================

HOW TO RUN
1. Copy this whole folder to a USB drive.
2. On the customer's PC, double-click Run-Checkup.bat and click "Yes".
3. Choose Check-in, Pickup or Refurb.
4. Auto tests tab: tick the tests and click RUN CHECKUP.
5. Hardware tab: run any hands-on tests and mark each Pass or Fail.
6. Fixes tab: create a restore point FIRST, then run any fixes.
7. Click SAVE REPORTS. Two reports go in the "Reports" folder on the USB drive:
     ...-CUSTOMER.html  plain-English summary with your logo (opens to print/PDF)
     ...-TECH.html      full technical details for the bench
   (plus ...-BATTERY.html for laptops)

BEFORE & AFTER
At check-in, run the checkup in Check-in mode. At pickup, on the same computer,
choose Pickup and run it again. The reports show what got better
(startup programs, junk files, free space, speed and so on).
Check-in snapshots are saved in Reports\Snapshots on the USB drive.

If Windows says the files are blocked: right-click each file -> Properties ->
tick "Unblock" -> OK.

NEW IN v8
- Network troubleshooter (Fixes tab, or click "No internet" in the results):
  tests adapter > IP address > router > internet > DNS > websites and says
  in plain words where it breaks, with the right fix button.
- Detailed drive health (Tests tab): hours used, reallocated / pending /
  unreadable sectors, cable errors, SSD life left and data written.
- Battery drain test (Hardware tab, laptops): unplug, run 5-30 minutes,
  get real battery life for light use.
- Webcam and microphone test (Hardware tab): live camera preview, mic level
  meter and record-and-play-back, in one window.
- Malware hiding places (Tests tab + Fixes tab): suspicious scheduled tasks,
  services, startup entries, hidden WMI triggers and Defender exclusions.
  The fix DISABLES them (not deletes), so they can be turned back on.
- Microsoft Safety Scanner as a second opinion (Fixes > Malware scan).
- Remove browser extensions directly (Chrome, Edge, Firefox) - adware-looking
  ones are ticked for you. Browsers are closed first.
- Reset or reinstall Windows: Reset this PC, restart into recovery, or
  download Microsoft's Windows 11 / Windows 10 install tools.

NEW IN v7
- Click to fix: problems in the results have a red "Fix" button - click the
  line to fix it (proxy, hosts file, Defender, clock, startup apps, drivers,
  junk files, bloatware, drive errors, restart and more).
- Quick fixes: after a checkup, "Safe fixes ready" fixes every low-risk item
  in one click (also on the Fixes tab as "Fix all safe issues").
- Find and install missing drivers from Windows Update.
- Install Windows updates inside the tool, with progress.
- Blue screen explainer: crash codes translated into a likely cause
  (driver, RAM, drive, graphics, overheating) with the right fix button.
- Windows repairs: clock, printing, sound, Bluetooth, Windows Search,
  Microsoft Store, Start menu, fast DNS, Defender/firewall, proxy, hosts.
- Drive repair: check for errors, fix at next restart, optimize, remove the
  old Windows install and update leftovers.
- Live monitor in the header: CPU, RAM, disk and temperature.
- New check: clock accuracy (a wrong clock breaks websites and sign-ins).

NEW IN v6
- PC Health Score (0-100) after every checkup: shown in the window, on both
  reports, in the copied notes and in the before / after table.
- Add Electronic Fix to Windows (Fixes tab, also part of FULL SERVICE):
  puts your name, phone and website in Settings > System > About and adds an
  "Electronic Fix Support" shortcut on the desktop. Untick to remove it - the
  computer maker's original info is put back. Each saved report also leaves
  a service record, so next time the tool shows "Serviced by Electronic Fix
  before" with the date and health score.
- Auto-update: put the update location in Settings as UpdateUrl. On start the
  tool checks it and offers to update itself (settings.json is never touched,
  the old version is kept as EF-PC-Checkup.ps1.bak). Fixes > Check for tool
  updates checks on demand.
  The update location needs: version.txt (e.g. 6.0), EF-PC-Checkup.ps1 and
  optionally files.txt (one extra file name per line, e.g. README.txt).

NEW IN v4
- Refurb mode: ticks every test plus "Refurb ready check" (old accounts,
  personal files, Microsoft account, activation, BitLocker, drivers, battery,
  hardware tests). Do the Hardware tab tests BEFORE running it.
- Disk speed test (auto tests, unticked by default - takes 1-2 minutes).
- Stress test (Hardware tab): all CPU cores at 100% with live temperature.
- Recommended repairs / upgrades: built from the results (HDD -> SSD, low RAM,
  battery, overheating, failed hardware tests...). Put your prices in
  settings.json (Fixes > Settings). Set "ShowRecommendationsOnCustomerReport"
  to false to keep them on the technician report only.
- Fixes tab: FULL SERVICE (one click), Back up customer data, Restore from
  backup, Malware scan (Defender quick / full / offline), Reset browsers,
  Install apps, Update everything, Settings.
- Browser extensions are listed in the Bloatware check; adware-style names
  are flagged.

SETTINGS.JSON
Prices, shop info, the update address, the app list for "Install apps" and
the startup apps that FULL SERVICE turns off. Edit it with Fixes > Settings
(Notepad opens; save and close it and the tool reloads it).
Keep backups safe: they hold customers' Wi-Fi passwords and Windows keys.

AUTO TESTS
System info, performance and slowness, temperatures, drivers, network and speed
test, storage and SMART, junk files, bloatware and scam check (remote access
apps, fake cleaners, trial antivirus, hosts file, proxy), battery health,
Windows and security, Windows 11 readiness, BitLocker, crash history.

HARDWARE TESTS
Keyboard, screen and dead pixels, webcam, microphone, speakers (left/right),
USB ports, touchpad/touchscreen.

FIXES (each one asks before running)
- Create restore point - do this first
- Startup apps - tick/untick what starts with Windows (same switch as Task
  Manager, nothing deleted, can be turned back on). Red KEEP items = drivers.
- Cleaner - temp files, Windows Update and Delivery Optimization caches,
  Chrome/Edge/Firefox cache (passwords and history kept), error reports.
  Crash dumps and Recycle Bin are optional and unticked by default.
- Remove programs - bloatware, trialware and scam remote-access apps are
  listed first in red. Runs each program's own uninstaller one at a time.
- Turn off ads, tips and pop-ups - tips, auto-installing apps, Settings ads,
  "Finish setting up" screens, lock screen ads, Start menu promotions,
  File Explorer ads, Bing in Start search, news widget, Copilot button,
  advertising ID, Game Bar recording, all notifications. Ticked = OFF;
  untick to turn something back on. Applies to the signed-in account.
- Power plan: Balanced, flush DNS, reset network, fix Windows Update,
  system file repair (DISM + SFC), memory test.

Everything you do in the Fixes tab is listed under "Work performed" on the
customer report.

Keep logo.png in this folder - it puts the Electronic Fix logo on the app and reports.

Only the Fixes tab changes anything on the computer. The tests only read.
Customer files and the Recycle Bin are never deleted.

THIRD-PARTY TOOLS
Malwarebytes AdwCleaner is made by Malwarebytes, not Electronic Fix. This tool does
not include, download, run or control it - the Malware scan menu only opens the
official Malwarebytes page. Use AdwCleaner under Malwarebytes' own license agreement.
RKill is made by BleepingComputer, not Electronic Fix. It is not included, downloaded
or run by this tool - the menu only opens BleepingComputer's official RKill page.
