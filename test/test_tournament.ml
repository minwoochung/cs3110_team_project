
open OUnit2
open Team_project

(** Two baseline bots used throughout the tests. *)
let participants : Tournament.participant list =
  [
    ("Random", (module Random_bot : Bot_intf.BOT));
    ("Greedy", (module Greedy_bot : Bot_intf.BOT));
  ]

(** Compare floating-point values with a tolerance. *)
let assert_float expected actual =
  assert_bool
    (Printf.sprintf
       "Expected %.10f but got %.10f"
       expected actual)
    (abs_float (expected -. actual) < 1e-9)

(** Check that an Invalid_argument exception is raised. *)
let assert_invalid_argument f =
  try
    ignore (f ());
    assert_failure "Expected Invalid_argument"
  with
  | Invalid_argument _ -> ()

(** Test the number of completed games. *)
let test_games_played _ =
  let result =
    Tournament.run ~games:10 ~seed:42 participants
  in
  assert_equal 10 result.games_played;
  assert_equal 42 result.seed

(** Test that participant names and order are preserved. *)
let test_participants _ =
  let result =
    Tournament.run ~games:5 ~seed:42 participants
  in
  let names =
    List.map
      (fun (bot : Tournament.bot_statistics) -> bot.name)
      result.bots
  in
  assert_equal [ "Random"; "Greedy" ] names

(** Test that each player has valid score statistics. *)
let test_score_statistics _ =
  let result =
    Tournament.run ~games:10 ~seed:42 participants
  in
  List.iter
    (fun (bot : Tournament.bot_statistics) ->
      assert_bool "Negative average score"
        (bot.average_score >= 0.0);

      assert_bool "Negative median score"
        (bot.median_score >= 0.0);

      assert_bool "Negative standard deviation"
        (bot.stddev_score >= 0.0))
    result.bots

(** Test that all reported rates are between 0 and 1. *)
let test_rate_bounds _ =
  let result =
    Tournament.run ~games:20 ~seed:42 participants
  in
  List.iter
    (fun (bot : Tournament.bot_statistics) ->
      let valid rate = rate >= 0.0 && rate <= 1.0 in

      assert_bool "Invalid upper bonus rate"
        (valid bot.upper_bonus_rate);

      assert_bool "Invalid Yahtzee rate"
        (valid bot.yahtzee_rate);

      assert_bool "Invalid win rate"
        (valid bot.win_rate))
    result.bots

(** Test that win rate equals wins divided by games played. *)
let test_win_rate _ =
  let games = 20 in
  let result =
    Tournament.run ~games ~seed:42 participants
  in
  List.iter
    (fun (bot : Tournament.bot_statistics) ->
      let expected =
        float_of_int bot.wins /. float_of_int games
      in
      assert_float expected bot.win_rate)
    result.bots

(** Every completed game has either one winner or a tie. *)
let test_total_outcomes _ =
  let games = 20 in
  let result =
    Tournament.run ~games ~seed:42 participants
  in
  let total_wins =
    List.fold_left
      (fun total (bot : Tournament.bot_statistics) ->
        total + bot.wins)
      0 result.bots
  in
  assert_equal games (total_wins + result.ties)

(** Test that identical seeds reproduce all statistics. *)
let test_reproducibility _ =
  let first =
    Tournament.run ~games:10 ~seed:42 participants
  in
  let second =
    Tournament.run ~games:10 ~seed:42 participants
  in
  assert_equal first second

(** Test consistency with the original Simulator module. *)
let test_simulator_consistency _ =
  let games = 10 in
  let seed = 42 in

  let module Simulation = Simulator.Make (struct
    let bots =
      [
        (module Random_bot : Bot_intf.BOT);
        (module Greedy_bot : Bot_intf.BOT);
      ]
  end) in

  let summary = Simulation.run_many games seed in
  let tournament =
    Tournament.run ~games ~seed participants
  in

  List.iteri
    (fun index (bot : Tournament.bot_statistics) ->
      assert_float
        (List.nth summary.average_scores index)
        bot.average_score;

      assert_float
        (List.nth summary.median_scores index)
        bot.median_score;

      assert_float
        (List.nth summary.stddev_scores index)
        bot.stddev_score;

      assert_float
        (List.nth summary.upper_bonus_rates index)
        bot.upper_bonus_rate;

      assert_float
        (List.nth summary.yahtzee_rates index)
        bot.yahtzee_rate;

      assert_equal
        (List.nth summary.wins index)
        bot.wins)
    tournament.bots;

  assert_equal summary.ties tournament.ties

(** Test rejection of zero and negative game counts. *)
let test_invalid_game_count _ =
  assert_invalid_argument (fun () ->
    Tournament.run ~games:0 ~seed:42 participants);

  assert_invalid_argument (fun () ->
    Tournament.run ~games:(-1) ~seed:42 participants)

(** Test rejection of an empty participant list. *)
let test_empty_participants _ =
  assert_invalid_argument (fun () ->
    Tournament.run ~games:10 ~seed:42 [])

(** Test rejection of duplicate participant names. *)
let test_duplicate_names _ =
  let duplicated : Tournament.participant list =
    [
      ("Random", (module Random_bot : Bot_intf.BOT));
      ("random", (module Greedy_bot : Bot_intf.BOT));
    ]
  in
  assert_invalid_argument (fun () ->
    Tournament.run ~games:10 ~seed:42 duplicated)

(** Test rejection of empty participant names. *)
let test_empty_names _ =
  let invalid : Tournament.participant list =
    [ ("  ", (module Random_bot : Bot_intf.BOT)) ]
  in
  assert_invalid_argument (fun () ->
    Tournament.run ~games:10 ~seed:42 invalid)

let suite =
  "Tournament Tests"
  >::: [
         "games_played" >:: test_games_played;
         "participants" >:: test_participants;
         "score_statistics" >:: test_score_statistics;
         "rate_bounds" >:: test_rate_bounds;
         "win_rate" >:: test_win_rate;
         "total_outcomes" >:: test_total_outcomes;
         "reproducibility" >:: test_reproducibility;
         "simulator_consistency" >:: test_simulator_consistency;
         "invalid_game_count" >:: test_invalid_game_count;
         "empty_participants" >:: test_empty_participants;
         "duplicate_names" >:: test_duplicate_names;
         "empty_names" >:: test_empty_names;
       ]

let () = run_test_tt_main suite
