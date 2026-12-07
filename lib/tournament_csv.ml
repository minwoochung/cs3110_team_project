
(** CSV export for Yahtzee tournament statistics. *)

(** [escape_csv value] escapes a field according to CSV rules.

    Fields containing a comma, quotation mark, carriage return,
    or newline are enclosed in double quotes.

    Double quotes within a field are doubled. *)
let escape_csv value =
  let needs_quotes =
    String.contains value ','
    || String.contains value '"'
    || String.contains value '\n'
    || String.contains value '\r'
  in
  if needs_quotes then
    let escaped =
      String.concat "\"\"" (String.split_on_char '"' value)
    in
    "\"" ^ escaped ^ "\""
  else
    value

(** [format_float value] formats a floating-point value
    with six digits after the decimal point. *)
let format_float value =
  Printf.sprintf "%.6f" value

(** Column names used in the exported CSV file. *)
let header =
  [
    "name";
    "games_played";
    "seed";
    "average_score";
    "median_score";
    "stddev_score";
    "upper_bonus_rate";
    "yahtzee_rate";
    "wins";
    "win_rate";
    "ties";
  ]

(** [csv_row fields] converts a list of fields into one CSV row. *)
let csv_row fields =
  String.concat "," (List.map escape_csv fields)

(** [bot_row result bot] converts one bot's statistics
    into CSV fields. *)
let bot_row
    (result : Tournament.tournament_result)
    (bot : Tournament.bot_statistics) =
  [
    bot.name;
    string_of_int result.games_played;
    string_of_int result.seed;
    format_float bot.average_score;
    format_float bot.median_score;
    format_float bot.stddev_score;
    format_float bot.upper_bonus_rate;
    format_float bot.yahtzee_rate;
    string_of_int bot.wins;
    format_float bot.win_rate;
    string_of_int result.ties;
  ]

(** [to_string result] returns CSV text with a header
    and one row for each participating bot. *)
let to_string (result : Tournament.tournament_result) =
  let rows =
    csv_row header
    :: List.map
         (fun bot -> csv_row (bot_row result bot))
         result.bots
  in
  String.concat "\n" rows ^ "\n"

(** [export filename result] writes the CSV text to a file.

    The channel is closed even if writing fails. *)
let export filename result =
  let contents = to_string result in
  let channel = open_out filename in
  Fun.protect
    ~finally:(fun () -> close_out_noerr channel)
    (fun () -> output_string channel contents)
