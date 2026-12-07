
(** Tournament runner for comparing Yahtzee bot strategies.

    This module runs repeated games with named bots and reports
    their performance using the Simulator module. *)

type participant = string * (module Bot_intf.BOT)
(** A named bot participating in a tournament. *)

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
(** Performance statistics for one bot.

    [win_rate] is the proportion of games won outright.

    Bonus and Yahtzee rates follow the definitions used
    by Simulator. All rates are between 0.0 and 1.0. *)

type tournament_result = {
  games_played : int;
  seed : int;
  bots : bot_statistics list;
  ties : int;
}
(** The summary of a completed tournament.

    [bots] follows the original participant order.

    [ties] counts games without a unique winner. *)

val run :
  games:int ->
  seed:int ->
  participant list ->
  tournament_result
(** [run ~games ~seed participants] runs [games] complete
    Yahtzee games between the supplied bots.

    All games use deterministic seeds based on [seed].

    Participants retain their player positions throughout
    the tournament.

    Requires: [games] > 0 and [participants] is nonempty.
    Participant names must be nonempty and unique.

    Raises: [Invalid_argument] if an input is invalid. *)
