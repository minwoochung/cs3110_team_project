open OUnit2
open Team_project

let eps = 1e-9
let cmp_float a b = Float.abs (a -. b) < eps

let assert_float ?msg exp act =
  assert_equal ?msg ~cmp:cmp_float ~printer:string_of_float exp act

let rng () = Random.State.make [| 42 |]

let string_of_mask m =
  "[" ^ String.concat "; " (List.map string_of_bool m) ^ "]"

let assert_mask exp act = assert_equal ~printer:string_of_mask exp act

(* [card_with entries] is a scorecard with each (category, score) recorded. *)
let card_with entries =
  List.fold_left
    (fun card (category, score) ->
      match Scorecard.record_score card category score with
      | Ok c -> c
      | Error e -> failwith e)
    (Scorecard.create ()) entries

(* [only open_cats] is a scorecard where every category except [open_cats] is
   already used, with a score of 0. *)
let only open_cats =
  card_with
    (List.filter_map
       (fun c -> if List.mem c open_cats then None else Some (c, 0))
       Categories.all)

let obs ?(card = Scorecard.create ()) rolls_remaining values :
    Bot_intf.observation =
  {
    dice = Dice.of_list values;
    scorecard = card;
    rolls_remaining;
    legal_categories = Scorecard.available_categories card;
  }

let chance_only = only [ Categories.Chance ]
let yahtzee_only = only [ Categories.Yahtzee ]

(* All 32 keep masks for five dice. *)
let all_masks =
  List.init 32 (fun m -> List.init 5 (fun i -> m land (1 lsl i) <> 0))

(* Hand-solved positions. With only Chance open, each die can be valued on its
   own. A rerolled die with no rerolls after it is worth 3.5 on average. A
   rerolled die with one more reroll after it is worth keeping only if it shows
   more than 3.5, so it is worth (4+5+6)/6 + (3/6)(3.5) = 4.25. So with one roll
   left the bot keeps every die above 3.5, and with two rolls left it keeps
   every die above 4.25. *)
let hand_solved_tests =
  [
    ( "Chance, one roll left, [1;2;4;5;6]: keep 4, 5, 6 for 22" >:: fun _ ->
      let o = obs ~card:chance_only 1 [ 1; 2; 4; 5; 6 ] in
      assert_mask
        [ false; false; true; true; true ]
        (Expectimax_bot.choose_keep (rng ()) o);
      assert_float 22.0 (Expectimax_bot.turn_value o) );
    ( "Chance, one roll left: keeping everything is worth the sum" >:: fun _ ->
      let o = obs ~card:chance_only 1 [ 1; 2; 4; 5; 6 ] in
      assert_float 18.0
        (Expectimax_bot.keep_value o [ true; true; true; true; true ]) );
    ( "Chance, two rolls left, [1;2;4;5;6]: keep 5, 6 for 23.75" >:: fun _ ->
      let o = obs ~card:chance_only 2 [ 1; 2; 4; 5; 6 ] in
      assert_mask
        [ false; false; false; true; true ]
        (Expectimax_bot.choose_keep (rng ()) o);
      assert_float 23.75 (Expectimax_bot.turn_value o) );
    ( "Chance, two rolls left, all ones: reroll all for 5 * 4.25" >:: fun _ ->
      assert_float 21.25
        (Expectimax_bot.turn_value (obs ~card:chance_only 2 [ 1; 1; 1; 1; 1 ]))
    );
    ( "Yahtzee only, three 6s, one roll left: keep the 6s for 50/36"
    >:: fun _ ->
      let o = obs ~card:yahtzee_only 1 [ 6; 6; 6; 1; 2 ] in
      assert_mask
        [ true; true; true; false; false ]
        (Expectimax_bot.choose_keep (rng ()) o);
      assert_float (50. /. 36.) (Expectimax_bot.turn_value o) );
    ( "a Yahtzee with Yahtzee open is kept and scored" >:: fun _ ->
      let o = obs 2 [ 6; 6; 6; 6; 6 ] in
      assert_mask
        [ true; true; true; true; true ]
        (Expectimax_bot.choose_keep (rng ()) o);
      assert_equal Categories.Yahtzee
        (Expectimax_bot.choose_category (rng ()) { o with rolls_remaining = 0 })
    );
  ]

let category_tests =
  [
    ( "no rolls left: picks the highest-scoring legal category" >:: fun _ ->
      let card =
        only [ Categories.Threes; Categories.Full_house; Categories.Chance ]
      in
      assert_equal ~printer:Categories.to_string Categories.Full_house
        (Expectimax_bot.choose_category (rng ())
           (obs ~card 0 [ 2; 2; 3; 3; 3 ])) );
    ( "no rolls left: turn value is the best category's score" >:: fun _ ->
      let card =
        only [ Categories.Threes; Categories.Full_house; Categories.Chance ]
      in
      assert_float 25.0 (Expectimax_bot.turn_value (obs ~card 0 [ 2; 2; 3; 3; 3 ]))
    );
    ( "ties go to the category listed first" >:: fun _ ->
      let card = only [ Categories.Three_of_a_kind; Categories.Chance ] in
      assert_equal ~printer:Categories.to_string Categories.Three_of_a_kind
        (Expectimax_bot.choose_category (rng ())
           (obs ~card 0 [ 5; 5; 5; 5; 5 ])) );
  ]

let consistency_tests =
  [
    ( "turn value is the best keep value over all 32 masks" >:: fun _ ->
      List.iter
        (fun (r, values) ->
          let o = obs r values in
          let best =
            List.fold_left
              (fun acc m -> Float.max acc (Expectimax_bot.keep_value o m))
              neg_infinity all_masks
          in
          assert_float best (Expectimax_bot.turn_value o);
          assert_float best
            (Expectimax_bot.keep_value o (Expectimax_bot.choose_keep (rng ()) o)))
        [ (1, [ 3; 1; 3; 5; 3 ]); (2, [ 2; 2; 5; 5; 4 ]); (2, [ 1; 2; 3; 4; 6 ]) ]
    );
    ( "dice order does not change the value" >:: fun _ ->
      assert_float
        (Expectimax_bot.turn_value (obs 2 [ 2; 5; 5; 1; 3 ]))
        (Expectimax_bot.turn_value (obs 2 [ 5; 3; 1; 5; 2 ])) );
    ( "empty legal list raises" >:: fun _ ->
      let o = { (obs 1 [ 1; 2; 3; 4; 5 ]) with legal_categories = [] } in
      assert_raises (Invalid_argument "Expectimax_bot: no legal categories")
        (fun () -> Expectimax_bot.choose_category (rng ()) o) );
    ( "keep_value with no rolls left raises" >:: fun _ ->
      assert_raises
        (Invalid_argument "Expectimax_bot.keep_value: no rolls remaining")
        (fun () ->
          Expectimax_bot.keep_value (obs 0 [ 1; 2; 3; 4; 5 ])
            [ true; true; true; true; true ]) );
  ]

(* Hand-checked values for the whole-game model. One die chased for a whole
   turn shows the face with probability q = 91/216. *)
let q = 91. /. 216.

let bonus_model_tests =
  [
    ( "chase probability is 1 - (5/6)^3" >:: fun _ ->
      assert_float q Expectimax_bot.chase_probability );
    ( "bonus already reached has probability 1" >:: fun _ ->
      assert_float 1.0 (Expectimax_bot.bonus_probability 63 []) );
    ( "bonus short with no upper boxes left has probability 0" >:: fun _ ->
      assert_float 0.0 (Expectimax_bot.bonus_probability 60 []) );
    ( "need 30 with only Sixes open: all five dice must be 6" >:: fun _ ->
      assert_float (q ** 5.)
        (Expectimax_bot.bonus_probability 33 [ Categories.Sixes ]) );
    ( "need 18 with only Sixes open: at least three 6s" >:: fun _ ->
      (* C(5,3) = 10, C(5,4) = 5, C(5,5) = 1 *)
      let p k ways =
        ways *. (q ** float_of_int k) *. ((1. -. q) ** float_of_int (5 - k))
      in
      assert_float
        (p 3 10. +. p 4 5. +. p 5 1.)
        (Expectimax_bot.bonus_probability 45 [ Categories.Sixes ]) );
    ( "expected box score: upper uses 5q per face, lower uses par" >:: fun _ ->
      assert_float (6. *. 5. *. q)
        (Expectimax_bot.expected_box_score Categories.Sixes);
      assert_float 22.0 (Expectimax_bot.expected_box_score Categories.Chance) );
  ]

module Expectimax_vs_greedy = Simulator.Make (struct
  let bots =
    [
      (module Expectimax_bot : Bot_intf.BOT); (module Greedy_bot : Bot_intf.BOT);
    ]
end)

module Bonus_aware_vs_raw = Simulator.Make (struct
  let bots =
    [
      (module Expectimax_bot.Bonus_aware : Bot_intf.BOT);
      (module Expectimax_bot : Bot_intf.BOT);
    ]
end)

module Probability_vs_raw = Simulator.Make (struct
  let bots =
    [
      (module Expectimax_bot.Bonus_probability : Bot_intf.BOT);
      (module Expectimax_bot : Bot_intf.BOT);
    ]
end)

let avg r i = List.nth r.Simulator.average_scores i

let game_tests =
  [
    ( "plays complete games with legal moves" >:: fun _ ->
      let r = Expectimax_vs_greedy.run_many 100 7 in
      assert_equal 100 r.games_played );
    ( "same seed gives the same game" >:: fun _ ->
      assert_equal
        (Expectimax_vs_greedy.run_game 11)
        (Expectimax_vs_greedy.run_game 11) );
    ( "beats the greedy bot on average" >:: fun _ ->
      let r = Expectimax_vs_greedy.run_many 300 1 in
      Printf.printf "\nExpectimax avg %.1f vs Greedy avg %.1f over 300 games\n"
        (avg r 0) (avg r 1);
      assert_bool "expectimax > greedy" (avg r 0 > avg r 1) );
    ( "bonus-probability version plays legal, reproducible games" >:: fun _ ->
      assert_equal (Probability_vs_raw.run_game 5) (Probability_vs_raw.run_game 5);
      let r = Probability_vs_raw.run_many 200 1 in
      Printf.printf
        "\nBonus-probability avg %.1f vs raw-score avg %.1f over 200 games\n"
        (avg r 0) (avg r 1);
      assert_bool "bonus-probability > raw" (avg r 0 > avg r 1) );
    ( "bonus-aware version beats the raw-score version" >:: fun _ ->
      let r = Bonus_aware_vs_raw.run_many 300 1 in
      Printf.printf
        "\nBonus-aware avg %.1f vs raw-score avg %.1f over 300 games\n"
        (avg r 0) (avg r 1);
      assert_bool "bonus-aware > raw" (avg r 0 > avg r 1) );
  ]

let suite =
  "Expectimax bot tests"
  >::: [
         "hand-solved positions" >::: hand_solved_tests;
         "choose_category" >::: category_tests;
         "consistency" >::: consistency_tests;
         "whole-game model" >::: bonus_model_tests;
         "games" >::: game_tests;
       ]

let () = run_test_tt_main suite
