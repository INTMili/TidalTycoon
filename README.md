# Tidal Tycoon

An idle tycoon game for iPhone, set under the sea. You start by selling shells and grow into a sunken city. Along the way you hire managers to run each business, buy profit upgrades, and ride the *high tide* to restart with moonstones that boost every profit.

![The web demo mid-game](docs/screenshot.png)

The repo holds two builds of the same game:

| | What | Where |
|---|---|---|
| **iOS app** | Native SwiftUI app, iOS 17+ | `TidalTycoon.xcodeproj` |
| **Web demo** | The same game in one HTML file, for trying the gameplay and tuning numbers | `web/index.html` |

## Run it on your iPhone

You need a Mac with **Xcode 16 or newer**.

1. Open `TidalTycoon.xcodeproj`. Xcode resolves the local `TycoonCore` package by itself.
2. Pick an iPhone simulator in the toolbar and press **Run** (⌘R).
3. To run on your own phone: select the **TidalTycoon** target, open **Signing & Capabilities**, choose your Team, and change the bundle identifier from `com.example.TidalTycoon` to something of your own, such as `com.yourname.tidaltycoon`. Then plug in the phone and run.

> **What's been verified:** the game rules package (`TycoonCore`) compiles cleanly in Swift 6 mode and passes all 18 unit tests, and the web demo has been played through end to end. The SwiftUI screens were written without a Mac, so they haven't been compiled yet. The first build may turn up a few small errors; paste them back to Claude if you hit any.

## How the game plays

| Mechanic | How it works |
|---|---|
| **Businesses** | 8 of them, from Shell stall to Sunken city. Each runs in cycles and pays per cycle. Each unit costs 7–15% more than the last. |
| **Tapping** | A business without a manager runs one cycle per tap. |
| **Managers** | One per business. A manager runs it nonstop, including while the app is closed (up to 8 hours). |
| **Milestones** | Owning 10, 25, 50, 100, 150 … 500 of a business doubles its profit each time. |
| **Upgrades** | 28 one-time ×3 boosts: three per business, plus four "tides" that boost everything. |
| **High tide (prestige)** | Reset cash, businesses, managers and upgrades for moonstones. Each moonstone is +2% to all profit. You can claim `floor(sqrt(all-time earnings / 1e9))` moonstones in total. |
| **Buy amounts** | ×1, ×10, ×100, Next milestone, Max. |

A simulated greedy player opens every business in about 90 minutes. The first high tide is worth taking after 2–3 hours, for roughly +40–150% profit.

## Project layout

```
TidalTycoon.xcodeproj         Xcode project (folders sync automatically: new files are picked up)
TidalTycoon-Info.plist        Extra Info.plist keys (dark launch screen)
TidalTycoon/                  The app target
  TidalTycoonApp.swift        Entry point; pauses and resumes the game with the app
  Store/GameStore.swift       Game loop (30 updates/s), autosave, offline earnings, toasts
  Store/SaveFile.swift        JSON save in Application Support
  Views/                      SwiftUI screens: scene header, Build, Managers, Upgrades, High tide
  Assets.xcassets/            App icon, sprites, scene backdrop, colors
Packages/TycoonCore/          Game rules as a Swift package, with no UI code
  Sources/TycoonCore/
    Balance.swift             ← every tuning number lives here
    GameState.swift           What gets saved (old saves keep loading as you add content)
    Economy.swift             Costs, income, ticking, offline progress, prestige
    Format.swift              1.23K / 4.56M / … / aa, ab number formatting
  Tests/                      Unit tests for all of the above
web/index.html                Playable web version
tools/sim.js                  Simulates a player to check pacing
tools/render-assets.js        Re-renders the sprites and icon from the SVG art in web/index.html
```

## Common tasks

**Run the tests.** In Terminal: `cd Packages/TycoonCore && swift test`. In Xcode, choose the `TycoonCore` scheme and press ⌘U.

**Change the balance.** Edit `Balance.swift`, and make the same change at the top of the script in `web/index.html`. Then check the pacing with `node tools/sim.js`, which reads the numbers from the web demo.

**Add a business.** Add a `BusinessSpec` to `Balance.businesses`. Draw a 64×64 `<symbol id="s-yourid">` in `web/index.html`, then run `node tools/render-assets.js && python3 tools/flatten-icon.py` (needs Node with Playwright, and Python with Pillow). Finally, give it a spot in `UnderseaScene.placements`. Existing saves pick up the new business automatically.

**Play the web demo.** Open `web/index.html` in any browser. Progress saves in the browser.

## Ideas for what's next

- **Sound and juice:** coin sounds, particle bursts on milestones, a satisfying cash counter.
- **More content:** a second ocean after a few high tides, events, achievements.
- **Retention:** daily rewards, and timed boosts (for example ×2 profit for 10 minutes).
- **Money, if you want it:** rewarded ads for boosts or doubled offline earnings (Google AdMob), or a one-time "double profit forever" in-app purchase (StoreKit 2).
- **Platform:** iCloud save sync, Game Center leaderboards, and iPad layout (the app is iPhone-only for now).
- **Shipping:** set your Team and bundle ID, add screenshots in App Store Connect, archive (Product ▸ Archive), and upload through TestFlight.
