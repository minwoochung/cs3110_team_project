
(** Simulation and evaluation of Yahtzee bots. *)

type game_result = {
  scores : int list;
  winner : int option;
}

type simulation_result = {
  games_played : int;
  average_scores : float list;
  median_scores : float list;
  stddev_scores : float list;
  upper_bonus_rates : float list;
  yahtzee_rates : float list;
  wins : int list;
  ties : int;
}

module type BOT = Bot_intf.BOT

module type BOTS = sig
  val bots : (module BOT) list
end

(** Internal result containing information from the final scorecards. *)
type detailed_game_result = {
  result : game_result;
  upper_bonuses : bool list;
  yahtzees : bool list;
}

(** [median scores] is the median of a nonempty list of scores. *)
let median scores =
  let sorted = List.sort compare scores |> Array.of_list in
  let n = Array.length sorted in
  if n = 0 then invalid_arg "Simulator.median: empty scores"
  else if n mod 2 = 1 then
    float_of_int sorted.(n / 2)
  else
    (float_of_int sorted.(n / 2 - 1)
     +. float_of_int sorted.(n / 2))
    /. 2.0

(** [standard_deviation scores mean] is the population standard
    deviation of a nonempty list of scores. *)
let standard_deviation scores mean =
  let n = List.length scores in
  if n = 0 then
    invalid_arg "Simulator.standard_deviation: empty scores"
  else
    let squared_differences =
      List.fold_left
        (fun total score ->
          let difference = float_of_int score -. mean in
          total +. (difference *. difference))
        0.0 scores
    in
    sqrt (squared_differences /. float_of_int n)

(** A simulator using the supplied bot strategies. *)
module Make (B : BOTS) = struct
  let bots = Array.of_list B.bots
  let num_players = Array.length bots

  (** Apply a legal action to the game. *)
  let apply game action =
    match Game.apply_action game action with
    | Ok next_game -> next_game
    | Error message -> failwith ("Simulator: " ^ message)

  (** Find the currently legal scoring categories. *)
  let legal_categories game =
    Game.legal_actions game
    |> List.filter_map (function
      | Game.Score category -> Some category
      | _ -> None)

  (** Build an observation for the current bot. *)
  let make_observation game =
    let state = Game.get_state game in
    match state.dice with
    | None -> failwith "Simulator: dice are unavailable"
    | Some dice ->
        let player = state.players.(state.current_player) in
        {
          Bot_intf.dice;
          scorecard = player.scorecard;
          rolls_remaining = 3 - state.rolls_used;
          legal_categories = legal_categories game;
        }

  (** Find the unique winner, if one exists. *)
  let find_winner scores =
    let highest = List.fold_left max min_int scores in
    let winners =
      List.mapi (fun index score -> (index, score)) scores
      |> List.filter (fun (_, score) -> score = highest)
    in
    match winners with
    | [ (index, _) ] -> Some index
    | _ -> None

  (** Run one game and collect final scorecard information. *)
  let run_game_detailed seed =
    if num_players = 0 then
      invalid_arg "Simulator.run_game: no bots";

    let rngs =
      Array.init num_players (fun i ->
        Random.State.make [| seed; i; 7919 |])
    in

    let initial_game = Game.create num_players seed in

    let rec play game =
      if Game.is_finished game then
        let scores = Game.final_scores game in
        let state = Game.get_state game in

        let upper_bonuses =
          Array.to_list
            (Array.map
               (fun player ->
                 Scorecard.upper_bonus player.Game.scorecard = 35)
               state.players)
        in

        let yahtzees =
          Array.to_list
            (Array.map
               (fun player ->
                 Scorecard.get player.Game.scorecard Categories.Yahtzee
                 = Some 50)
               state.players)
        in

        {
          result = { scores; winner = find_winner scores };
          upper_bonuses;
          yahtzees;
        }
      else
        let state = Game.get_state game in
        let player_index = state.current_player in

        let module Bot = (val bots.(player_index) : BOT) in
        let rng = rngs.(player_index) in

        match state.phase with
        | Game.Awaiting_roll ->
            play (apply game Game.Roll)
        | Game.In_turn ->
            let obs = make_observation game in
            if obs.rolls_remaining > 0 then
              let keep = Bot.choose_keep rng obs in
              play (apply game (Game.Reroll keep))
            else
              let category = Bot.choose_category rng obs in
              play (apply game (Game.Score category))
        | Game.Finished ->
            failwith "Simulator: inconsistent game state"
    in
    play initial_game

  (** Preserve the original public interface for running one game. *)
  let run_game seed =
    (run_game_detailed seed).result

  (** Run multiple games and calculate summary statistics. *)
  let run_many n seed =
    if n <= 0 then
      invalid_arg "Simulator.run_many: n must be positive";

    if num_players = 0 then
      invalid_arg "Simulator.run_many: no bots";

    let total_scores = Array.make num_players 0.0 in
    let score_history = Array.make num_players [] in
    let bonus_counts = Array.make num_players 0 in
    let yahtzee_counts = Array.make num_players 0 in
    let wins = Array.make num_players 0 in
    let ties = ref 0 in

    for i = 0 to n - 1 do
      let detailed = run_game_detailed (seed + i) in
      let game_result = detailed.result in

      List.iteri
        (fun index score ->
          total_scores.(index) <-
            total_scores.(index) +. float_of_int score;

          score_history.(index) <-
            score :: score_history.(index))
        game_result.scores;

      List.iteri
        (fun index earned ->
          if earned then
            bonus_counts.(index) <- bonus_counts.(index) + 1)
        detailed.upper_bonuses;

      List.iteri
        (fun index scored ->
          if scored then
            yahtzee_counts.(index) <- yahtzee_counts.(index) + 1)
        detailed.yahtzees;

      match game_result.winner with
      | Some index ->
          wins.(index) <- wins.(index) + 1
      | None ->
          incr ties
    done;

    let average_scores =
      Array.map
        (fun total -> total /. float_of_int n)
        total_scores
    in

    let median_scores =
      Array.map median score_history
    in

    let stddev_scores =
      Array.mapi
        (fun index scores ->
          standard_deviation scores average_scores.(index))
        score_history
    in

    let upper_bonus_rates =
      Array.map
        (fun count -> float_of_int count /. float_of_int n)
        bonus_counts
    in

    let yahtzee_rates =
      Array.map
        (fun count -> float_of_int count /. float_of_int n)
        yahtzee_counts
    in

    {
      games_played = n;
      average_scores = Array.to_list average_scores;
      median_scores = Array.to_list median_scores;
      stddev_scores = Array.to_list stddev_scores;
      upper_bonus_rates = Array.to_list upper_bonus_rates;
      yahtzee_rates = Array.to_list yahtzee_rates;
      wins = Array.to_list wins;
      ties = !ties;
    }
end
