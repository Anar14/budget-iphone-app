# Putting Qəpik-quruş on your iPhone for free (Windows PC + AltStore)

This uses your normal, free Apple ID. There's no Developer Program fee.
The catch: Apple lets a free install run for **7 days**, so it has to be refreshed every week.
AltStore does that by itself over Wi‑Fi while your PC is on. Your data stays when it refreshes.

## Once, on the Windows PC

1. **Install iTunes and iCloud from Apple's website, not the Microsoft Store.**
   AltServer cannot see the Microsoft Store versions. If you have them, uninstall them first.
   Apple's own pages now only point to the Microsoft Store, so use these direct links (the same ones the
   [AltStore Windows guide](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows) gives):
   - iTunes (64-bit Windows): <https://www.apple.com/itunes/download/win64>
     (also on apple.com/itunes under *Looking for other versions?* → Windows)
   - iCloud: <https://updates.cdn-apple.com/2020/windows/001-39935-20200911-1A70AA56-F448-11EA-8CC0-99D41950005E/iCloudSetup.exe>
     (an older 2020 version; that is fine, AltServer only uses it in the background)

   Restart the PC after installing both.
2. **Install AltServer** from <https://altstore.io> (choose *AltStore Classic* → Windows). Run it.
   It appears as a small diamond icon next to the clock (it may hide under the **^** arrow).
3. Connect the iPhone with a cable. On the iPhone, tap **Trust** and enter your passcode.
4. Open iTunes, click the small phone icon, and turn on **Sync with this iPhone over Wi‑Fi**. Click Apply.
   This is what lets AltStore refresh the app later without a cable.

## Once, install AltStore on the iPhone

1. Click the AltServer icon → **Install AltStore** → choose your iPhone.
2. Sign in with your Apple ID. This only creates the free signing certificate for your own phone.
3. On the iPhone, go to **Settings → General → VPN & Device Management**, tap your Apple ID, and tap **Trust**.
4. Go to **Settings → Privacy & Security → Developer Mode**, turn it on, and let the iPhone restart.
   After the restart, tap **Turn On** when asked.

## Get the app file

1. On the iPhone, open Safari and sign in to GitHub.
2. Open <https://github.com/Anar14/budget-iphone-app/releases/tag/latest>.
3. Tap **Qepik-qurus.ipa** and download it. It goes to the Files app, in Downloads.

## Install Qəpik-quruş

1. Make sure the PC is on, AltServer is running, and the iPhone is on the same Wi‑Fi (or plugged in).
2. Open **AltStore** on the iPhone → **My Apps** → **+** at the top.
3. Choose **Qepik-qurus.ipa** from Downloads. After a minute, Qəpik-quruş appears on your Home Screen.

## Every week

- AltStore refreshes apps by itself when the PC is on, AltServer is running, and the iPhone is on the same Wi‑Fi.
- To do it by hand: open AltStore → **My Apps** → **Refresh All**.
- AltStore shows how many days are left. If an app does run out, refresh it. Your data is kept.

## Getting a new version

1. Ask for the change. A new app file is built by itself each time a change to the app is merged.
   (To build one anyway, open <https://github.com/Anar14/budget-iphone-app/actions/workflows/ipa.yml>
   and tap **Run workflow**.)
2. About 10 minutes after the merge, download **Qepik-qurus.ipa** again from the Releases link above.
3. In AltStore → My Apps → **+**, choose the new file. It installs over the old one and keeps your data.

## Good to know

- A free Apple ID can have **3** sideloaded apps at once, and AltStore counts as one of them.
- Apple Pay capture, reminders and Face ID all work. Set up the capture in Qəpik-quruş → Settings → Automatic capture.
- **Sideloadly** (<https://sideloadly.io>) also works with the same iTunes and iCloud setup.
  It doesn't refresh by itself, so you'd reinstall from the PC every 7 days.
- Later, if you join the Apple Developer Program, you can switch to TestFlight (see `INSTALL-ON-IPHONE.md`),
  and the 7-day limit goes away.
