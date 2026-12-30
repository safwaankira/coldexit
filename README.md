# Cold Exit

Lofi hauls SUI across a frozen lake where the ice is only as strong as the coin's real exit price, so greed literally sinks you.

**Play:** https://cold-exit.fly.dev (any phone or computer, no wallet)

Test version. In active development for CLAY Hackathon III.

## What works today
- Four 75-second jobs, free roam, walking, borrowed cars, a rival rider, three radio stations: [src/game.js](src/game.js)
- Ice strength per coin from measured sell-back prices (29 December 2026): [data-probe/curve.json](data-probe/curve.json), measured with [data-probe/curve.mjs](data-probe/curve.mjs)
- One command that plays the game on four screen types: [scripts/verify.py](scripts/verify.py)

Not built yet: live prices, Sui leaderboard. Nothing in this version is on chain.

## Run it
    npm install
    npm run build
    npm start

## Credits
See [public/assets/credits.txt](public/assets/credits.txt). Development started on 29 December 2026; earlier versions were made as private pages before this repo existed.
