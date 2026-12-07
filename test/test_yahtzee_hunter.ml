open OUnit2
open Team_project

let rng () = Random.State.make [| 42 |]

(** [card_with entries] is a scorecard with each [(category, score)] in
    [entries] already recorded. *)
let card_with entries =
  List.fold_left
    (fun card (category, score) ->
      match Scorecard.record_score card category score with
      | Ok card -> card
      | Error msg -> failwith msg)
    (Scorecard.create ()) entries

(** [card_only_open open_cats] is a scorecard where every category except those
    in [open_cats] is used (scored 0). *)
let card_only_open open_cats =
  card_with
    (List.filter_map
       (fun c -> if List.mem c open_cats then None else Some (c, 0))
       Categories.all)

(** [make_obs ?card values] is an observation with dice [values], two rerolls
    left, and every open category on [card] legal. *)
let make_obs ?(card = Scorecard.create ()) values : Bot_intf.observation =
  {
    dice = Dice.of_list values;
    scorecard = card;
    rolls_remaining = 2;
    legal_categories = Scorecard.available_categories card;
  }

let keep ?card values =
  Yahtzee_hunter.choose_keep (rng ()) (make_obs ?card values)

let pick ?card values =
  Yahtzee_hunter.choose_category (rng ()) (make_obs ?card values)

let pp_mask m = "[" ^ String.concat "; " (List.map string_of_bool m) ^ "]"
let pp_cat = Categories.to_string

let keep_test name ?card values expected =
  name >:: fun _ -> assert_equal ~printer:pp_mask expected (keep ?card values)

let pick_test name ?card values expected =
  name >:: fun _ -> assert_equal ~printer:pp_cat expected (pick ?card values)

let t = true
let f = false
let scratched = card_with [ (Categories.Yahtzee, 0) ]
let yahtzee_banked = card_with [ (Categories.Yahtzee, 50) ]

(* ---------- helpers ---------- *)

let helper_tests =
  [
    ( "hunt is on for a new card" >:: fun _ ->
      assert_bool "on" (Yahtzee_hunter.hunt_on (Scorecard.create ())) );
    ( "hunt stays on after a 50 in Yahtzee" >:: fun _ ->
      assert_bool "on" (Yahtzee_hunter.hunt_on yahtzee_banked) );
    ( "hunt is off once Yahtzee is scratched" >:: fun _ ->
      assert_bool "off" (not (Yahtzee_hunter.hunt_on scratched)) );
    ( "upper par matches the Upper-Bonus Chaser" >:: fun _ ->
      List.iter
        (fun c ->
          if Categories.is_upper c then
            assert_equal (Upper_bonus_chaser.par c) (Yahtzee_hunter.par c))
        Categories.all );
    ( "expects less from straights than the chaser" >:: fun _ ->
      List.iter
        (fun c ->
          assert_bool (pp_cat c)
            (Yahtzee_hunter.par c < Upper_bonus_chaser.par c))
        Categories.[ Small_straight; Large_straight; Full_house ] );
    ( "joker: repeat Yahtzee scores full house when upper box used" >:: fun _ ->
      let card = card_with Categories.[ (Yahtzee, 50); (Fours, 12) ] in
      let dice = Dice.of_list [ 4; 4; 4; 4; 4 ] in
      assert_equal 25
        (Yahtzee_hunter.joker_score card dice Categories.Full_house);
      assert_equal 40
        (Yahtzee_hunter.joker_score card dice Categories.Large_straight) );
    ( "no joker while the matching upper box is open" >:: fun _ ->
      let dice = Dice.of_list [ 4; 4; 4; 4; 4 ] in
      assert_equal 0
        (Yahtzee_hunter.joker_score yahtzee_banked dice Categories.Full_house)
    );
    ( "no joker on a first Yahtzee" >:: fun _ ->
      let dice = Dice.of_list [ 4; 4; 4; 4; 4 ] in
      assert_equal 0
        (Yahtzee_hunter.joker_score (Scorecard.create ()) dice
           Categories.Full_house) );
  ]

(* ---------- reroll rules ---------- *)

let keep_tests =
  [
    keep_test "keeps a yahtzee" [ 2; 2; 2; 2; 2 ] [ t; t; t; t; t ];
    keep_test "keeps a large straight" [ 2; 3; 4; 5; 6 ] [ t; t; t; t; t ];
    keep_test "large straight used: hunts instead"
      ~card:(card_with [ (Categories.Large_straight, 40) ])
      [ 2; 3; 4; 5; 6 ] [ f; f; f; f; t ];
    keep_test "breaks up a full house to keep the triple" [ 3; 5; 3; 5; 3 ]
      [ t; f; t; f; t ];
    keep_test "breaks up four in a row to keep the pair" [ 1; 2; 3; 4; 4 ]
      [ f; f; f; t; t ];
    keep_test "two pairs: keeps only the higher pair" [ 2; 5; 2; 5; 1 ]
      [ f; t; f; t; f ];
    keep_test "keeps four of a kind" [ 6; 6; 1; 6; 6 ] [ t; t; f; t; t ];
    keep_test "still hunts after banking a Yahtzee" ~card:yahtzee_banked
      [ 3; 5; 3; 5; 3 ] [ t; f; t; f; t ];
    ( "Yahtzee scratched: plays like the Upper-Bonus Chaser" >:: fun _ ->
      List.iter
        (fun values ->
          let obs = make_obs ~card:scratched values in
          assert_equal ~printer:pp_mask
            (Upper_bonus_chaser.choose_keep (rng ()) obs)
            (Yahtzee_hunter.choose_keep (rng ()) obs))
        [ [ 1; 2; 3; 4; 4 ]; [ 3; 5; 3; 5; 3 ]; [ 2; 5; 2; 5; 1 ] ] );
  ]

(* ---------- scoring rules ---------- *)

let pick_tests =
  [
    pick_test "takes a yahtzee" [ 6; 6; 6; 6; 6 ] Categories.Yahtzee;
    pick_test "never scratches Yahtzee while another box is open"
      ~card:(card_only_open Categories.[ Yahtzee; Ones ])
      [ 2; 3; 4; 6; 6 ] Categories.Ones;
    pick_test "scratches Yahtzee only when it is the last box"
      ~card:(card_only_open Categories.[ Yahtzee ])
      [ 2; 3; 4; 6; 6 ] Categories.Yahtzee;
    pick_test "gives up Small Straight before Four of a Kind"
      ~card:(card_only_open Categories.[ Four_of_a_kind; Small_straight ])
      [ 1; 2; 3; 5; 5 ] Categories.Small_straight;
    ( "the chaser gives up Four of a Kind in that spot" >:: fun _ ->
      let obs =
        make_obs
          ~card:(card_only_open Categories.[ Four_of_a_kind; Small_straight ])
          [ 1; 2; 3; 5; 5 ]
      in
      assert_equal ~printer:pp_cat Categories.Four_of_a_kind
        (Upper_bonus_chaser.choose_category (rng ()) obs) );
    pick_test "three sixes go to Sixes for the bonus" [ 6; 6; 6; 4; 5 ]
      Categories.Sixes;
    pick_test "four of a kind with Sixes used"
      ~card:(card_with [ (Categories.Sixes, 18) ])
      [ 6; 6; 6; 6; 5 ] Categories.Four_of_a_kind;
    ( "joker Yahtzee goes to Large Straight" >:: fun _ ->
      let card =
        card_with Categories.[ (Yahtzee, 50); (Twos, 6); (Chance, 20) ]
      in
      let obs : Bot_intf.observation =
        {
          dice = Dice.of_list [ 2; 2; 2; 2; 2 ];
          scorecard = card;
          rolls_remaining = 0;
          (* What the engine allows for a repeat Yahtzee whose upper box is
             used: the open lower categories. *)
          legal_categories =
            List.filter
              (fun c -> not (Categories.is_upper c))
              (Scorecard.available_categories card);
        }
      in
      assert_equal ~printer:pp_cat Categories.Large_straight
        (Yahtzee_hunter.choose_category (rng ()) obs) );
    ( "empty legal list raises" >:: fun _ ->
      let obs = { (make_obs [ 1; 2; 3; 4; 5 ]) with legal_categories = [] } in
      assert_raises
        (Invalid_argument "Yahtzee_hunter.choose_category: no legal categories")
        (fun () -> Yahtzee_hunter.choose_category (rng ()) obs) );
    ( "always picks a legal category" >:: fun _ ->
      let st = Random.State.make [| 3110 |] in
      for _ = 1 to 500 do
        let open_cats =
          match List.filter (fun _ -> Random.State.bool st) Categories.all with
          | [] -> [ Categories.Chance ]
          | l -> l
        in
        let values = List.init 5 (fun _ -> 1 + Random.State.int st 6) in
        let obs = make_obs ~card:(card_only_open open_cats) values in
        assert_equal 5 (List.length (Yahtzee_hunter.choose_keep (rng ()) obs));
        assert_bool "illegal category"
          (List.mem
             (Yahtzee_hunter.choose_category (rng ()) obs)
             obs.legal_categories)
      done );
  ]

(* ---------- full games ---------- *)

module Hunter_vs_random = Simulator.Make (struct
  let bots =
    [
      (module Yahtzee_hunter : Bot_intf.BOT); (module Random_bot : Bot_intf.BOT);
    ]
end)

module Hunter_vs_chaser = Simulator.Make (struct
  let bots =
    [
      (module Yahtzee_hunter : Bot_intf.BOT);
      (module Upper_bonus_chaser : Bot_intf.BOT);
    ]
end)

let avg r i = List.nth r.Simulator.average_scores i

let game_tests =
  [
    ( "plays complete games with legal moves" >:: fun _ ->
      let r = Hunter_vs_chaser.run_many 200 7 in
      assert_equal 200 r.games_played );
    ( "same seed gives the same game" >:: fun _ ->
      assert_equal (Hunter_vs_chaser.run_game 11) (Hunter_vs_chaser.run_game 11)
    );
    ( "hunter beats the random bot on average" >:: fun _ ->
      let r = Hunter_vs_random.run_many 300 1 in
      assert_bool "hunter > random" (avg r 0 > avg r 1) );
    ( "reports hunter vs chaser averages" >:: fun _ ->
      let r = Hunter_vs_chaser.run_many 1000 1 in
      Printf.printf "\nHunter avg %.1f vs Chaser avg %.1f over 1000 games\n"
        (avg r 0) (avg r 1) );
  ]

let suite =
  "Yahtzee Hunter tests"
  >::: [
         "helpers" >::: helper_tests;
         "choose_keep" >::: keep_tests;
         "choose_category" >::: pick_tests;
         "games" >::: game_tests;
       ]

let () = run_test_tt_main suite
