ELECTRONIC FIX - PC CHECKUP  v10.2
==================================

HOW TO RUN
1. Copy this whole folder to a USB drive.
2. On the customer's PC, double-click Run-Checkup.bat and click "Yes".
3. Follow the steps across the top: Diagnose > Fix > Re-check > Report.
   - Diagnose: Check page - pick Check-in, tick the tests, click RUN CHECKUP.
   - Fix: Fix page - create a restore point FIRST, then run any fixes.
     Hardware page: hands-on tests, mark each Pass or Fail.
   - Re-check: click it at the top - runs the checkup again as a Pickup and
     shows before / after.
   - Report: click it at the top (or SAVE REPORTS). Two reports go in the
     "Reports" folder on the USB drive:
     ...-CUSTOMER.html  plain-English summary with your logo (opens to print/PDF)
     ...-TECH.html      full technical details for the bench
   (plus ...-BATTERY.html for laptops)

NEW IN v10.2 - PRINT STICKERS ON THE SHOP DYMO FROM ANY BENCH PC
1. On the shop PC with the DYMO plugged in, run PC Checkup from the USB drive
   once and choose Tools > Set up this PC as the shop label printer. It shares
   the DYMO, opens printer sharing in the firewall (private networks only) and
   adds a hidden account "eflabels" that is only used for printing. The
   printer details are saved in this USB drive's settings.json.
2. On a bench PC: connect it to the shop network, then Tools > Print service
   sticker. It connects to the DYMO by itself (the first time installs the
   driver, about 30 seconds).
3. Clean exit removes the DYMO connection from the customer's PC.
The shop PC must be on and awake. settings.json now holds the printing
account's password - it can only print labels, but keep the USB drive safe.
If you use more than one USB drive, copy settings.json to each one.

NEW IN v10.1 - PICKUP TOOLS (Tools page > Pickup)
- Quality check before pickup: re-check done, problems left, hardware tests,
  Windows activated, internet, clock, virus protection, free space, no restart
  waiting, overnight mode finished, reports saved, clean exit done. Anything
  not right gets a Fix button.
- Counter screen for the customer: full-screen "Your computer is ready!" with
  the health score, speed wins and what you did. Click or Esc to close.
- Print service sticker: logo, service date, warranty end date, phone and
  website on your label printer (DYMO, Brother and others). Warranty length is
  on the Settings page (90 days to start). The PC remembers the warranty date -
  when it comes back, the tool says if it's still under warranty.
- Clean exit: removes the tool's temporary files, test browser windows and
  overnight mode files, puts sleep settings back, and deletes the tool's own
  files if it was copied onto the PC (when it closes - reports stay). The
  Electronic Fix support info and desktop shortcut stay.

NEW IN v10
- Overnight mode (Fix page > Start here): runs Windows updates (restarting
  as many times as needed), driver updates, a memory test, DISM + SFC, a drive
  check and a Defender full scan by itself - nobody has to sign in. It can do
  the full service first. Next morning, open PC Checkup: the results go
  straight into Work Performed and it offers the Re-check. Open Overnight
  mode again while it runs to see progress or stop it. Leave the PC plugged
  in and online. (It runs as a hidden Windows task and removes itself when
  done; sleep settings are put back.)
- Before-reinstall rescue (Tools page): one sheet with the Windows key and
  activation type, BitLocker recovery keys, user accounts, Office, Wi-Fi
  passwords, printers (with IP addresses), fixed IP / DNS / mapped drives,
  which browsers are signed in, the program list, a picture of the desktop,
  and optionally the drivers. Saved in Reports\Rescue - it has passwords and
  keys, so delete it after the job. Reset or reinstall Windows offers it first.
- After reinstall: put things back (Tools page): adds the saved Wi-Fi networks
  and reinstalls the programs from the rescue folder.
- Speed score (new test, about 40 seconds): processor (one core and all
  cores), drive speed for large and small files, and Windows' own start-up
  time. 100 = a typical modern laptop with an SSD. At pickup the customer
  report shows wins like "Starts up 3.0x faster (94 -> 31 seconds)".
  Tip: restart the PC and wait 2 minutes before the pickup check so the
  start-up time is fresh.

NEW IN v9 - EASIER TO GET AROUND
- Left side: Check, Fix, Hardware, Tools and Settings pages.
- Step bar across the top shows what's done and what's next. Click a step.
- Malware cleanup page: RKill > Defender > Safety Scanner > AdwCleaner >
  hiding places and browsers, with ticks so nothing gets skipped.
- Questions and messages slide in on the right instead of pop-up boxes.
- Search: press Ctrl+K and type ("driver", "battery", "wifi"), then Enter.
- Pinned: right-click any button to pin it to the top of the Fix page.
- Task bar at the bottom shows what's running, with a Cancel button.
- Results: click a section heading to fold it up, or "Collapse all".
- Settings page: shop name, phone, website, hours, report options and prices.
  The app list and startup list are still in settings.json (button on the page).

BEFORE & AFTER
At check-in, run the checkup in Check-in mode. At pickup, on the same computer,
choose Pickup and run it again. The reports show what got better
(startup programs, junk files, free space, speed and so on).
Check-in snapshots are saved in Reports\Snapshots on the USB drive.

If Windows says the files are blocked: right-click each file -> Properties ->
tick "Unblock" -> OK.

NEW IN v8
- Network troubleshooter (Fix page, or click "No internet" in the results):
  tests adapter > IP address > router > internet > DNS > websites and says
  in plain words where it breaks, with the right fix button.
- Detailed drive health (Check page): hours used, reallocated / pending /
  unreadable sectors, cable errors, SSD life left and data written.
- Battery drain test (Hardware page, laptops): unplug, run 5-30 minutes,
  get real battery life for light use.
- Webcam and microphone test (Hardware page): live camera preview, mic level
  meter and record-and-play-back, in one window.
- Malware hiding places (Check page + Fix page): suspicious scheduled tasks,
  services, startup entries, hidden WMI triggers and Defender exclusions.
  The fix DISABLES them (not deletes), so they can be turned back on.
- Microsoft Safety Scanner as a second opinion (Fix > Malware cleanup).
- Remove browser extensions directly (Chrome, Edge, Firefox) - adware-looking
  ones are ticked for you. Browsers are closed first.
- Reset or reinstall Windows: Reset this PC, restart into recovery, or
  download Microsoft's Windows 11 / Windows 10 install tools.

NEW IN v7
- Click to fix: problems in the results have a red "Fix" button - click the
  line to fix it (proxy, hosts file, Defender, clock, startup apps, drivers,
  junk files, bloatware, drive errors, restart and more).
- Quick fixes: after a checkup, "Safe fixes ready" fixes every low-risk item
  in one click (also on the Fix page as "Fix all safe issues").
- Find and install missing drivers from Windows Update.
- Install Windows updates inside the tool, with progress.
- Blue screen explainer: crash codes translated into a likely cause
  (driver, RAM, drive, graphics, overheating) with the right fix button.
- Windows repairs: clock, printing, sound, Bluetooth, Windows Search,
  Microsoft Store, Start menu, fast DNS, Defender/firewall, proxy, hosts.
- Drive repair: check for errors, fix at next restart, optimize, remove the
  old Windows install and update leftovers.
- Live monitor (bottom right): CPU, RAM, disk and temperature.
- New check: clock accuracy (a wrong clock breaks websites and sign-ins).

NEW IN v6
- PC Health Score (0-100) after every checkup: shown in the window, on both
  reports, in the copied notes and in the before / after table.
- Add Electronic Fix to Windows (Fix page, also part of FULL SERVICE):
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
  hardware tests). Do the Hardware page tests BEFORE running it.
- Disk speed test (auto tests, unticked by default - takes 1-2 minutes).
- Stress test (Hardware page): all CPU cores at 100% with live temperature.
- Recommended repairs / upgrades: built from the results (HDD -> SSD, low RAM,
  battery, overheating, failed hardware tests...). Put your prices in
  settings.json (Fixes > Settings). Set "ShowRecommendationsOnCustomerReport"
  to false to keep them on the technician report only.
- Fix page: FULL SERVICE (one click), Back up customer data, Restore from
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

Everything you do in the Fix page is listed under "Work performed" on the
customer report.

Keep logo.png in this folder - it puts the Electronic Fix logo on the app and reports.

Only the Fix page changes anything on the computer. The tests only read.
Customer files and the Recycle Bin are never deleted.

THIRD-PARTY TOOLS
Malwarebytes AdwCleaner is made by Malwarebytes, not Electronic Fix. This tool does
not include, download, run or control it - the Malware cleanup page only opens the
official Malwarebytes page. Use AdwCleaner under Malwarebytes' own license agreement.
RKill is made by BleepingComputer, not Electronic Fix. It is not included, downloaded
or run by this tool - the Malware cleanup page only opens BleepingComputer's official RKill page.
