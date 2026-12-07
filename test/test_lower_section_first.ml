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
  Lower_section_first.choose_keep (rng ()) (make_obs ?card values)

let pick ?card values =
  Lower_section_first.choose_category (rng ()) (make_obs ?card values)

let pp_mask m = "[" ^ String.concat "; " (List.map string_of_bool m) ^ "]"
let pp_cat = Categories.to_string

let pp_cat_opt = function
  | None -> "None"
  | Some c -> pp_cat c

let keep_test name ?card values expected =
  name >:: fun _ -> assert_equal ~printer:pp_mask expected (keep ?card values)

let pick_test name ?card values expected =
  name >:: fun _ -> assert_equal ~printer:pp_cat expected (pick ?card values)

let made_test name ?(card = Scorecard.create ()) values expected =
  name >:: fun _ ->
  assert_equal ~printer:pp_cat_opt expected
    (Lower_section_first.made_hand card (Dice.of_list values)
       (Scorecard.available_categories card))

let t = true
let f = false

let straights_used =
  card_with Categories.[ (Small_straight, 30); (Large_straight, 40) ]

(* ---------- helpers ---------- *)

let helper_tests =
  [
    ( "par of a straight or full house is its full score" >:: fun _ ->
      assert_equal 25 (Lower_section_first.par Categories.Full_house);
      assert_equal 30 (Lower_section_first.par Categories.Small_straight);
      assert_equal 40 (Lower_section_first.par Categories.Large_straight) );
    ( "upper par is lower than the chaser's" >:: fun _ ->
      List.iter
        (fun c ->
          if Categories.is_upper c then
            assert_bool (pp_cat c)
              (Lower_section_first.par c < Upper_bonus_chaser.par c))
        Categories.all );
    made_test "made hand: large straight comes before small" [ 2; 3; 4; 5; 6 ]
      (Some Categories.Large_straight);
    made_test "made hand: small straight once large is used"
      ~card:(card_with [ (Categories.Large_straight, 40) ])
      [ 2; 3; 4; 5; 6 ] (Some Categories.Small_straight);
    made_test "made hand: full house" [ 2; 2; 5; 5; 5 ]
      (Some Categories.Full_house);
    made_test "made hand: yahtzee" [ 3; 3; 3; 3; 3 ] (Some Categories.Yahtzee);
    made_test "made hand: none for junk" [ 1; 1; 2; 3; 5 ] None;
    made_test "made hand: none when the box is used"
      ~card:(card_with [ (Categories.Full_house, 25) ])
      [ 2; 2; 5; 5; 5 ] None;
  ]

(* ---------- reroll rules ---------- *)

let keep_tests =
  [
    keep_test "keeps a yahtzee" [ 2; 2; 2; 2; 2 ] [ t; t; t; t; t ];
    keep_test "keeps a large straight" [ 2; 3; 4; 5; 6 ] [ t; t; t; t; t ];
    keep_test "keeps a full house" [ 3; 5; 3; 5; 3 ] [ t; t; t; t; t ];
    keep_test "stretches a small straight while large is open" [ 1; 2; 3; 4; 6 ]
      [ t; t; t; t; f ];
    keep_test "keeps a small straight once large is used"
      ~card:(card_with [ (Categories.Large_straight, 40) ])
      [ 1; 2; 3; 4; 6 ] [ t; t; t; t; t ];
    keep_test "three in a row beats a pair of sixes" [ 6; 6; 2; 3; 4 ]
      [ f; f; t; t; t ];
    ( "the chaser keeps the sixes in that spot" >:: fun _ ->
      assert_equal ~printer:pp_mask [ t; t; f; f; f ]
        (Upper_bonus_chaser.choose_keep (rng ()) (make_obs [ 6; 6; 2; 3; 4 ]))
    );
    keep_test "only keeps one of a repeated run value" [ 3; 4; 5; 5; 1 ]
      [ t; t; t; f; f ];
    keep_test "straights used: keeps the sixes" ~card:straights_used
      [ 6; 6; 2; 3; 4 ] [ t; t; f; f; f ];
    keep_test "two pairs toward a full house" ~card:straights_used
      [ 2; 5; 2; 5; 1 ] [ t; t; t; t; f ];
  ]

(* ---------- scoring rules ---------- *)

let pick_tests =
  [
    pick_test "takes a yahtzee" [ 6; 6; 6; 6; 6 ] Categories.Yahtzee;
    pick_test "takes a large straight" [ 2; 3; 4; 5; 6 ]
      Categories.Large_straight;
    pick_test "takes a small straight" [ 1; 2; 3; 4; 6 ]
      Categories.Small_straight;
    pick_test "takes a full house over three sixes" [ 6; 6; 6; 5; 5 ]
      Categories.Full_house;
    ( "the chaser puts that full house in Sixes" >:: fun _ ->
      assert_equal ~printer:pp_cat Categories.Sixes
        (Upper_bonus_chaser.choose_category (rng ())
           (make_obs [ 6; 6; 6; 5; 5 ])) );
    pick_test "no bonus push: three sixes go to Three of a Kind"
      [ 6; 6; 6; 5; 4 ] Categories.Three_of_a_kind;
    pick_test "scratches Sixes before Yahtzee"
      ~card:(card_only_open Categories.[ Sixes; Yahtzee ])
      [ 1; 1; 2; 3; 5 ] Categories.Sixes;
    pick_test "scratches Ones before a straight"
      ~card:(card_only_open Categories.[ Ones; Large_straight ])
      [ 2; 2; 4; 6; 6 ] Categories.Ones;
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
        (Lower_section_first.choose_category (rng ()) obs) );
    ( "empty legal list raises" >:: fun _ ->
      let obs = { (make_obs [ 1; 2; 3; 4; 5 ]) with legal_categories = [] } in
      assert_raises
        (Invalid_argument
           "Lower_section_first.choose_category: no legal categories")
        (fun () -> Lower_section_first.choose_category (rng ()) obs) );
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
        assert_equal 5
          (List.length (Lower_section_first.choose_keep (rng ()) obs));
        assert_bool "illegal category"
          (List.mem
             (Lower_section_first.choose_category (rng ()) obs)
             obs.legal_categories)
      done );
  ]

(* ---------- full games ---------- *)

module Lower_vs_random = Simulator.Make (struct
  let bots =
    [
      (module Lower_section_first : Bot_intf.BOT);
      (module Random_bot : Bot_intf.BOT);
    ]
end)

module Lower_vs_chaser = Simulator.Make (struct
  let bots =
    [
      (module Lower_section_first : Bot_intf.BOT);
      (module Upper_bonus_chaser : Bot_intf.BOT);
    ]
end)

let avg r i = List.nth r.Simulator.average_scores i

let game_tests =
  [
    ( "plays complete games with legal moves" >:: fun _ ->
      let r = Lower_vs_chaser.run_many 200 7 in
      assert_equal 200 r.games_played );
    ( "same seed gives the same game" >:: fun _ ->
      assert_equal (Lower_vs_chaser.run_game 11) (Lower_vs_chaser.run_game 11)
    );
    ( "beats the random bot on average" >:: fun _ ->
      let r = Lower_vs_random.run_many 300 1 in
      assert_bool "lower-section first > random" (avg r 0 > avg r 1) );
    ( "reports lower-section first vs chaser averages" >:: fun _ ->
      let r = Lower_vs_chaser.run_many 1000 1 in
      Printf.printf
        "\nLower-Section First avg %.1f vs Chaser avg %.1f over 1000 games\n"
        (avg r 0) (avg r 1) );
  ]

let suite =
  "Lower-Section First tests"
  >::: [
         "helpers" >::: helper_tests;
         "choose_keep" >::: keep_tests;
         "choose_category" >::: pick_tests;
         "games" >::: game_tests;
       ]

let () = run_test_tt_main suite
