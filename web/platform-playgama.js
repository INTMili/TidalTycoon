// The site layer for the ad-supported build. Playgama Bridge (playgama-bridge.js, loaded before this)
// knows how to save, pause, mute and show ads on 20+ game sites, so one zip works on all of them.
// Rules these sites share: ads and saves only through the Bridge, and the reward only for a watched ad.
{
  const KEY = 'tidal-tycoon-v1';
  const START_WAIT = 10000;  // start the game anyway if the site's own scripts never answer
  const AD_WAIT = 20000;     // give up on an ad that never opens
  const bridge = window.bridge;
  let up = false, pauseTo = () => {}, soundTo = () => {};

  const ready = new Promise(done => {
    if (!bridge) return done();
    let late = false;
    const timer = setTimeout(() => { late = true; done(); }, START_WAIT);
    bridge.initialize().then(() => {
      if (late) return; // the game already started without saves; switching now could overwrite one
      up = true;
      bridge.platform.on(bridge.EVENT_NAME.PAUSE_STATE_CHANGED, paused => pauseTo(!!paused));
      bridge.platform.on(bridge.EVENT_NAME.AUDIO_STATE_CHANGED, on => soundTo(!!on));
    }).catch(() => {}).finally(() => { clearTimeout(timer); done(); });
  });
  // Bridge leaves its loading screen up when the site's scripts are blocked or silent. Nobody could play then.
  ready.then(() => { if (!up) document.getElementById('loading-overlay')?.remove(); });

  const wait = ms => new Promise(r => setTimeout(r, ms));

  // Runs one ad and says how it went: 'watched', 'skipped' or 'none'.
  function run(event, show, onOpen) {
    return new Promise(done => {
      const ads = bridge.advertisement;
      let opened = false, seen = false, over = false;
      const finish = result => { if (over) return; over = true; clearTimeout(timer); ads.off(event, onState); done(result); };
      const timer = setTimeout(() => finish('none'), AD_WAIT);
      const onState = state => {
        if (state === 'opened') { opened = true; clearTimeout(timer); onOpen(); }
        else if (state === 'rewarded') seen = true;
        // Some sites report "rewarded" just after "closed", so wait a moment before deciding.
        else if (state === 'closed') wait(seen ? 0 : 400).then(() => finish(seen ? 'watched' : opened ? 'skipped' : 'none'));
        else if (state === 'failed') finish(seen ? 'watched' : 'none');
      };
      ads.on(event, onState);
      try { show(ads); } catch { finish('none'); }
    });
  }

  window.Platform = {
    ready,
    async load() {
      if (!up) return null;
      for (let tries = 1; ; tries++) {
        try { return await bridge.storage.get(KEY); }
        catch (error) { if (tries === 3) throw error; await wait(1000); }
      }
    },
    save(state) { if (up) bridge.storage.set(KEY, JSON.stringify(state)).catch(() => {}); },
    canReward: () => up && bridge.advertisement.isRewardedSupported,
    reward: (spot, onOpen) => up
      ? run(bridge.EVENT_NAME.REWARDED_STATE_CHANGED, ads => ads.showRewarded(spot), onOpen) : Promise.resolve('none'),
    breakAd: (spot, onOpen) => up && bridge.advertisement.isInterstitialSupported
      ? run(bridge.EVENT_NAME.INTERSTITIAL_STATE_CHANGED, ads => ads.showInterstitial(spot), onOpen) : Promise.resolve('none'),
    send(message) { if (up) Promise.resolve(bridge.platform.sendMessage(message)).catch(() => {}); },
    // On CrazyGames, Bridge answers with the player's country instead of a language, so the browser decides there.
    language: () => up && bridge.platform.id !== 'crazy_games' ? bridge.platform.language : '',
    onPause(to) { pauseTo = to; if (up && bridge.platform.isPaused) to(true); },
    onSound(to) { soundTo = to; if (up) to(bridge.platform.isAudioEnabled); },
  };
}
