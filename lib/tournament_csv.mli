
(** CSV export for Yahtzee tournament statistics.

    This module converts tournament summaries into CSV format and
    writes them to files for further analysis. *)

val to_string : Tournament.tournament_result -> string
(** [to_string result] converts a tournament summary into CSV text.

    The first row contains column headers, followed by one row per bot.

    Rate values are stored as proportions between 0.0 and 1.0.
    Floating-point values are formatted to six decimal places.

    Participant names are escaped according to CSV quoting rules. *)

val export : string -> Tournament.tournament_result -> unit
(** [export filename result] writes a tournament summary to [filename].

    The output includes each bot's name, score statistics, bonus rates,
    Yahtzee rate, win count, and win rate.

    The output file is created if it does not exist and overwritten
    if it already exists.

    Raises: [Sys_error] if the file cannot be opened or written. *)
