/// Cold Exit on Sui. The lake keeps three things:
///  1. how strong the ice is for each coin (what that coin really sells back for),
///  2. a top ten for each job. The browser sends the route it rode. The contract rides it again and works out the score,
///  3. the houses people earned by improving the game. Deliveries light their windows.
///
/// Ideas from poidh claims on base/1645: route replay (Frost Proof), scoring on the ice you rode (FREEDAY),
/// a new season when the ice changes (Ice Season), windows (Wick),
/// a cap on the haul (Geldagent), limits on speed, time and distance (Bank Camper, Spawn Camp), houses you can own (Swift Bot Labs).
module cold_exit::lake;

use std::string::String;
use sui::clock::Clock;
use sui::event;
use sui::package;
use sui::table::{Self, Table};

const JOBS: u64 = 4;
const BOARD: u64 = 10;
const MAX_LOAD: u64 = 400;

// The lake in tenths of a metre, shifted by 4096 so nothing is negative.
const BANK_X: u64 = 4096;
const BANK_Z: u64 = 3370;
const BANK_R: u64 = 98;
const START_X: u64 = 4126;
const START_Z: u64 = 3500;
const START_R: u64 = 30;
/// Four samples a second. The fastest of 900 bot runs covered 7.9 metres in one.
const MAX_STEP: u64 = 90;
const MIN_SAMPLES: u64 = 290;
const MAX_SAMPLES: u64 = 400;
/// The game adds a sample at every pickup, and the biggest bag is 50 SUI.
const MAX_PICKUP: u64 = 2;
/// No bag can be picked up this close to the bank.
const PICK_R: u64 = 110;
/// The most one run can deliver, in SUI. The best of 900 bot runs hauled 900.
const MAX_HAUL: u64 = 1500;
/// Timed samples in one 75 second storm, with a little room for respawns.
const MAX_TICKS: u64 = 320;
/// Tenths of a metre that must be ridden for every 25 SUI picked up, checked at each pickup, with a head start.
/// Standing still never pays, wherever you stand. The tightest of 900 honest bot runs needed 71 metres of head start.
const RIDE_PER_BAG: u64 = 160;
const HEAD_START: u64 = 1000;
const WINDOW: u64 = 75;
const NAME: u64 = 24;

const ECurve: u64 = 0;
const EJob: u64 = 1;
const EUsed: u64 = 2;
const ERoute: u64 = 3;
const ELoad: u64 = 4;
const EName: u64 = 5;
const EText: u64 = 6;
const EIce: u64 = 7;

/// Held by the game server. It can report runs, refresh curves and add houses.
/// It cannot choose a score, edit a past score or hold anyone's coins.
public struct RefereeCap has key, store { id: UID }

/// `loads` are SUI on the sled. `sells` are tenths of a SUI that come back for that load.
public struct Curve has store, copy, drop { coin: String, loads: vector<u64>, sells: vector<u64>, measured_ms: u64 }

/// `run` finds the RunRecorded event with the full route. `ice_ms` says which ice it was scored on.
public struct Entry has store, copy, drop { name: String, banked: u64, trips: u64, at_ms: u64, run: vector<u8>, ice_ms: u64 }

/// Best run of a finished season.
public struct Champion has store, copy, drop { coin: String, name: String, banked: u64, ice_ms: u64, ended_ms: u64 }

public struct House has store, copy, drop { name: String, found: String, claim: String, at_ms: u64, windows: vector<bool>, deed: bool }

/// The finder's own copy of their house. Theirs to keep, show or give away.
public struct Deed has key, store { id: UID, house: u64, name: String, found: String, claim: String }

public struct Lake has key {
    id: UID,
    curves: vector<Curve>,
    /// The ice before the current one, for runs that were on the lake when it changed.
    before: vector<Curve>,
    champions: vector<Champion>,
    boards: vector<vector<Entry>>,
    houses: vector<House>,
    runs: u64,
    banked: u64,
    used: Table<vector<u8>, bool>,
    claims: Table<String, bool>,
}

public struct RunRecorded has copy, drop { run: vector<u8>, job: u64, name: String, loads: vector<u64>, banked: u64, place: u64, ice_ms: u64, route: vector<u8> }
public struct CurveMeasured has copy, drop { job: u64, coin: String, sells: vector<u64> }
public struct SeasonEnded has copy, drop { job: u64, coin: String, ice_ms: u64, board: vector<Entry> }
public struct WindowLit has copy, drop { house: u64, name: String, job: u64, by: String }
public struct HouseBuilt has copy, drop { name: String, found: String, claim: String }

public struct LAKE has drop {}

fun init(otw: LAKE, ctx: &mut TxContext) {
    // Lets us set how a Deed looks in wallets.
    package::claim_and_keep(otw, ctx);
    transfer::transfer(RefereeCap { id: object::new(ctx) }, ctx.sender());
    transfer::share_object(Lake {
        id: object::new(ctx),
        curves: vector[],
        before: vector[],
        champions: vector[],
        boards: vector::tabulate!(JOBS, |_| vector[]),
        houses: vector[],
        runs: 0,
        banked: 0,
        used: table::new(ctx),
        claims: table::new(ctx),
    });
}

/// Set or refresh the ice for one job. The first four calls must come in job order.
/// New ice starts a new season: the old board goes out as an event and its best run is kept.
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
    if (job == lake.curves.length() && job < JOBS) {
        lake.curves.push_back(c);
        lake.before.push_back(c);
    } else {
        assert!(job < lake.curves.length(), EJob);
        let old = lake.curves[job];
        let board = lake.boards[job];
        if (board.length() > 0) {
            let e = board[0];
            lake.champions.push_back(Champion { coin: old.coin, name: e.name, banked: e.banked, ice_ms: old.measured_ms, ended_ms: clock.timestamp_ms() });
            if (lake.champions.length() > 40) { lake.champions.remove(0); };
        };
        event::emit(SeasonEnded { job, coin: old.coin, ice_ms: old.measured_ms, board });
        *&mut lake.boards[job] = vector[];
        *&mut lake.before[job] = old;
        *&mut lake.curves[job] = c;
    };
    event::emit(CurveMeasured { job, coin, sells });
}

/// Whole SUI that come back for `load` on the current ice.
public fun sell(lake: &Lake, job: u64, load: u64): u64 {
    assert!(job < lake.curves.length(), EJob);
    read(&lake.curves[job], load)
}

/// Read a load off the curve, rounded to the nearest whole SUI.
fun read(c: &Curve, load: u64): u64 {
    assert!(load > 0 && load <= MAX_LOAD, ELoad);
    let mut i = 1;
    while (load > c.loads[i]) i = i + 1;
    let (a, p) = (c.loads[i - 1], c.loads[i]);
    let (b, q) = (c.sells[i - 1], c.sells[i]);
    let w = p - a;
    (b * w + (q - b) * (load - a) + 5 * w) / (10 * w)
}

fun near(x: u64, z: u64, a: u64, b: u64, r: u64): bool {
    let dx = if (x > a) x - a else a - x;
    let dz = if (z > b) z - b else b - z;
    dx * dx + dz * dz <= r * r
}

/// Ride a route again and return what was delivered on each trip.
/// Five bytes a sample: x (2), z (2), cargo in units of 25 SUI (1). The top bit of the cargo byte marks a delivery.
/// A route must start at the pier, never move faster than a sled can, never pick up more than fits between two samples,
/// and deliver only inside the bank ring. After a sinking the sled may appear at the pier again, empty.
public fun ride(route: &vector<u8>): vector<u64> {
    let len = route.length();
    let n = len / 5;
    assert!(len % 5 == 0 && n >= MIN_SAMPLES && n <= MAX_SAMPLES, ERoute);
    let mut loads = vector[];
    let (mut x, mut z, mut load) = (START_X, START_Z, 0u64);
    let mut haul = 0;
    let mut ticks = 0;
    let mut ridden = 0;
    let mut picked = 0;
    let mut i = 0;
    while (i < len) {
        let nx = (route[i] as u64) * 256 + (route[i + 1] as u64);
        let nz = (route[i + 2] as u64) * 256 + (route[i + 3] as u64);
        let b = route[i + 4] as u64;
        let delivery = b >= 128;
        let cargo = b % 128;
        assert!(cargo <= MAX_LOAD / 25, ELoad);
        // Cargo only grows bag by bag, out on the lake, and never on the sample that delivers it.
        assert!(cargo <= load || (!delivery && cargo <= load + MAX_PICKUP && !near(nx, nz, BANK_X, BANK_Z, PICK_R)), ELoad);
        let at_start = near(nx, nz, START_X, START_Z, START_R);
        assert!(if (i == 0) at_start else near(nx, nz, x, z, MAX_STEP) || (at_start && cargo == 0), ERoute);
        if (!at_start) {
            let dx = if (nx > x) nx - x else x - nx;
            let dz = if (nz > z) nz - z else z - nz;
            ridden = ridden + if (dx > dz) dx else dz;
        };
        if (cargo > load) {
            picked = picked + cargo - load;
            assert!(picked * RIDE_PER_BAG <= ridden + HEAD_START, ERoute);
        } else if (!delivery) ticks = ticks + 1;
        if (delivery) {
            assert!(cargo > 0 && near(nx, nz, BANK_X, BANK_Z, BANK_R), ERoute);
            loads.push_back(cargo * 25);
            haul = haul + cargo * 25;
            load = 0;
        } else load = cargo;
        x = nx;
        z = nz;
        i = i + 5;
    };
    assert!(haul <= MAX_HAUL, ELoad);
    assert!(ticks <= MAX_TICKS, ERoute);
    loads
}

/// Record one finished run on the ice it was ridden on. The score comes from the route, not from the caller.
public fun record_run(_: &RefereeCap, lake: &mut Lake, run: vector<u8>, job: u64, name: String, ice_ms: u64, route: vector<u8>, clock: &Clock): u64 {
    assert!(job < lake.curves.length(), EJob);
    assert!(name.length() > 0 && name.length() <= NAME, EName);
    assert!(run.length() == 16 && !lake.used.contains(run), EUsed);
    lake.used.add(run, true);
    let current = lake.curves[job].measured_ms == ice_ms;
    let ice = if (current) lake.curves[job] else lake.before[job];
    assert!(ice.measured_ms == ice_ms, EIce);
    let loads = ride(&route);
    assert!(loads.length() > 0, ERoute);
    let mut banked = 0;
    loads.do_ref!(|l| banked = banked + read(&ice, *l));
    lake.runs = lake.runs + 1;
    lake.banked = lake.banked + banked;

    // Runs from the season that just ended still count, but only for the record.
    let mut place = 0;
    if (current) {
        let e = Entry { name, banked, trips: loads.length(), at_ms: clock.timestamp_ms(), run, ice_ms };
        let b = &mut lake.boards[job];
        // Ties go to whoever got there first.
        let mut i = 0;
        while (i < b.length() && b[i].banked >= banked) i = i + 1;
        if (i < BOARD) {
            place = i + 1;
            b.insert(e, i);
            if (b.length() > BOARD) { b.pop_back(); };
        };
    };
    if (loads.contains(&WINDOW)) light(lake, job, name);
    event::emit(RunRecorded { run, job, name, loads, banked, place, ice_ms, route });
    banked
}

/// A trip of exactly 75 SUI lights this job's window in the first house that is still dark there.
fun light(lake: &mut Lake, job: u64, by: String) {
    let n = lake.houses.length();
    let mut i = 0;
    while (i < n) {
        let h = &mut lake.houses[i];
        if (!h.windows[job]) {
            *&mut h.windows[job] = true;
            event::emit(WindowLit { house: i, name: h.name, job, by });
            return
        };
        i = i + 1;
    };
}

/// One house for each claim that led to a shipped fix.
public fun build_house(_: &RefereeCap, lake: &mut Lake, name: String, found: String, claim: String, clock: &Clock) {
    assert!(name.length() > 0 && name.length() <= NAME, EName);
    assert!(found.length() > 0 && found.length() <= 80 && claim.length() > 0 && claim.length() <= 80, EText);
    assert!(!lake.claims.contains(claim), EUsed);
    lake.claims.add(claim, true);
    lake.houses.push_back(House { name, found, claim, at_ms: clock.timestamp_ms(), windows: vector[false, false, false, false], deed: false });
    event::emit(HouseBuilt { name, found, claim });
}

/// Hand a house to its finder, once, when they give a Sui address.
public fun give_deed(_: &RefereeCap, lake: &mut Lake, house: u64, to: address, ctx: &mut TxContext) {
    let h = &mut lake.houses[house];
    assert!(!h.deed, EUsed);
    h.deed = true;
    transfer::public_transfer(Deed { id: object::new(ctx), house, name: h.name, found: h.found, claim: h.claim }, to);
}

public fun runs(lake: &Lake): u64 { lake.runs }
public fun banked(lake: &Lake): u64 { lake.banked }
public fun houses(lake: &Lake): u64 { lake.houses.length() }
public fun champions(lake: &Lake): u64 { lake.champions.length() }
public fun window(lake: &Lake, house: u64, job: u64): bool { lake.houses[house].windows[job] }
public fun board_size(lake: &Lake, job: u64): u64 { lake.boards[job].length() }
public fun top(lake: &Lake, job: u64, place: u64): (String, u64) { let e = &lake.boards[job][place - 1]; (e.name, e.banked) }

#[test_only]
public fun init_for_testing(ctx: &mut TxContext) { init(LAKE {}, ctx) }
