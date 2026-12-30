/// Cold Exit on Sui. The lake keeps three things:
///  1. how strong the ice is for each coin (what that coin really sells back for),
///  2. a top ten for each job, scored here and not by the browser,
///  3. the houses people earned by finding problems in the game.
module cold_exit::lake;

use std::string::String;
use sui::clock::Clock;
use sui::event;
use sui::table::{Self, Table};

const JOBS: u64 = 4;
const BOARD: u64 = 10;
const MAX_LOAD: u64 = 400;
const MAX_TRIPS: u64 = 30;
const NAME: u64 = 24;

const ECurve: u64 = 0;
const EJob: u64 = 1;
const EUsed: u64 = 2;
const ETrips: u64 = 3;
const ELoad: u64 = 4;
const EName: u64 = 5;
const EText: u64 = 6;

/// Held by the game server. It can report runs, refresh curves and add houses.
/// It cannot choose a score, edit a past score or hold anyone's coins.
public struct RefereeCap has key, store { id: UID }

/// `loads` are SUI on the sled. `sells` are tenths of a SUI that come back for that load.
public struct Curve has store, copy, drop { coin: String, loads: vector<u64>, sells: vector<u64>, measured_ms: u64 }

public struct Entry has store, copy, drop { name: String, banked: u64, trips: u64, at_ms: u64 }

public struct House has store, copy, drop { name: String, found: String, claim: String, at_ms: u64 }

public struct Lake has key {
    id: UID,
    curves: vector<Curve>,
    boards: vector<vector<Entry>>,
    houses: vector<House>,
    runs: u64,
    banked: u64,
    used: Table<vector<u8>, bool>,
    claims: Table<String, bool>,
}

public struct RunRecorded has copy, drop { run: vector<u8>, job: u64, name: String, loads: vector<u64>, banked: u64, place: u64 }
public struct CurveMeasured has copy, drop { job: u64, coin: String, sells: vector<u64> }
public struct HouseBuilt has copy, drop { name: String, found: String, claim: String }

fun init(ctx: &mut TxContext) {
    transfer::transfer(RefereeCap { id: object::new(ctx) }, ctx.sender());
    transfer::share_object(Lake {
        id: object::new(ctx),
        curves: vector[],
        boards: vector::tabulate!(JOBS, |_| vector[]),
        houses: vector[],
        runs: 0,
        banked: 0,
        used: table::new(ctx),
        claims: table::new(ctx),
    });
}

/// Set or refresh the ice for one job. The first four calls must come in job order.
public fun set_curve(_: &RefereeCap, lake: &mut Lake, job: u64, coin: String, loads: vector<u64>, sells: vector<u64>, clock: &Clock) {
    let n = loads.length();
    assert!(n >= 2 && n <= 16 && sells.length() == n, ECurve);
    assert!(loads[0] == 0 && sells[0] == 0 && loads[n - 1] == MAX_LOAD, ECurve);
    let mut i = 1;
    while (i < n) {
        // Bigger loads never return less in total, and nobody gets back more than they put in.
        assert!(loads[i] > loads[i - 1] && sells[i] >= sells[i - 1] && sells[i] <= loads[i] * 10, ECurve);
        i = i + 1;
    };
    let c = Curve { coin, loads, sells, measured_ms: clock.timestamp_ms() };
    if (job == lake.curves.length() && job < JOBS) lake.curves.push_back(c)
    else { assert!(job < lake.curves.length(), EJob); *&mut lake.curves[job] = c };
    event::emit(CurveMeasured { job, coin, sells });
}

/// Whole SUI that come back for `load`, read off the curve and rounded to the nearest one.
public fun sell(lake: &Lake, job: u64, load: u64): u64 {
    assert!(job < lake.curves.length(), EJob);
    assert!(load > 0 && load <= MAX_LOAD, ELoad);
    let c = &lake.curves[job];
    let mut i = 1;
    while (load > c.loads[i]) i = i + 1;
    let (a, p) = (c.loads[i - 1], c.loads[i]);
    let (b, q) = (c.sells[i - 1], c.sells[i]);
    let w = p - a;
    (b * w + (q - b) * (load - a) + 5 * w) / (10 * w)
}

/// Record one finished run. The caller says what was hauled on each trip; the lake works out the score.
public fun record_run(_: &RefereeCap, lake: &mut Lake, run: vector<u8>, job: u64, name: String, loads: vector<u64>, clock: &Clock): u64 {
    assert!(job < JOBS, EJob);
    assert!(name.length() > 0 && name.length() <= NAME, EName);
    assert!(loads.length() > 0 && loads.length() <= MAX_TRIPS, ETrips);
    assert!(run.length() == 16 && !lake.used.contains(run), EUsed);
    lake.used.add(run, true);
    let mut banked = 0;
    loads.do_ref!(|l| banked = banked + lake.sell(job, *l));
    lake.runs = lake.runs + 1;
    lake.banked = lake.banked + banked;

    let e = Entry { name, banked, trips: loads.length(), at_ms: clock.timestamp_ms() };
    let b = &mut lake.boards[job];
    // Ties go to whoever got there first.
    let mut i = 0;
    while (i < b.length() && b[i].banked >= banked) i = i + 1;
    let place = if (i < BOARD) i + 1 else 0;
    if (place > 0) {
        b.insert(e, i);
        if (b.length() > BOARD) { b.pop_back(); };
    };
    event::emit(RunRecorded { run, job, name, loads, banked, place });
    banked
}

/// One house for each claim that led to a shipped fix.
public fun build_house(_: &RefereeCap, lake: &mut Lake, name: String, found: String, claim: String, clock: &Clock) {
    assert!(name.length() > 0 && name.length() <= NAME, EName);
    assert!(found.length() > 0 && found.length() <= 80 && claim.length() > 0 && claim.length() <= 80, EText);
    assert!(!lake.claims.contains(claim), EUsed);
    lake.claims.add(claim, true);
    lake.houses.push_back(House { name, found, claim, at_ms: clock.timestamp_ms() });
    event::emit(HouseBuilt { name, found, claim });
}

public fun runs(lake: &Lake): u64 { lake.runs }
public fun banked(lake: &Lake): u64 { lake.banked }
public fun houses(lake: &Lake): u64 { lake.houses.length() }
public fun board_size(lake: &Lake, job: u64): u64 { lake.boards[job].length() }
public fun top(lake: &Lake, job: u64, place: u64): (String, u64) { let e = &lake.boards[job][place - 1]; (e.name, e.banked) }

#[test_only]
public fun init_for_testing(ctx: &mut TxContext) { init(ctx) }
