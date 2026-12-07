
open OUnit2
open Team_project

module Test_simulator = Simulator.Make (struct
  let bots =
    [
      (module Random_bot : Bot_intf.BOT);
      (module Greedy_bot : Bot_intf.BOT);
    ]
end)

(** Compare floating-point values with a small tolerance. *)
let assert_float expected actual =
  assert_bool
    (Printf.sprintf "Expected %.6f but got %.6f" expected actual)
    (abs_float (expected -. actual) < 1e-9)

(** Collect the final scores of one player across n games. *)
let collect_scores n seed player =
  List.init n (fun i ->
      let result = Test_simulator.run_game (seed + i) in
      List.nth result.scores player)

(** Calculate the mean independently from the simulator. *)
let expected_mean scores =
  let total = List.fold_left ( + ) 0 scores in
  float_of_int total /. float_of_int (List.length scores)

(** Calculate the median independently from the simulator. *)
let expected_median scores =
  let sorted = List.sort compare scores |> Array.of_list in
  let n = Array.length sorted in
  if n mod 2 = 1 then
    float_of_int sorted.(n / 2)
  else
    (float_of_int sorted.(n / 2 - 1)
     +. float_of_int sorted.(n / 2))
    /. 2.0

(** Calculate population standard deviation independently. *)
let expected_stddev scores =
  let mean = expected_mean scores in
  let total =
    List.fold_left
      (fun acc score ->
        let difference = float_of_int score -. mean in
        acc +. (difference *. difference))
      0.0 scores
  in
  sqrt (total /. float_of_int (List.length scores))

let test_single_game_stats _ =
  let result = Test_simulator.run_many 1 42 in

  assert_equal 1 result.games_played;

  List.iter
    (fun sd -> assert_float 0.0 sd)
    result.stddev_scores;

  List.iter2 assert_float
    result.average_scores
    result.median_scores

let test_median_odd _ =
  let n = 5 in
  let seed = 42 in
  let result = Test_simulator.run_many n seed in

  for player = 0 to 1 do
    let scores = collect_scores n seed player in
    let expected = expected_median scores in
    let actual = List.nth result.median_scores player in
    assert_float expected actual
  done

let test_median_even _ =
  let n = 6 in
  let seed = 42 in
  let result = Test_simulator.run_many n seed in

  for player = 0 to 1 do
    let scores = collect_scores n seed player in
    let expected = expected_median scores in
    let actual = List.nth result.median_scores player in
    assert_float expected actual
  done

let test_standard_deviation _ =
  let n = 10 in
  let seed = 42 in
  let result = Test_simulator.run_many n seed in

  for player = 0 to 1 do
    let scores = collect_scores n seed player in
    let expected = expected_stddev scores in
    let actual = List.nth result.stddev_scores player in
    assert_float expected actual
  done

let test_reproducibility _ =
  let first = Test_simulator.run_many 10 42 in
  let second = Test_simulator.run_many 10 42 in
  assert_equal first second

let test_bonus_rate_bounds _ =
  let result = Test_simulator.run_many 20 42 in
  List.iter
    (fun rate ->
      assert_bool "Upper bonus rate must be between 0 and 1"
        (rate >= 0.0 && rate <= 1.0))
    result.upper_bonus_rates

let test_yahtzee_rate_bounds _ =
  let result = Test_simulator.run_many 20 42 in
  List.iter
    (fun rate ->
      assert_bool "Yahtzee rate must be between 0 and 1"
        (rate >= 0.0 && rate <= 1.0))
    result.yahtzee_rates
let suite =
  "Simulator Statistics Tests"
  >::: [
         "single_game_stats" >:: test_single_game_stats;
         "median_odd" >:: test_median_odd;
         "median_even" >:: test_median_even;
         "standard_deviation" >:: test_standard_deviation;
         "reproducibility" >:: test_reproducibility;
         "bonus_rate_bounds" >:: test_bonus_rate_bounds;
         "yahtzee_rate_bounds" >:: test_yahtzee_rate_bounds;
       ]

let () = run_test_tt_main suite
