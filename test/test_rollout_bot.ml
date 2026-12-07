open OUnit2
open Team_project

let rng () = Random.State.make [| 42 |]

let obs ?(card = Scorecard.create ()) rolls_remaining values :
    Bot_intf.observation =
  {
    dice = Dice.of_list values;
    scorecard = card;
    rolls_remaining;
    legal_categories = Scorecard.available_categories card;
  }

module Small = Rollout_bot.Make (struct
  let samples = 10
end)

module Huge = Rollout_bot.Make (struct
  let samples = 20000
end)

let three_sixes = [ true; true; true; false; false ]

let estimate_tests =
  [
    ( "one roll left: estimate approaches the exact expectimax value"
    >:: fun _ ->
      (* With one roll left, a sample has no further rerolls, so its average
         converges to the exact value from the bonus-aware Expectimax bot,
         which uses the same evaluation. 20,000 samples gives a standard
         error well under 0.5. *)
      let o = obs 1 [ 6; 6; 6; 1; 2 ] in
      let exact = Expectimax_bot.Bonus_aware.keep_value o three_sixes in
      let est = Huge.estimate (rng ()) o three_sixes in
      assert_bool
        (Printf.sprintf "estimate %.3f vs exact %.3f" est exact)
        (Float.abs (est -. exact) < 0.5) );
    ( "keeping everything with one roll left is exact" >:: fun _ ->
      let o = obs 1 [ 2; 2; 3; 3; 3 ] in
      let all = [ true; true; true; true; true ] in
      assert_equal ~cmp:(fun a b -> Float.abs (a -. b) < 1e-9)
        ~printer:string_of_float
        (Expectimax_bot.Bonus_aware.keep_value o all)
        (Small.estimate (rng ()) o all) );
    ( "same seed gives the same keep" >:: fun _ ->
      let o = obs 2 [ 3; 1; 4; 1; 5 ] in
      assert_equal (Small.choose_keep (rng ()) o) (Small.choose_keep (rng ()) o)
    );
    ( "a Yahtzee with Yahtzee open is kept and scored" >:: fun _ ->
      let o = obs 2 [ 5; 5; 5; 5; 5 ] in
      assert_equal [ true; true; true; true; true ] (Small.choose_keep (rng ()) o);
      assert_equal Categories.Yahtzee
        (Small.choose_category (rng ()) { o with rolls_remaining = 0 }) );
    ( "empty legal list raises" >:: fun _ ->
      let o = { (obs 1 [ 1; 2; 3; 4; 5 ]) with legal_categories = [] } in
      assert_raises (Invalid_argument "Rollout_bot: no legal categories")
        (fun () -> Small.choose_keep (rng ()) o) );
    ( "estimate with no rolls left raises" >:: fun _ ->
      assert_raises
        (Invalid_argument "Rollout_bot.estimate: no rolls remaining")
        (fun () ->
          Small.estimate (rng ()) (obs 0 [ 1; 2; 3; 4; 5 ])
            [ true; true; true; true; true ]) );
  ]

module Rollout_vs_greedy = Simulator.Make (struct
  let bots =
    [ (module Small : Bot_intf.BOT); (module Greedy_bot : Bot_intf.BOT) ]
end)

let avg r i = List.nth r.Simulator.average_scores i

let game_tests =
  [
    ( "plays complete reproducible games" >:: fun _ ->
      assert_equal (Rollout_vs_greedy.run_game 3) (Rollout_vs_greedy.run_game 3)
    );
    ( "beats the greedy bot on average" >:: fun _ ->
      let r = Rollout_vs_greedy.run_many 100 1 in
      Printf.printf "\nRollout(10) avg %.1f vs Greedy avg %.1f over 100 games\n"
        (avg r 0) (avg r 1);
      assert_bool "rollout > greedy" (avg r 0 > avg r 1) );
  ]

let suite =
  "Rollout bot tests"
  >::: [ "estimates and decisions" >::: estimate_tests; "games" >::: game_tests ]

let () = run_test_tt_main suite
