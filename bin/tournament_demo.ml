
open Team_project

module Keep_most_common_bot : Bot_intf.BOT = struct
  let choose_keep = Keep_most_common.choose_keep
  let choose_category = Greedy_bot.choose_category
end

(** Run a tournament using the three baseline bots. *)
let () =
  let participants : Tournament.participant list =
    [
      ("Random", (module Random_bot : Bot_intf.BOT));
      ("Greedy", (module Greedy_bot : Bot_intf.BOT));
      ( "Keep-Most-Common",
        (module Keep_most_common_bot : Bot_intf.BOT) );
    ]
  in

  let games = 1000 in
  let seed = 42 in

  let result =
    Tournament.run ~games ~seed participants
  in

  Printf.printf "Yahtzee Tournament Results\n";
  Printf.printf "Games: %d\n" result.games_played;
  Printf.printf "Seed: %d\n\n" result.seed;

  List.iter
    (fun (bot : Tournament.bot_statistics) ->
      Printf.printf "Bot: %s\n" bot.name;
      Printf.printf "  Mean Score: %.2f\n" bot.average_score;
      Printf.printf "  Median Score: %.2f\n" bot.median_score;
      Printf.printf "  Standard Deviation: %.2f\n" bot.stddev_score;
      Printf.printf "  Upper Bonus Rate: %.2f%%\n"
        (bot.upper_bonus_rate *. 100.0);
      Printf.printf "  Yahtzee Rate: %.2f%%\n"
        (bot.yahtzee_rate *. 100.0);
      Printf.printf "  Wins: %d\n" bot.wins;
      Printf.printf "  Win Rate: %.2f%%\n\n"
        (bot.win_rate *. 100.0))
    result.bots;

  Printf.printf "Ties: %d\n" result.ties;

  let filename = "tournament_results.csv" in
  Tournament_csv.export filename result;

  Printf.printf "\nResults exported to %s\n" filename
