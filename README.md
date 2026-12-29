# Tidal Tycoon

An idle tycoon game for iPhone, set under the sea. You start by selling shells and grow into a sunken city. Along the way you hire managers to run each business, buy profit upgrades, and ride the *high tide* to restart with moonstones that boost every profit.

![The iPhone app: the Build tab, the High tide tab and the achievements list](docs/ios-screens.png)

*Screenshots from the iPhone simulator, taken by CI.*

The repo holds two builds of the same game:

| | What | Where |
|---|---|---|
| **iOS app** | Native SwiftUI app, iOS 17+ | `TidalTycoon.xcodeproj` |
| **Web game** | The same game in one HTML file, in 12 languages. It also builds into zips for game sites, with or without ads | `web/index.html` |

## Run it on your iPhone

You need a Mac with **Xcode 16 or newer**.

1. Open `TidalTycoon.xcodeproj`. Xcode resolves the local `TycoonCore` package by itself.
2. Pick an iPhone simulator in the toolbar and press **Run** (⌘R).
3. To run on your own phone: select the **TidalTycoon** target, open **Signing & Capabilities**, choose your Team, and change the bundle identifier from `com.example.TidalTycoon` to something of your own, such as `com.yourname.tidaltycoon`. Then plug in the phone and run.

> **What's been verified:** every push is built on a GitHub Mac (Xcode 26) by the CI workflow. It runs the 34 unit tests of the game rules, builds the app for the iPhone simulator, and takes screenshots of every screen. The web game has been played through end to end in a headless browser. Nothing has been run on a physical iPhone yet, so sound, vibration and notifications are worth a check on your own phone.

## How the game plays

| Mechanic | How it works |
|---|---|
| **Businesses** | 8 of them, from Shell stall to Sunken city. Each runs in cycles and pays per cycle. Each unit costs 7–15% more than the last. |
| **Tapping** | A business without a manager runs one cycle per tap. |
| **Managers** | One per business. A manager runs it nonstop, including while the app is closed (up to 8 hours). |
| **Milestones** | Owning 10, 25, 50, 100, 150 … 500 of a business doubles its profit each time. |
| **Upgrades** | 28 one-time ×3 boosts: three per business, plus four "tides" that boost everything. |
| **High tide (prestige)** | Reset cash, businesses, managers and upgrades for moonstones. Each moonstone is +2% to all profit. You can claim `floor(sqrt(all-time earnings / 1e9))` moonstones in total. |
| **Tide surge** | A free ×2 profit boost for 10 minutes. It recharges 4 hours after you start it, even while the app is closed. |
| **Daily tide chest** | Free coins once a day: 30 minutes of manager income, or at least 50. Open one on consecutive days for +25% a day, up to day 7; miss more than 48 hours and the streak starts over. It sits at the top of the Build tab when it's ready. |
| **Achievements** | 12 goals, such as owning 100 shell stalls or riding your first high tide. Each one is +5% to all profit for good: achievements survive the high tide. Tap the trophy in the header to see them. |
| **Reminders** | Optional notifications when the surge has recharged, when the next chest is ready, and when your managers have filled 8 hours of earnings. The app asks for permission the first time you start a surge, and you can turn reminders off in Settings. |
| **Buy amounts** | ×1, ×10, ×100, Next milestone, Max. |
| **Feel** | Sound effects (they follow the silent switch and never stop your music), vibration, and floating "+coins" when a business pays out. Both can be turned off in Settings (gear icon). |

A simulated greedy player opens every business in about 90 minutes. The first high tide is worth taking after 2–3 hours, for roughly +40–150% profit.

## Project layout

```
TidalTycoon.xcodeproj         Xcode project (folders sync automatically: new files are picked up)
TidalTycoon-Info.plist        Extra Info.plist keys (dark launch screen, no custom encryption)
TidalTycoon/                  The app target
  TidalTycoonApp.swift        Entry point; pauses and resumes the game with the app
  Store/GameStore.swift       Game loop (30 updates/s), autosave, offline earnings, toasts
  Store/SaveFile.swift        JSON save in Application Support
  Store/SoundPlayer.swift     Sound effects
  Sounds/                     The effects, as small WAV files
  Store/Reminders.swift       Local notifications: surge ready, chest ready, vaults full
  Views/                      SwiftUI screens: scene header, Build, Managers, Upgrades, High tide, Achievements, Settings
  Assets.xcassets/            App icon, sprites, scene backdrop, colors
  PrivacyInfo.xcprivacy       Apple's privacy manifest: no tracking, no data collected
Packages/TycoonCore/          Game rules as a Swift package, with no UI code
  Sources/TycoonCore/
    Balance.swift             ← every tuning number and achievement lives here
    GameState.swift           What gets saved (old saves keep loading as you add content)
    Economy.swift             Costs, income, ticking, offline progress, prestige
    Format.swift              1.23K / 4.56M / … / aa, ab number formatting
  Tests/                      Unit tests for all of the above
web/index.html                Playable web version
web/platform-playgama.js      Saving, pausing and ads on game sites, through Playgama Bridge
web/lang/                     The web game's text in 11 more languages
web/fonts/, web/vendor/       Fonts and Playgama Bridge, with their licences
launch/                       Store listing, covers, screenshots and launch status
tools/build-web.mjs           Makes the two zips for game sites and web hosts
tools/test-web.cjs            Plays both builds in a real browser
tools/check-lang.mjs          Finds sentences that a language is missing
tools/make-covers.cjs         Draws the store covers
tools/make-media.cjs          Takes the store screenshots and preview videos
tools/sim.js                  Simulates a player to check pacing
tools/render-assets.js        Re-renders the sprites and icon from the SVG art in web/index.html
tools/make-sounds.py          Re-synthesizes the sound effects
tools/ci-screenshots.sh       Builds the app and screenshots it in a simulator (used by CI)
tools/publish-screenshots.sh  Puts those screenshots on the screenshots branch (used by CI)
.github/workflows/ci.yml      Runs all of that on a GitHub macOS machine for every push
```

## Common tasks

**Publish the web game.** `node tools/build-web.mjs` makes two zips in `dist/`:

- `tidal-tycoon-ads.zip` is for Playgama, CrazyGames and other sites that Playgama Bridge supports. Ads are optional for the player: double the coins after a break or a daily chest, recharge the tide surge, or open a drifting crate.
- `tidal-tycoon-plain.zip` has no ads and loads nothing from outside. Use it for itch.io or your own web host.

Then run `node tools/test-web.cjs`. It needs [Playwright](https://playwright.dev) and takes under a minute. The listing text and pictures are in `launch/`, and `launch/STATUS.md` says what's done.

**Translate the web game.** The English text in `web/index.html` is the key, and `web/lang/` holds one file per language. After you change a sentence, run `node tools/check-lang.mjs`. It lists what each language is missing, and the zips don't build until that's fixed. To add a language, copy a file in `web/lang/`, translate it, and add it to `LANGS` in `web/index.html`. The translations were written by AI, and no native speaker has checked them yet.

**Run the tests.** In Terminal: `cd Packages/TycoonCore && swift test`. In Xcode, choose the `TycoonCore` scheme and press ⌘U.

**Change the balance.** Edit `Balance.swift`, and make the same change at the top of the script in `web/index.html` (achievements are the `ACH` list there). Then check the pacing with `node tools/sim.js`, which reads the numbers from the web demo. The golden fish and the gifts from the tide (`GIFTS`) exist only in the web game.

**Add a business.** Add a `BusinessSpec` to `Balance.businesses`. Draw a 64×64 `<symbol id="s-yourid">` in `web/index.html`, then run `node tools/render-assets.js && python3 tools/flatten-icon.py` (needs Node with Playwright, and Python with Pillow). Finally, give it a spot in `UnderseaScene.placements`. Existing saves pick up the new business automatically.

**Check a change without a Mac.** Every push runs the CI workflow on a GitHub macOS machine. It runs the tests, builds the app, and takes screenshots of every screen. The latest screenshots of each branch are on the [`screenshots` branch](../../tree/screenshots), which you can view right on GitHub; they're also attached to each run's page under **Actions**.

**Take screenshots yourself.** Debug builds accept `-startTab managers` (or `upgrades`, `tide`) and `-openSheet achievements` (or `settings`) as launch arguments. Set them in Xcode under **Product ▸ Scheme ▸ Edit Scheme ▸ Run ▸ Arguments**. `tools/ci-screenshots.sh` shows how to seed a save and capture each screen, which is also a head start on App Store screenshots.

**Play the web demo.** Open `web/index.html` in any browser. Progress saves in the browser. Opened as a file it only speaks English; the other languages need a web server, such as `python3 -m http.server`.

## Ideas for what's next

- **Juice:** a short animation when an achievement unlocks, a coin shower when the chest opens.
- **More content:** a second ocean after a few high tides, timed events, more achievements.
- **Retention:** Game Center achievements that mirror the in-game ones, a weekly bonus for a full 7-day chest streak.
- **Money, if you want it:** a rewarded ad to skip the surge cooldown or double offline earnings (Google AdMob), or a one-time "double profit forever" in-app purchase (StoreKit 2).
- **Platform:** iCloud save sync, Game Center leaderboards, and iPad layout (the app is iPhone-only for now).
- **Shipping:** set your Team and bundle ID, add screenshots in App Store Connect, archive (Product ▸ Archive), and upload through TestFlight. The privacy manifest (`TidalTycoon/PrivacyInfo.xcprivacy`) and the export-compliance answer are already in place; in App Store Connect's App Privacy section, the answer is "Data Not Collected".
