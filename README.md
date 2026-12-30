# Cold Exit

**Lofi hauls SUI across a frozen lake where the ice is only as strong as the coin's real exit price, so greed literally sinks you.**

**Play:** https://coldexit.fly.dev (any phone or computer, no wallet, one tap). Press **Watch the short tour** on the first screen to see the best parts.

![The village on the lake: every house carries the name of someone who broke the game](docs/village.jpg)

Made for CLAY Hackathon III. It runs on Sui testnet and moves no real money.

## How it plays
- You have 75 seconds. Load bags of SUI on the sled, ride them to the bank, get back out before the storm.
- Each round is one Sui coin (LOFI, TURBOS, VICTORY, MEMEFI). A coin that is hard to sell makes thin ice, so a big load gives you less and breaks the lake sooner.
- Outside the rounds you can walk the town, borrow cars and change the radio. After the last job, you outrun the crack to the harbour.

## What Sui does here
Contract: [chain/move/sources/lake.move](chain/move/sources/lake.move), 19 tests in [lake_tests.move](chain/move/tests/lake_tests.move).

| On chain | How |
|---|---|
| Ice from real prices | The server asks Cetus routes what each load of SUI would sell back for and stores the curve in the contract. A new curve starts a new season and keeps the old champion. The first season uses quotes from 29 December 2026. |
| Scores the contract works out itself | It receives the route, not the score. `ride()` follows every point, checks speed, distance, time, pickups and deliveries, then prices each delivery on that coin's ice. |
| A village of people who broke the game | One house per person whose report led to a fix, with a link to their claim. Deliver exactly 75 SUI in a round to light a window. |
| Houses you can own | `give_deed()` sends a house to its finder's address. |

Why a chain: anyone can re-check a score from its route, and the credits can't be quietly edited out.

| Sui testnet | |
|---|---|
| Current package | [`0x29281f1d…1019`](https://suiscan.xyz/testnet/object/0x29281f1d141e2277fbad30dbcd861ce3965fbd26c72490ba053b75536e651019) |
| Lake (shared object) | [`0x01254e4f…a0d8`](https://suiscan.xyz/testnet/object/0x01254e4f5b428d5fbf27de71732463b5425634b7d4917fbeaff192bd6282a0d8) |
| First publish | [`2gnn6AHa…Nd7s`](https://suiscan.xyz/testnet/tx/2gnn6AHazdA6L2BGRwL3LQ1BCYKoFACdrEbAm7QJNd7s) |
| Latest upgrade | [`2uEHoizK…kgH2`](https://suiscan.xyz/testnet/tx/2uEHoizK6SqFT6f7oYhVcZCjpNekqPXeF3f2SsKskgH2) |

## Broken in public
We put up [an open bounty to break the game](https://poidh.xyz/base/bounty/1645). Thirteen people and agents did. Two of them farmed scores past the contract: one by camping in the bank, one by loading up right at the start line. Both routes are refused now, and both have a house.

## Who you have to trust
- One server key (the "referee") sends runs, prices and houses to the contract. It can't write a score without a route that passes, but it does decide which runs to send and which prices to post.
- The contract doesn't know where the bags lay on the lake, so a carefully forged route is still possible. The known weak spots are listed in [public/agents.md](public/agents.md).

## Where things are
- The game, one file: [src/game.js](src/game.js)
- Prices, run checks and the link to Sui: [src/lake.mjs](src/lake.mjs), [server.mjs](server.mjs)
- For AI agents, with a script that plays a round in under a second: [public/agents.md](public/agents.md)
- Tests that play the game in a real browser: [scripts/](scripts/)

## Run it
    npm install
    npm run build
    NO_CHAIN=1 npm start

Then open http://localhost:8080. `npm run verify` plays the game on four screen sizes (needs Python, Playwright and Chrome).

## Credits
Lofi's name, wordmark and flag belong to the Lofi team and are used with the founder's permission. This is a fan-made entry, not an official Lofi product. Textures and props are CC0 from Poly Haven, the engine is three.js (MIT). Everything is listed in [public/assets/credits.txt](public/assets/credits.txt).

Development started on 29 December 2026. The first versions were private pages, made before this repo's first commit.
