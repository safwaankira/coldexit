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
    let clock = clock::create_for_testing(s.ctx());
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

#[test]
fun greed_costs_more_on_thin_ice() {
    let (s, cap, lake, clock) = start();
    assert_eq!(lake.sell(0, 100), 99);
    assert_eq!(lake.sell(0, 400), 393);
    assert_eq!(lake.sell(1, 400), 152);
    // Four trips of 100 beat one trip of 400.
    assert_eq!(4 * lake.sell(1, 100), 320);
    assert_eq!(lake.sell(1, 75), 63);
    stop(s, cap, lake, clock)
}

#[test]
fun lake_scores_the_run_and_sorts_the_board() {
    let (s, cap, mut lake, clock) = start();
    assert_eq!(cap.record_run(&mut lake, id(1), 0, b"Slow Yeti".to_string(), vector[50], &clock), 50);
    assert_eq!(cap.record_run(&mut lake, id(2), 0, b"Fast Yeti".to_string(), vector[100, 100], &clock), 198);
    assert_eq!(cap.record_run(&mut lake, id(3), 0, b"Late Yeti".to_string(), vector[100, 100], &clock), 198);
    let (first, banked) = lake.top(0, 1);
    assert_eq!(first, b"Fast Yeti".to_string());
    assert_eq!(banked, 198);
    let (second, _) = lake.top(0, 2);
    assert_eq!(second, b"Late Yeti".to_string());
    assert_eq!(lake.runs(), 3);
    assert_eq!(lake.banked(), 446);
    stop(s, cap, lake, clock)
}

#[test]
fun board_keeps_only_ten() {
    let (s, cap, mut lake, clock) = start();
    let mut i = 1u8;
    while (i <= 14) { cap.record_run(&mut lake, id(i), 0, b"Yeti".to_string(), vector[(i as u64) * 10], &clock); i = i + 1 };
    assert_eq!(lake.board_size(0), 10);
    let (_, best) = lake.top(0, 1);
    assert_eq!(best, lake.sell(0, 140));
    let (_, last) = lake.top(0, 10);
    assert_eq!(last, lake.sell(0, 50));
    stop(s, cap, lake, clock)
}

#[test]
fun houses_are_counted() {
    let (s, cap, mut lake, clock) = start();
    cap.build_house(&mut lake, b"Finder".to_string(), b"Sled stuck on the pier".to_string(), b"base/1#2".to_string(), &clock);
    assert_eq!(lake.houses(), 1);
    stop(s, cap, lake, clock)
}

#[test, expected_failure(abort_code = lake::EUsed)]
fun a_run_counts_once() {
    let (s, cap, mut lake, clock) = start();
    cap.record_run(&mut lake, id(1), 0, b"Yeti".to_string(), vector[50], &clock);
    cap.record_run(&mut lake, id(1), 0, b"Yeti".to_string(), vector[50], &clock);
    stop(s, cap, lake, clock)
}

#[test, expected_failure(abort_code = lake::EUsed)]
fun a_claim_gets_one_house() {
    let (s, cap, mut lake, clock) = start();
    cap.build_house(&mut lake, b"A".to_string(), b"x".to_string(), b"base/1#2".to_string(), &clock);
    cap.build_house(&mut lake, b"B".to_string(), b"y".to_string(), b"base/1#2".to_string(), &clock);
    stop(s, cap, lake, clock)
}

#[test, expected_failure(abort_code = lake::ELoad)]
fun no_impossible_loads() {
    let (s, cap, mut lake, clock) = start();
    cap.record_run(&mut lake, id(1), 0, b"Yeti".to_string(), vector[401], &clock);
    stop(s, cap, lake, clock)
}

#[test, expected_failure(abort_code = lake::ECurve)]
fun no_curve_pays_back_more_than_you_put_in() {
    let (s, cap, mut lake, clock) = start();
    cap.set_curve(&mut lake, 0, b"LOFI".to_string(), vector[0, 400], vector[0, 4001], &clock);
    stop(s, cap, lake, clock)
}
