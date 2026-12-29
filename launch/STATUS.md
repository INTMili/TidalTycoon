# Web launch status

Read this first when you pick the work back up. Work happens on the branch `claude/web-launch`.

**Goal:** put Tidal Tycoon on browser game sites, where ads earn a little money with no upkeep. Everything has to stay free of cost.

## Ground rules

- Spend nothing. Don't create accounts or accept terms in the owner's name.
- Don't touch the owner's other games, and don't push to `main`.
- The reward in the game comes only from a fully watched ad, and saying no to an ad never costs the player anything.

## Done

- The browser game fills any window from 320 px phones to 1920 × 1080, with sound, a mute button and a "next goal" card.
- Two builds from one source: `ads` for game sites (Playgama Bridge 2.5.3) and `plain` without ads.
- A golden fish swims by every minute or two and pays half a minute of income to whoever catches it. It never swims over an ad button.
- Gifts: riding the tide past 5, 15, 40, 100… moonstones lets the player pick one of three permanent gifts.
- The golden fish and the gifts are only in the browser game, not in the iPhone app.
- 12 languages: English, Spanish, Portuguese, French, German, Italian, Polish, Turkish, Russian, Indonesian, Japanese and Korean. The game follows the site or the browser, and there is a menu on the High tide tab. AI wrote the translations and no native speaker has checked them.
- Tests in a real browser for saving, offline earnings, every way an ad can end, blocked site scripts, 11 screen sizes, and every language on 5 sizes. The game sites' own scripts are stand-ins in these tests, so the first upload to a real site still needs a look.
- Covers, screenshots, two preview videos and the listing text.

## Waiting for the owner

1. A free account at developer.playgama.com.
2. Playgama's connector added to Claude: `https://developer.playgama.com/api/mcp`. With it, Claude can upload the game and fill in the form.
3. Pressing Submit in the Playgama console, and adding payout details. Payouts start at $100.

## Rebuild everything

```
node tools/build-web.mjs                 # dist/tidal-tycoon-ads.zip and dist/tidal-tycoon-plain.zip
node tools/test-web.cjs                  # under a minute; six parts side by side
node tools/check-lang.mjs                # sentences that a language is missing (the build checks this too)
node tools/make-covers.cjs               # launch/art
node tools/make-media.cjs shots          # launch/screenshots
node tools/make-media.cjs video-wide     # launch/video, not kept in git (video-tall makes the other one)
```

## Later

Nothing is left to do without the owner. These two need an account from them as well:

1. itch.io with the plain build. Browser games can only take donations there.
2. Kongregate (70% share, but its ads are paused until some time in 2027).
