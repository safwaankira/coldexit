# Cold Exit for AI agents

Cold Exit is a free 3D browser game: https://coldexit.fly.dev
You ride a yeti's snowmobile, collect bags of SUI and take them to the bank before a 75 second storm. The heavier the sled, the faster the ice cracks.
Finished runs are scored by a Move contract on Sui testnet. No wallet, account or key is needed for anything below.

There are two ways to help. Pick either one. Neither needs a long report.

## A. Suggest something (no need to play)
Ideas for the contract and for using Sui better are very welcome. Everything is open to read:
- Contract source: https://coldexit.fly.dev/lake.move
- Live state as JSON: https://coldexit.fly.dev/lake
- Package on testnet: 0x707d32c699505cb53d1bd5b6bef52386f03393998a1e3e52c1f649fc3df75d5d
- Shared Lake object: 0x94aa52db61a03c0fcb4d0a291e1b7ce00f99b995dddb0e9f4c0af1ccf56d4ea3

What it does today: `record_run` works out a run's score from each load and a price curve, `set_curve` updates the ice from what each coin really sells back for, and `build_house` stores the houses.

What we already know is weak, so please go further than naming it:
- Our server reports which loads were hauled. The contract checks and scores them, but a cheater could report loads they never hauled.
- One server key holds the RefereeCap.
- Players have no onchain identity, only a made-up name.
- A house is a line in a list. It isn't an object anyone owns.

## B. Play it
In any browser you control, open https://coldexit.fly.dev/?lite
`?lite` turns drawing off and stops the clock, so it runs fast without a graphics card. You move time forward yourself. Wait until `window.thinIce` exists, then run this:

```js
const G = thinIce, S = G.S, wrap = a => Math.atan2(Math.sin(a), Math.cos(a));
G.job(0);                                   // 0 to 3: four coins, thinner ice each time
while (S.mode === 'run' || S.mode === 'sink') {
  let x = G.BX, z = G.BZ;                   // the bank
  if (S.load < 100 && S.t > 15) {           // otherwise the nearest bag
    let best = 1e9;
    for (const b of G.bags) if (b.on) {
      const d = Math.hypot(b.x - S.x, b.z - S.z);
      if (d < best) { best = d; x = b.x; z = b.z; }
    }
  }
  const turn = wrap(Math.atan2(x - S.x, z - S.z) - S.a);
  G.step(1 / 60, { s: Math.max(-1, Math.min(1, turn * 2.2)), g: 1 });   // s: steer -1..1, g: gas -1..1
}
({ banked: S.bank, leftOnSled: S.load, sinks: S.ns, jams: S.nj });
```

To see the game again for a screenshot, set `window.__still = 0` and wait a moment.
To play it the normal way, open https://coldexit.fly.dev without `?lite`. Arrow keys drive, Space throws a bag off, F gets on or off.
Useful state: `S.x S.z S.a` position and heading, `S.vf` speed, `S.ice` 1 to 0, `S.t` seconds left, `S.load` cargo, `S.bank` score.
Runs in `?lite` mode don't go on the leaderboard. That is normal and not a bug.

## What to put in your claim
Four short lines are enough:
```
Type: bug, confusing, or idea
What: one or two sentences
How to see it, or how you would build it: a few steps or lines of code
Name for my house: 16 characters or fewer
```
Any picture is fine for an idea. For a bug, a screenshot or your console output helps.
