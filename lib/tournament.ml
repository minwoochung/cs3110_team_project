
(** Tournament runner for comparing Yahtzee bot strategies. *)

type participant = string * (module Bot_intf.BOT)

type bot_statistics = {
  name : string;
  average_score : float;
  median_score : float;
  stddev_score : float;
  upper_bonus_rate : float;
  yahtzee_rate : float;
  wins : int;
  win_rate : float;
}

type tournament_result = {
  games_played : int;
  seed : int;
  bots : bot_statistics list;
  ties : int;
}

(** [validate_participants participants] checks that the
    tournament has valid, uniquely named bots. *)
let validate_participants participants =
  if participants = [] then
    invalid_arg "Tournament.run: no participants";

  let names = List.map fst participants in

  if List.exists (fun name -> String.trim name = "") names then
    invalid_arg "Tournament.run: empty participant name";

  let normalized_names =
    List.map (fun name -> String.lowercase_ascii (String.trim name)) names
  in

  let rec has_duplicates = function
    | [] -> false
    | name :: rest ->
        List.mem name rest || has_duplicates rest
  in

  if has_duplicates normalized_names then
    invalid_arg "Tournament.run: duplicate participant names"

(** [run ~games ~seed participants] runs the tournament
    and collects performance statistics for each bot. *)
let run ~games ~seed participants =
  if games <= 0 then
    invalid_arg "Tournament.run: games must be positive";

  validate_participants participants;

  let names = List.map fst participants in
  let bot_modules = List.map snd participants in

  (* Construct a Simulator using the supplied bot modules. *)
  let module Simulation = Simulator.Make (struct
    let bots = bot_modules
  end) in

  let summary = Simulation.run_many games seed in

  (* Combine each player's results into one record. *)
  let bot_stats =
    List.mapi
      (fun index name ->
        let wins = List.nth summary.wins index in
        {
          name;
          average_score =
            List.nth summary.average_scores index;
          median_score =
            List.nth summary.median_scores index;
          stddev_score =
            List.nth summary.stddev_scores index;
          upper_bonus_rate =
            List.nth summary.upper_bonus_rates index;
          yahtzee_rate =
            List.nth summary.yahtzee_rates index;
          wins;
          win_rate = float_of_int wins /. float_of_int games;
        })
      names
  in

  {
    games_played = games;
    seed;
    bots = bot_stats;
    ties = summary.ties;
  }
