# NepalGold

macOS desktop / Notification Center widget (Small and Medium) for gold and silver rates in Nepal.

## Build and install

    ./build.sh install     # Command Line Tools only; installs to /Applications
    ./build.sh             # just build into ./build
    ./check.sh             # live fetch + parser checks + preview PNGs in build/previews

The widget's sync button needs an Xcode build: `build.sh` skips the App Intents metadata,
so the button does nothing in a Command Line Tools build.

`NepalGold.xcodeproj` is included for use with full Xcode. It has not been tested with
Xcode yet. Regenerate it after adding files with
`python3 Tools/make_xcodeproj.py`.

## Add the widget

1. Control-click an empty part of the desktop and choose **Edit Widgets…**
2. Search for **Nepal Gold**.
3. Drag the Small or Medium size onto the desktop (or into Notification Center), then click **Done**.

Notification Center: click the clock in the menu bar, then **Edit Widgets** at the bottom.

If it is not listed: open NepalGold from /Applications once, then run `killall chronod NotificationCenter`
or log out and back in.

## iPhone

`NepalGoldiOS.xcodeproj` builds the iPhone app and its Small and Medium widget (iOS 17 or later).
It shares `Shared/` and `Widget/` with the Mac version; iPhone-only files are in `iOS/`.
Built, signed and installed with Xcode 27.2 on an iPhone running iOS 27.2.1.

1. Use an Xcode new enough for your iPhone's iOS version, and add your Apple ID under Settings > Accounts.
2. Open `NepalGoldiOS.xcodeproj`. For both targets, choose your team under Signing & Capabilities.
3. Connect the iPhone, turn on Settings > Privacy & Security > Developer Mode, select it and press Run.
4. If the phone says the developer is untrusted: Settings > General > VPN & Device Management.
5. Open the app once, then touch and hold the Home Screen > Edit > Add Widget > "Nepal Gold".

With a free Apple ID the app stops opening after 7 days; press Run again to renew it.
Regenerate the project with `python3 Tools/make_xcodeproj.py --ios` (this clears the chosen team).

## Data

| Value | Source |
|---|---|
| Fine gold, per 10 g, Tejabi, silver | ramropatro.com/gold |
| Daily change | hamropatro.com/en/gold (used only if its price matches) |
| Fallback | api.gold-api.com (XAU, XAG) x open.er-api.com (USD/NPR) |

If both Nepali pages fail, a Nepali quote under 12 hours old is kept. After that the widget shows
an estimate marked **Est.**: international spot times the local premium last observed. With no
premium recorded yet it is plain spot, which was about 17% below the Nepali rate on 29 Nov 2026.
Tejabi is not estimated.

The widget asks to refresh every 30 minutes; macOS may delay this.

## Signing and App Groups

The default build is ad-hoc signed. macOS only grants App Groups to team-signed builds, so the
group is left out and the app and widget each cache their own copy. With an Apple Development
certificate:

    SIGN_IDENTITY="Apple Development: …" TEAM_ID=XXXXXXXXXX ./build.sh install

In Xcode, set your team on both targets.
