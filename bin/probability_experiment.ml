(* Timing and score-vs-compute experiment for the probability strategies.

   Usage: dune exec bin/probability_experiment.exe [games]
   (default 1000 games per bot, seed 42; the 250-sample rollout bot takes a
   few minutes at 1000 games, so try 200 first)

   Times are CPU time from Sys.time, so they do not depend on what else the
   computer is doing, but they will differ between computers. *)

open Team_project

(* [time f] is [(f (), seconds)] where [seconds] is the CPU time [f] used. *)
let time f =
  let start = Sys.time () in
  let result = f () in
  (result, Sys.time () -. start)

(* [per_call reps f] is the average CPU time of one call of [f], in
   microseconds, over [reps] calls. *)
let per_call reps f =
  let (), secs =
    time (fun () ->
        for _ = 1 to reps do
          ignore (Sys.opaque_identity (f ()))
        done)
  in
  secs /. float_of_int reps *. 1e6

let dice = Dice.of_list [ 3; 1; 4; 1; 5 ]

(* [keep_all_but n] keeps the first [5 - n] dice and rerolls the other [n]. *)
let keep_all_but n = List.init 5 (fun i -> i < 5 - n)

let timing () =
  print_endline "Part 1: time to compute one outcome distribution";
  print_endline "dice rerolled  outcomes  multinomial (us)  brute force (us)";
  for n = 1 to 5 do
    let keep = keep_all_but n in
    let count = List.length (Probability.outcomes dice keep) in
    let reps = 2000 in
    Printf.printf "%13d  %8d  %16.1f  %16.1f\n" n count
      (per_call reps (fun () -> Probability.outcomes dice keep))
      (per_call (reps / 10) (fun () -> Probability.outcomes_brute dice keep))
  done;
  print_newline ()

let decision_timing () =
  print_endline "Part 2: time for one Expectimax decision on a fresh scorecard";
  let obs : Bot_intf.observation =
    {
      dice;
      scorecard = Scorecard.create ();
      rolls_remaining = 2;
      legal_categories = Categories.all;
    }
  in
  let rng = Random.State.make [| 0 |] in
  (* Changing the legal list each time forces the per-turn cache to be
     rebuilt, which is the cost of the first decision in a turn. *)
  let cold =
    per_call 20 (fun () ->
        ignore
          (Expectimax_bot.choose_keep rng
             { obs with legal_categories = List.rev obs.legal_categories });
        Expectimax_bot.choose_keep rng obs)
    /. 2.
  in
  let warm = per_call 2000 (fun () -> Expectimax_bot.choose_keep rng obs) in
  Printf.printf "first decision of a turn (builds the table): %.2f ms\n"
    (cold /. 1000.);
  Printf.printf "later decision in the same turn (cached):    %.3f ms\n\n"
    (warm /. 1000.)

module Rollout_10 = Rollout_bot.Make (struct
  let samples = 10
end)

module Rollout_50 = Rollout_bot.Make (struct
  let samples = 50
end)

module Rollout_250 = Rollout_bot.Make (struct
  let samples = 250
end)

(* Every bot is run on its own, so the scores measure solo play. *)
let bots : (string * (module Bot_intf.BOT)) list =
  [
    ("Random", (module Random_bot));
    ("Greedy", (module Greedy_bot));
    ("Upper-Bonus Chaser", (module Upper_bonus_chaser));
    ("Yahtzee Hunter", (module Yahtzee_hunter));
    ("Lower-Section First", (module Lower_section_first));
    ("Expectimax (raw score)", (module Expectimax_bot));
    ("Rollout (10 samples)", (module Rollout_10));
    ("Rollout (50 samples)", (module Rollout_50));
    ("Rollout (250 samples)", (module Rollout_250));
    ("Expectimax (bonus-aware)", (module Expectimax_bot.Bonus_aware));
    ("Expectimax (bonus model)", (module Expectimax_bot.Bonus_probability));
  ]

let score_vs_compute games =
  Printf.printf "Part 3: score vs compute, %d solo games per bot, seed 42\n"
    games;
  Printf.printf "%-26s %8s %8s %8s %12s\n" "bot" "mean" "stddev" "bonus%"
    "ms per game";
  List.iter
    (fun (name, bot) ->
      let result, secs =
        time (fun () -> Tournament.run ~games ~seed:42 [ (name, bot) ])
      in
      let s = List.hd result.Tournament.bots in
      Printf.printf "%-26s %8.1f %8.1f %8.1f %12.3f\n" name s.average_score
        s.stddev_score
        (s.upper_bonus_rate *. 100.)
        (secs /. float_of_int games *. 1000.))
    bots

let () =
  let games =
    if Array.length Sys.argv > 1 then int_of_string Sys.argv.(1) else 1000
  in
  timing ();
  decision_timing ();
  score_vs_compute games
