
(** Simulation and evaluation of Yahtzee bots.

    This module runs complete Yahtzee games using bot strategies and
    collects statistics from repeated games.

    Each simulation uses an explicit seed for reproducibility. *)

type game_result = {
  scores : int list;
  winner : int option;
}
(** The result of one completed game.

    [scores] contains final scores in player order.

    [winner] is [Some i] if player [i] is the unique winner,
    or [None] if the highest score is tied. *)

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
(** Statistics from repeated games.

    [games_played] is the number of completed games.

    [average_scores] contains mean final scores.

    [median_scores] contains median final scores.

    [stddev_scores] contains population standard deviations.

    [upper_bonus_rates] contains the proportion of games in which
    each player earns the 35-point upper-section bonus.

    [yahtzee_rates] contains the proportion of games in which
    each player records 50 points in the Yahtzee category.

    Both rates are between 0.0 and 1.0.

    [wins] contains outright wins, excluding ties.

    [ties] is the number of games without a unique winner.

    All per-player lists follow the player order. *)

module type BOT = Bot_intf.BOT

module type BOTS = sig
  val bots : (module BOT) list
end

module Make (B : BOTS) : sig
  val run_game : int -> game_result
  (** [run_game seed] runs one complete Yahtzee game.

      Each bot uses all three rolls before selecting a category.
      Bot random generators are independent of the game generator.

      Requires: [B.bots] is nonempty. *)

  val run_many : int -> int -> simulation_result
  (** [run_many n seed] runs [n] games.

      Game [i] uses seed [seed + i].

      The result includes score statistics, upper-bonus rates,
      Yahtzee rates, wins, and ties.

      Requires: [n] > 0 and [B.bots] is nonempty.

      Raises: [Invalid_argument] if a precondition is violated. *)
end
