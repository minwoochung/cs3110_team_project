
open OUnit2
open Team_project

(** Return the next game state after a successful action. *)
let apply game action =
  match Game.apply_action game action with
  | Ok next -> next
  | Error message -> assert_failure message

(** Check that an action is rejected. *)
let assert_illegal game action =
  match Game.apply_action game action with
  | Error _ -> ()
  | Ok _ -> assert_failure "Expected an illegal action"

(** Return a scorecard after recording a valid score. *)
let record card category points =
  match Scorecard.record_score card category points with
  | Ok next -> next
  | Error message -> assert_failure message

(** Dice tests *)

let test_dice_validation _ =
  assert_raises
    (Invalid_argument "Dice.of_list expects exactly 5 dice")
    (fun () -> ignore (Dice.of_list [ 1; 2; 3 ]));

  assert_raises
    (Invalid_argument "Dice.of_list expects dice values between 1 and 6")
    (fun () -> ignore (Dice.of_list [ 1; 2; 3; 4; 7 ]))

let test_dice_seed _ =
  let rng1 = Random.State.make [| 42 |] in
  let rng2 = Random.State.make [| 42 |] in
  let dice1 = Dice.roll rng1 in
  let dice2 = Dice.roll rng2 in
  assert_equal (Dice.to_list dice1) (Dice.to_list dice2)

let test_dice_keep_all _ =
  let rng = Random.State.make [| 42 |] in
  let dice = Dice.of_list [ 1; 2; 3; 4; 5 ] in
  let next = Dice.reroll rng dice [ true; true; true; true; true ] in
  assert_equal (Dice.to_list dice) (Dice.to_list next)

let test_dice_invalid_mask _ =
  let rng = Random.State.make [| 42 |] in
  let dice = Dice.of_list [ 1; 2; 3; 4; 5 ] in
  assert_raises
    (Invalid_argument
       "Dice.reroll expects a mask of length 5 for dice to keep")
    (fun () -> ignore (Dice.reroll rng dice [ true; false ]))

(** Scoring tests *)

let test_upper_scoring _ =
  let dice = Dice.of_list [ 2; 2; 2; 5; 6 ] in
  assert_equal 6 (Scoring.score dice Categories.Twos);
  assert_equal 5 (Scoring.score dice Categories.Fives);
  assert_equal 0 (Scoring.score dice Categories.Ones)

let test_kind_scoring _ =
  let dice = Dice.of_list [ 3; 3; 3; 3; 5 ] in
  assert_equal 17 (Scoring.score dice Categories.Three_of_a_kind);
  assert_equal 17 (Scoring.score dice Categories.Four_of_a_kind);
  assert_equal 0 (Scoring.score dice Categories.Full_house)

let test_full_house _ =
  let dice = Dice.of_list [ 2; 2; 3; 3; 3 ] in
  assert_equal 25 (Scoring.score dice Categories.Full_house);
  assert_equal 0 (Scoring.score dice Categories.Large_straight)

let test_straights _ =
  let small = Dice.of_list [ 1; 2; 3; 4; 4 ] in
  let large = Dice.of_list [ 2; 3; 4; 5; 6 ] in

  assert_equal 30
    (Scoring.score small Categories.Small_straight);
  assert_equal 0
    (Scoring.score small Categories.Large_straight);

  assert_equal 30
    (Scoring.score large Categories.Small_straight);
  assert_equal 40
    (Scoring.score large Categories.Large_straight)

let test_yahtzee_scoring _ =
  let dice = Dice.of_list [ 6; 6; 6; 6; 6 ] in
  assert_bool "Expected Yahtzee" (Scoring.is_yahtzee dice);
  assert_equal 50 (Scoring.score dice Categories.Yahtzee);
  assert_equal 30 (Scoring.score dice Categories.Chance)

(** Scorecard tests *)

let test_empty_scorecard _ =
  let card = Scorecard.create () in

  assert_equal None (Scorecard.get card Categories.Ones);
  assert_bool "Ones should be available"
    (Scorecard.is_available card Categories.Ones);
  assert_equal 0 (Scorecard.total_score card);
  assert_bool "New scorecard should not be complete"
    (not (Scorecard.is_complete card))

let test_record_score _ =
  let original = Scorecard.create () in
  let updated = record original Categories.Ones 3 in

  assert_equal None
    (Scorecard.get original Categories.Ones);
  assert_equal (Some 3)
    (Scorecard.get updated Categories.Ones);

  assert_bool "Used category should be unavailable"
    (not (Scorecard.is_available updated Categories.Ones))

let test_duplicate_category _ =
  let card =
    record (Scorecard.create ()) Categories.Ones 3
  in
  match Scorecard.record_score card Categories.Ones 2 with
  | Error _ -> ()
  | Ok _ -> assert_failure "Duplicate category accepted"

let test_negative_score _ =
  let card = Scorecard.create () in
  match Scorecard.record_score card Categories.Ones (-1) with
  | Error _ -> ()
  | Ok _ -> assert_failure "Negative score accepted"

let test_upper_bonus _ =
  let card = Scorecard.create () in
  let card = record card Categories.Ones 3 in
  let card = record card Categories.Twos 6 in
  let card = record card Categories.Threes 9 in
  let card = record card Categories.Fours 12 in
  let card = record card Categories.Fives 15 in
  let card = record card Categories.Sixes 18 in

  assert_equal 63 (Scorecard.upper_subtotal card);
  assert_equal 35 (Scorecard.upper_bonus card);
  assert_equal 98 (Scorecard.total_score card)

let test_below_upper_bonus _ =
  let card =
    record (Scorecard.create ()) Categories.Sixes 18
  in
  assert_equal 0 (Scorecard.upper_bonus card)

let test_yahtzee_bonus _ =
  let card = Scorecard.create () in
  let first = Scorecard.add_yahtzee_bonus card in
  let second = Scorecard.add_yahtzee_bonus first in

  assert_equal 0 (Scorecard.yahtzee_bonus card);
  assert_equal 100 (Scorecard.yahtzee_bonus first);
  assert_equal 200 (Scorecard.yahtzee_bonus second);
  assert_equal 200 (Scorecard.total_score second)

let test_complete_scorecard _ =
  let card =
    List.fold_left
      (fun card category -> record card category 0)
      (Scorecard.create ())
      Categories.all
  in
  assert_bool "All categories should be filled"
    (Scorecard.is_complete card);

  assert_equal [] (Scorecard.available_categories card)

(** Game tests *)

let test_game_creation _ =
  let game = Game.create 2 42 in
  let state = Game.get_state game in

  assert_equal 2 (Array.length state.players);
  assert_equal 0 state.current_player;
  assert_equal None state.dice;
  assert_equal 0 state.rolls_used;
  assert_equal Game.Awaiting_roll state.phase;
  assert_bool "New game should not be finished"
    (not (Game.is_finished game))

let test_named_players _ =
  let game = Game.create_named [ "Alice"; "Bob" ] 42 in
  let state = Game.get_state game in

  assert_equal "Alice" state.players.(0).name;
  assert_equal "Bob" state.players.(1).name

let test_invalid_players _ =
  assert_raises
    (Invalid_argument "Game.create needs number of players to be positive")
    (fun () -> ignore (Game.create 0 42));

  assert_raises
    (Invalid_argument "Game.create_named needs at least one player")
    (fun () -> ignore (Game.create_named [] 42))

let test_initial_actions _ =
  let game = Game.create 2 42 in

  assert_equal [ Game.Roll ] (Game.legal_actions game);

  assert_illegal game (Game.Score Categories.Chance);
  assert_illegal game
    (Game.Reroll [ false; false; false; false; false ])

let test_roll_transition _ =
  let game = Game.create 2 42 in
  let next = apply game Game.Roll in
  let state = Game.get_state next in

  assert_equal Game.In_turn state.phase;
  assert_equal 1 state.rolls_used;

  assert_bool "Dice should exist after rolling"
    (state.dice <> None);

  assert_illegal next Game.Roll

let test_reroll_limit _ =
  let game = Game.create 1 42 in
  let game = apply game Game.Roll in

  let keep = [ true; true; true; true; true ] in
  let game = apply game (Game.Reroll keep) in
  let game = apply game (Game.Reroll keep) in

  assert_equal 3 (Game.get_state game).rolls_used;
  assert_illegal game (Game.Reroll keep)

let test_invalid_reroll_mask _ =
  let game = Game.create 1 42 in
  let game = apply game Game.Roll in

  assert_illegal game
    (Game.Reroll [ true; false ])

let test_turn_advance _ =
  let game = Game.create 2 42 in
  let game = apply game Game.Roll in
  let game = apply game (Game.Score Categories.Chance) in
  let state = Game.get_state game in

  assert_equal 1 state.current_player;
  assert_equal Game.Awaiting_roll state.phase;
  assert_equal None state.dice;
  assert_equal 0 state.rolls_used;

  assert_bool "First player's Chance should be recorded"
    (Scorecard.get state.players.(0).scorecard Categories.Chance
     <> None)

let test_original_game_unchanged _ =
  let original = Game.create 2 42 in
  let next = apply original Game.Roll in

  assert_equal Game.Awaiting_roll
    (Game.get_state original).phase;

  assert_equal Game.In_turn
    (Game.get_state next).phase;

  assert_equal None (Game.get_state original).dice

let test_state_snapshot _ =
  let game = Game.create 2 42 in
  let snapshot = Game.get_state game in

  snapshot.players.(0) <-
    { snapshot.players.(0) with name = "Changed" };

  let new_snapshot = Game.get_state game in
  assert_equal "Player 1" new_snapshot.players.(0).name

let test_game_reproducibility _ =
  let first = apply (Game.create 2 42) Game.Roll in
  let second = apply (Game.create 2 42) Game.Roll in

  assert_equal
    (Game.get_state first).dice
    (Game.get_state second).dice

let test_invalid_final_scores _ =
  let game = Game.create 1 42 in

  assert_raises
    (Invalid_argument
       "Game.final_scores requires game to be finished")
    (fun () -> ignore (Game.final_scores game))

(** Complete a game by choosing the first legal scoring action
    after each initial roll. *)
let test_game_completion _ =
  let game = ref (Game.create 2 42) in
  let turns = 2 * List.length Categories.all in

  for _ = 1 to turns do
    game := apply !game Game.Roll;

    let scoring_actions =
      List.filter_map
        (function
          | Game.Score category -> Some category
          | _ -> None)
        (Game.legal_actions !game)
    in

    match scoring_actions with
    | category :: _ ->
        game := apply !game (Game.Score category)
    | [] ->
        assert_failure "No legal scoring category"
  done;

  assert_bool "Game should be finished"
    (Game.is_finished !game);

  assert_equal [] (Game.legal_actions !game);
  assert_equal 2 (List.length (Game.final_scores !game));

  let state = Game.get_state !game in

  Array.iter
  (fun (player : Game.player_state) ->
    assert_bool "Incomplete scorecard"
      (Scorecard.is_complete player.scorecard))
  state.players



(** Find a deterministic game in which the player first scores zero
    in Yahtzee, then rolls a Yahtzee on the following turn. *)
let find_zero_yahtzee_case () =
  let rec search seed =
    if seed > 30000 then
      assert_failure "Could not find a suitable deterministic seed"
    else
      let game = Game.create 1 seed in
      let first_turn = apply game Game.Roll in
      let first_dice =
        match (Game.get_state first_turn).dice with
        | Some dice -> dice
        | None -> assert_failure "Missing dice after first roll"
      in

      if Scoring.is_yahtzee first_dice then
        search (seed + 1)
      else
        let after_score =
          apply first_turn (Game.Score Categories.Yahtzee)
        in
        let second_turn = apply after_score Game.Roll in
        let second_dice =
          match (Game.get_state second_turn).dice with
          | Some dice -> dice
          | None -> assert_failure "Missing dice after second roll"
        in

        if Scoring.is_yahtzee second_dice then
          second_turn
        else
          search (seed + 1)
  in
  search 0

(** A Yahtzee category scored as zero must not activate
    repeat-Yahtzee category restrictions. *)

(** A zero in the Yahtzee category still activates Joker rules. *)
let test_zero_yahtzee_legal_categories _ =
  let game = find_zero_yahtzee_case () in
  let state = Game.get_state game in

  let dice =
    match state.dice with
    | Some dice -> dice
    | None -> assert_failure "Missing dice"
  in

  let value = List.hd (Dice.to_list dice) in

  let upper =
    match value with
    | 1 -> Categories.Ones
    | 2 -> Categories.Twos
    | 3 -> Categories.Threes
    | 4 -> Categories.Fours
    | 5 -> Categories.Fives
    | 6 -> Categories.Sixes
    | _ -> assert_failure "Invalid die value"
  in

  let scoring_actions =
    List.filter
      (function Game.Score _ -> true | _ -> false)
      (Game.legal_actions game)
  in

  assert_equal [Game.Score upper] scoring_actions

(** A zero in Yahtzee permits Joker scoring but no 100-point bonus. *)
let test_zero_yahtzee_no_joker_bonus _ =
  let game = find_zero_yahtzee_case () in

  let category =
    match
      List.filter_map
        (function
          | Game.Score category -> Some category
          | _ -> None)
        (Game.legal_actions game)
    with
    | [category] -> category
    | _ -> assert_failure "Expected one forced scoring category"
  in

  let next = apply game (Game.Score category) in
  let card = (Game.get_state next).players.(0).Game.scorecard in

  assert_equal (Some 0)
    (Scorecard.get card Categories.Yahtzee);

  assert_equal 0 (Scorecard.yahtzee_bonus card)


(** Roll up to three times, keeping the most common die value. *)
let roll_towards_yahtzee game =
  let rec continue game =
    let state = Game.get_state game in
    let dice =
      match state.dice with
      | Some dice -> dice
      | None -> assert_failure "Missing dice"
    in

    if Scoring.is_yahtzee dice || state.rolls_used = 3 then
      game
    else
      let values = Dice.to_list dice in

      let count value =
        List.fold_left
          (fun n die -> if die = value then n + 1 else n)
          0 values
      in

      let target =
        List.fold_left
          (fun best value ->
            if count value > count best then value else best)
          (List.hd values)
          values
      in

      let keep = List.map (fun die -> die = target) values in
      continue (apply game (Game.Reroll keep))
  in
  continue (apply game Game.Roll)

(** Find a reproducible game with two consecutive Yahtzees. *)
let find_repeat_50_case () =
  let rec search seed =
    if seed > 20000 then
      assert_failure "Could not find two consecutive Yahtzees"
    else
      let initial = Game.create 1 seed in
      let first = roll_towards_yahtzee initial in

      let first_dice =
        match (Game.get_state first).dice with
        | Some dice -> dice
        | None -> assert_failure "Missing first dice"
      in

      if not (Scoring.is_yahtzee first_dice) then
        search (seed + 1)
      else
        let after_first =
          apply first (Game.Score Categories.Yahtzee)
        in

        let second = roll_towards_yahtzee after_first in

        let second_dice =
          match (Game.get_state second).dice with
          | Some dice -> dice
          | None -> assert_failure "Missing second dice"
        in

        if Scoring.is_yahtzee second_dice then
          second
        else
          search (seed + 1)
  in
  search 0

(** Cache the search so both tests use the same game. *)
let repeat_50_case = lazy (find_repeat_50_case ())

(** Another Yahtzee forces the matching upper category if available. *)
let test_repeat_50_forced_upper _ =
  let game = Lazy.force repeat_50_case in
  let dice =
    match (Game.get_state game).dice with
    | Some dice -> dice
    | None -> assert_failure "Missing dice"
  in

  let upper =
    match List.hd (Dice.to_list dice) with
    | 1 -> Categories.Ones
    | 2 -> Categories.Twos
    | 3 -> Categories.Threes
    | 4 -> Categories.Fours
    | 5 -> Categories.Fives
    | 6 -> Categories.Sixes
    | _ -> assert_failure "Invalid die value"
  in

  let scoring_actions =
    List.filter
      (function Game.Score _ -> true | _ -> false)
      (Game.legal_actions game)
  in

  assert_equal [Game.Score upper] scoring_actions

(** A valid repeat Yahtzee grants exactly one 100-point bonus. *)
let test_repeat_50_bonus _ =
  let game = Lazy.force repeat_50_case in

  let category =
    match
      List.filter_map
        (function
          | Game.Score category -> Some category
          | _ -> None)
        (Game.legal_actions game)
    with
    | [category] -> category
    | _ -> assert_failure "Expected one forced category"
  in

  let next = apply game (Game.Score category) in
  let card = (Game.get_state next).players.(0).Game.scorecard in

  assert_equal (Some 50)
    (Scorecard.get card Categories.Yahtzee);

  assert_equal 100 (Scorecard.yahtzee_bonus card)


(** Find a game where the Yahtzee category has 50 points,
    all upper categories are filled, and another Yahtzee is rolled.

    This gives us a reproducible Joker scoring scenario. *)
let find_joker_scoring_case () =
  let upper_categories =
    [
      Categories.Ones;
      Categories.Twos;
      Categories.Threes;
      Categories.Fours;
      Categories.Fives;
      Categories.Sixes;
    ]
  in

  let rec search seed =
    if seed > 20000 then
      assert_failure "Could not find a Joker scoring scenario"
    else
      let first = roll_towards_yahtzee (Game.create 1 seed) in

      let first_dice =
        match (Game.get_state first).dice with
        | Some dice -> dice
        | None -> assert_failure "Missing dice"
      in

      if not (Scoring.is_yahtzee first_dice) then
        search (seed + 1)
      else
        let game =
          apply first (Game.Score Categories.Yahtzee)
        in

        (* Fill all six upper categories in separate turns.
           Reject a seed if an unexpected forced category
           makes the planned action unavailable. *)
        let rec fill_upper game = function
          | [] -> Some game
          | category :: rest ->
              let rolled = apply game Game.Roll in
              if List.mem
                   (Game.Score category)
                   (Game.legal_actions rolled)
              then
                fill_upper
                  (apply rolled (Game.Score category))
                  rest
              else None
        in

        match fill_upper game upper_categories with
        | None -> search (seed + 1)
        | Some game ->
            let repeat = roll_towards_yahtzee game in

            let dice =
              match (Game.get_state repeat).dice with
              | Some dice -> dice
              | None -> assert_failure "Missing repeat dice"
            in

            if Scoring.is_yahtzee dice then repeat
            else search (seed + 1)
  in
  search 0

(** Reuse the same deterministic game for all Joker tests. *)
let joker_scoring_case = lazy (find_joker_scoring_case ())

(** Once the matching upper category is filled,
    lower categories should be available. *)
let test_joker_lower_categories _ =
  let game = Lazy.force joker_scoring_case in
  let actions = Game.legal_actions game in

  assert_bool "Full House should be legal"
    (List.mem (Game.Score Categories.Full_house) actions);

  assert_bool "Small Straight should be legal"
    (List.mem (Game.Score Categories.Small_straight) actions);

  assert_bool "Large Straight should be legal"
    (List.mem (Game.Score Categories.Large_straight) actions)

(** A repeat Yahtzee should score 25 in Full House. *)
let test_joker_full_house _ =
  let game = Lazy.force joker_scoring_case in
  let next = apply game (Game.Score Categories.Full_house) in
  let card = (Game.get_state next).players.(0).Game.scorecard in

  assert_equal (Some 25)
    (Scorecard.get card Categories.Full_house);

  assert_equal 100 (Scorecard.yahtzee_bonus card)

(** A repeat Yahtzee should score 30 in Small Straight. *)
let test_joker_small_straight _ =
  let game = Lazy.force joker_scoring_case in
  let next = apply game (Game.Score Categories.Small_straight) in
  let card = (Game.get_state next).players.(0).Game.scorecard in

  assert_equal (Some 30)
    (Scorecard.get card Categories.Small_straight);

  assert_equal 100 (Scorecard.yahtzee_bonus card)

(** A repeat Yahtzee should score 40 in Large Straight. *)
let test_joker_large_straight _ =
  let game = Lazy.force joker_scoring_case in
  let next = apply game (Game.Score Categories.Large_straight) in
  let card = (Game.get_state next).players.(0).Game.scorecard in

  assert_equal (Some 40)
    (Scorecard.get card Categories.Large_straight);

  assert_equal 100 (Scorecard.yahtzee_bonus card)

let suite =
  "Engine Tests"
  >::: [
         "dice_validation" >:: test_dice_validation;
         "dice_seed" >:: test_dice_seed;
         "dice_keep_all" >:: test_dice_keep_all;
         "dice_invalid_mask" >:: test_dice_invalid_mask;
         "upper_scoring" >:: test_upper_scoring;
         "kind_scoring" >:: test_kind_scoring;
         "full_house" >:: test_full_house;
         "straights" >:: test_straights;
         "yahtzee_scoring" >:: test_yahtzee_scoring;
         "empty_scorecard" >:: test_empty_scorecard;
         "record_score" >:: test_record_score;
         "duplicate_category" >:: test_duplicate_category;
         "negative_score" >:: test_negative_score;
         "upper_bonus" >:: test_upper_bonus;
         "below_upper_bonus" >:: test_below_upper_bonus;
         "yahtzee_bonus" >:: test_yahtzee_bonus;
         "complete_scorecard" >:: test_complete_scorecard;
         "game_creation" >:: test_game_creation;
         "named_players" >:: test_named_players;
         "invalid_players" >:: test_invalid_players;
         "initial_actions" >:: test_initial_actions;
         "roll_transition" >:: test_roll_transition;
         "reroll_limit" >:: test_reroll_limit;
         "invalid_reroll_mask" >:: test_invalid_reroll_mask;
         "turn_advance" >:: test_turn_advance;
         "original_game_unchanged" >:: test_original_game_unchanged;
         "state_snapshot" >:: test_state_snapshot;
         "game_reproducibility" >:: test_game_reproducibility;
         "invalid_final_scores" >:: test_invalid_final_scores;
         "game_completion" >:: test_game_completion;
         "zero_yahtzee_legal_categories">:: test_zero_yahtzee_legal_categories;
         "zero_yahtzee_no_joker_bonus">:: test_zero_yahtzee_no_joker_bonus;
         "repeat_50_forced_upper" >:: test_repeat_50_forced_upper;
         "repeat_50_bonus" >:: test_repeat_50_bonus;
         "joker_lower_categories" >:: test_joker_lower_categories;
         "joker_full_house" >:: test_joker_full_house;
         "joker_small_straight" >:: test_joker_small_straight;
         "joker_large_straight" >:: test_joker_large_straight;
       ]

let () = run_test_tt_main suite
