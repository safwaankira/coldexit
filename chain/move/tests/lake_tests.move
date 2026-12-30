#[test_only]
module cold_exit::lake_tests;

use cold_exit::lake::{Self, Lake, RefereeCap};
use std::unit_test::assert_eq;
use sui::clock::{Self, Clock};
use sui::test_scenario::{Self as ts, Scenario};

const REF: address = @0xA;
const L: vector<u64> = vector[0, 10, 25, 50, 100, 150, 200, 300, 400];
const LOFI: vector<u64> = vector[0, 100, 249, 497, 992, 1486, 1978, 2958, 3933];
const VICTORY: vector<u64> = vector[0, 97, 235, 446, 804, 1097, 1275, 1443, 1522];

fun start(): (Scenario, RefereeCap, Lake, Clock) {
    let mut s = ts::begin(REF);
    lake::init_for_testing(s.ctx());
    s.next_tx(REF);
    let cap = s.take_from_sender<RefereeCap>();
    let mut lake = s.take_shared<Lake>();
    let mut clock = clock::create_for_testing(s.ctx());
    clock.set_for_testing(1000);
    cap.set_curve(&mut lake, 0, b"LOFI".to_string(), L, LOFI, &clock);
    cap.set_curve(&mut lake, 1, b"VICTORY".to_string(), L, VICTORY, &clock);
    (s, cap, lake, clock)
}
fun stop(s: Scenario, cap: RefereeCap, lake: Lake, clock: Clock) {
    s.return_to_sender(cap);
    ts::return_shared(lake);
    clock.destroy_for_testing();
    s.end();
}
fun id(n: u8): vector<u8> { vector::tabulate!(16, |i| if (i == 0) n else 0) }

fun put(r: &mut vector<u8>, x: u64, z: u64, b: u64) {
    r.push_back((x / 256) as u8); r.push_back((x % 256) as u8);
    r.push_back((z / 256) as u8); r.push_back((z % 256) as u8);
    r.push_back(b as u8);
}
/// Start at the pier, then deliver each load in the ring, picking up 100 SUI at most per sample.
fun route(loads: vector<u64>): vector<u8> {
    let mut r = vector[];
    put(&mut r, 4126, 3500, 0);
    loads.do!(|l| {
        let mut c = 0;
        // Out past the bank ring for the bags, 2 at a time, and back in to deliver.
        while (c < l / 25) { c = if (c + 2 < l / 25) c + 2 else l / 25; put(&mut r, 4070, 3482, c); let mut k = 0; while (k < 4) { put(&mut r, 4070, if (k % 2 == 0) 3562 else 3482, c); k = k + 1 } };
        put(&mut r, 4100, 3400, l / 25 + 128);
    });
    // Then ride back and forth until the storm, so the distance is real.
    let mut far = false;
    while (r.length() < 300 * 5) { far = !far; put(&mut r, 4100, if (far) 3320 else 3390, 0) };
    r
}

#[test]
fun the_route_decides_the_score() {
    let (s, cap, mut lake, clock) = start();
    assert_eq!(lake::ride(&route(vector[100, 250, 75])), vector[100, 250, 75]);
    assert_eq!(cap.record_run(&mut lake, id(1), 0, b"Slow Yeti".to_string(), 1000, route(vector[50]), &clock), 50);
    assert_eq!(cap.record_run(&mut lake, id(2), 0, b"Fast Yeti".to_string(), 1000, route(vector[100, 100]), &clock), 198);
    assert_eq!(cap.record_run(&mut lake, id(3), 0, b"Late Yeti".to_string(), 1000, route(vector[100, 100]), &clock), 198);
    let (first, banked) = lake.top(0, 1);
    assert_eq!(first, b"Fast Yeti".to_string());
    assert_eq!(banked, 198);
    let (second, _) = lake.top(0, 2);
    assert_eq!(second, b"Late Yeti".to_string());
    assert_eq!(lake.runs(), 3);
    // Four trips of 100 beat one trip of 400 on thin ice.
    assert!(4 * lake.sell(1, 100) > lake.sell(1, 400));
    stop(s, cap, lake, clock)
}

#[test]
fun new_ice_starts_a_season_and_late_runs_keep_their_ice() {
    let (s, cap, mut lake, mut clock) = start();
    cap.record_run(&mut lake, id(1), 1, b"Old Champ".to_string(), 1000, route(vector[100]), &clock);
    clock.set_for_testing(9000);
    cap.set_curve(&mut lake, 1, b"VICTORY".to_string(), L, LOFI, &clock);
    assert_eq!(lake.board_size(1), 0);
    assert_eq!(lake.champions(), 1);
    // Ridden before the change: scored on the old ice (80, not 99) and kept off the new board.
    assert_eq!(cap.record_run(&mut lake, id(2), 1, b"Late".to_string(), 1000, route(vector[100]), &clock), 80);
    assert_eq!(lake.board_size(1), 0);
    assert_eq!(cap.record_run(&mut lake, id(3), 1, b"New".to_string(), 9000, route(vector[100]), &clock), 99);
    assert_eq!(lake.board_size(1), 1);
    stop(s, cap, lake, clock)
}

#[test]
fun exactly_75_lights_one_window() {
    let (s, cap, mut lake, clock) = start();
    cap.build_house(&mut lake, b"Wick".to_string(), b"Windows".to_string(), b"base/1#1".to_string(), &clock);
    cap.build_house(&mut lake, b"Next".to_string(), b"Door".to_string(), b"base/1#2".to_string(), &clock);
    cap.record_run(&mut lake, id(1), 0, b"A".to_string(), 1000, route(vector[100]), &clock);
    assert!(!lake.window(0, 0));
    cap.record_run(&mut lake, id(2), 0, b"A".to_string(), 1000, route(vector[75, 75]), &clock);
    assert!(lake.window(0, 0) && !lake.window(0, 1) && !lake.window(1, 0));
    cap.record_run(&mut lake, id(3), 0, b"A".to_string(), 1000, route(vector[75]), &clock);
    assert!(lake.window(1, 0));
    stop(s, cap, lake, clock)
}

#[test]
fun board_keeps_only_ten() {
    let (s, cap, mut lake, clock) = start();
    let mut i = 1u8;
    while (i <= 14) { cap.record_run(&mut lake, id(i), 0, b"Yeti".to_string(), 1000, route(vector[(i as u64) * 25]), &clock); i = i + 1 };
    assert_eq!(lake.board_size(0), 10);
    let (_, last) = lake.top(0, 10);
    assert_eq!(last, lake.sell(0, 125));
    stop(s, cap, lake, clock)
}

#[test, expected_failure(abort_code = lake::EUsed)]
fun a_run_counts_once() {
    let (s, cap, mut lake, clock) = start();
    cap.record_run(&mut lake, id(1), 0, b"Yeti".to_string(), 1000, route(vector[50]), &clock);
    cap.record_run(&mut lake, id(1), 0, b"Yeti".to_string(), 1000, route(vector[50]), &clock);
    stop(s, cap, lake, clock)
}

#[test, expected_failure(abort_code = lake::EUsed)]
fun a_claim_gets_one_house() {
    let (s, cap, mut lake, clock) = start();
    cap.build_house(&mut lake, b"A".to_string(), b"x".to_string(), b"base/1#2".to_string(), &clock);
    cap.build_house(&mut lake, b"B".to_string(), b"y".to_string(), b"base/1#2".to_string(), &clock);
    stop(s, cap, lake, clock)
}

#[test, expected_failure(abort_code = lake::EIce)]
fun no_choosing_your_ice() {
    let (s, cap, mut lake, clock) = start();
    cap.record_run(&mut lake, id(1), 0, b"Yeti".to_string(), 999, route(vector[50]), &clock);
    stop(s, cap, lake, clock)
}

#[test, expected_failure(abort_code = lake::ERoute)]
fun no_teleporting() {
    let mut r = vector[];
    put(&mut r, 4126, 3500, 0);
    while (r.length() < 300 * 5) put(&mut r, 5200, 4200, 1);
    lake::ride(&r);
}

#[test, expected_failure(abort_code = lake::ERoute)]
fun no_delivery_outside_the_ring() {
    let mut r = vector[];
    put(&mut r, 4126, 3500, 0);
    put(&mut r, 4126, 3510, 2);
    put(&mut r, 4126, 3510, 2 + 128);
    while (r.length() < 300 * 5) put(&mut r, 4126, 3510, 0);
    lake::ride(&r);
}

#[test, expected_failure(abort_code = lake::ELoad)]
fun no_cargo_from_nowhere() {
    let mut r = vector[];
    put(&mut r, 4126, 3500, 0);
    put(&mut r, 4100, 3420, 16);
    while (r.length() < 300 * 5) put(&mut r, 4100, 3380, 0);
    lake::ride(&r);
}

#[test, expected_failure(abort_code = lake::ERoute)]
fun no_short_routes() {
    let mut r = vector[];
    put(&mut r, 4126, 3500, 0);
    lake::ride(&r);
}

#[test, expected_failure(abort_code = lake::ECurve)]
fun no_curve_pays_back_more_than_you_put_in() {
    let (s, cap, mut lake, clock) = start();
    cap.set_curve(&mut lake, 0, b"LOFI".to_string(), vector[0, 400], vector[0, 4001], &clock);
    stop(s, cap, lake, clock)
}

#[test, expected_failure(abort_code = lake::ELoad)]
fun no_bags_inside_the_bank() {
    let mut r = vector[];
    put(&mut r, 4126, 3500, 0);
    while (r.length() < 300 * 5) put(&mut r, 4110, 3450, 2 + 128);
    lake::ride(&r);
}

#[test, expected_failure(abort_code = lake::ELoad)]
fun no_endless_haul() {
    lake::ride(&route(vector[400, 400, 400, 400]));
}

#[test]
fun a_house_can_be_owned_once() {
    let (mut s, cap, mut lake, clock) = start();
    cap.build_house(&mut lake, b"A".to_string(), b"x".to_string(), b"base/1#2".to_string(), &clock);
    cap.give_deed(&mut lake, 0, @0xB, s.ctx());
    s.next_tx(@0xB);
    let d = s.take_from_sender<lake::Deed>();
    s.return_to_sender(d);
    s.next_tx(REF);
    stop(s, cap, lake, clock)
}

#[test, expected_failure(abort_code = lake::EUsed)]
fun no_second_deed() {
    let (mut s, cap, mut lake, clock) = start();
    cap.build_house(&mut lake, b"A".to_string(), b"x".to_string(), b"base/1#2".to_string(), &clock);
    cap.give_deed(&mut lake, 0, @0xB, s.ctx());
    cap.give_deed(&mut lake, 0, @0xB, s.ctx());
    stop(s, cap, lake, clock)
}

/// The trick from claim 11682, moved to just outside the bank.
#[test, expected_failure(abort_code = lake::ERoute)]
fun no_hopping_at_the_edge() {
    let mut r = vector[];
    put(&mut r, 4126, 3500, 0);
    let mut i = 0;
    while (i < 15) { put(&mut r, 4096, 3482, 2); put(&mut r, 4096, 3482, 4); put(&mut r, 4096, 3466, 4 + 128); i = i + 1 };
    while (r.length() < 300 * 5) put(&mut r, 4096, 3466, 0);
    lake::ride(&r);
}

#[test, expected_failure(abort_code = lake::ERoute)]
fun no_extra_time() {
    let mut r = route(vector[50]);
    while (r.length() < 330 * 5) put(&mut r, 4100, 3355, 0);
    lake::ride(&r);
}

/// Claim 11685: load up at the pier without moving, step to the bank, repeat, then ride circles to look busy.
#[test, expected_failure(abort_code = lake::ERoute)]
fun no_camping_at_the_start() {
    let mut r = vector[];
    put(&mut r, 4126, 3500, 0);
    let mut i = 0;
    while (i < 4) {
        let mut c = 2;
        while (c <= 14) { put(&mut r, 4126, 3500, c); c = c + 2 };
        put(&mut r, 4110, 3440, 14); put(&mut r, 4100, 3380, 14 + 128); put(&mut r, 4110, 3440, 0);
        i = i + 1;
    };
    let mut far = false;
    while (r.length() < 300 * 5) { far = !far; put(&mut r, 4100, if (far) 3360 else 3440, 0) };
    lake::ride(&r);
}
