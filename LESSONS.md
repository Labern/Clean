# Lessons

Bugs hit while shipping, and their fixes. Newest first.

## 2026-12-11 · iOS device installs on the paid team (PARADOXICA Ltd)
- **App groups can't be registered from the command line.** `xcodebuild -allowProvisioningUpdates`
  (with the Xcode account or the App Store Connect API key) enables the APP_GROUPS capability but
  never creates or assigns the group itself, and the build fails with "Provisioning profile … doesn't
  match the entitlements file's value for the com.apple.security.application-groups entitlement".
  The App Store Connect API has no app-group endpoint. Fix, once per group: open the project in Xcode
  with the team set, Signing & Capabilities › App Groups, tick the group (or register it at
  developer.apple.com › Identifiers › App Groups and assign it to both App IDs). Hit by PARADOX HQ
  (`group.com.labern.paradox.hq`, app + widgets).
- **`project.yml` must set `DEVELOPMENT_TEAM`** for the Xcode GUI to show the team; `ios-device`
  passes it on the command line only.
- **GT7 Endgame (Capacitor 6) builds without CocoaPods:** `npx cap add ios --packagemanager SPM`,
  `gem install --user-install xcodeproj` for `install-plugin.sh`, and pass
  `IPHONEOS_DEPLOYMENT_TARGET=15.0` (Xcode 26 rejects the template's 13.0).
- **Wildcard dev profiles hide missing bundle IDs.** Device builds of パラドックス, Icons and GT7 signed
  with the team wildcard, so their explicit bundle IDs were never registered and App Store Connect's
  "New App" list wouldn't offer them. Register with `asc bundle-id <id> --platform IOS` before creating
  the app record.
- **Fixed for HQ, 2026-12-11:** the App Groups row only appears in Xcode once the target has
  `attributes: SystemCapabilities: com.apple.ApplicationGroups.iOS: enabled: 1` in project.yml; with
  that and `DEVELOPMENT_TEAM` set, opening Signing & Capabilities registered the group, and
  `xcodebuild -allowProvisioningUpdates` then built cleanly. It only has to happen once per group.
- **Moving an app from the free team to the paid team means deleting it first.** iOS refuses the
  upgrade ("application-identifier … does not match", MismatchedApplicationIdentifierEntitlement)
  and the old team's Keychain items are unreadable to the new one, so HQ's Keychain safety net does
  not carry over. Copy the whole data container off first (`devicectl device copy from`, source
  `Library/Application Support` and `Library/Preferences`), uninstall, install, `copy to` the same
  paths before the first launch, then launch. This kept every HQ project, note and session.
- **`devicectl` needs the phone unlocked** to launch, and to see it over Wi-Fi at all; poll in the
  background rather than failing.
- **`devicectl device copy from` can drop the connection** (NWError 54) on the first folder; retry it.
