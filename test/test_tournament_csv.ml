
open OUnit2
open Team_project

(** A fixed tournament result for deterministic CSV tests. *)
let sample_result : Tournament.tournament_result =
  {
    games_played = 100;
    seed = 42;
    bots =
      [
        {
          name = "Random";
          average_score = 150.25;
          median_score = 148.0;
          stddev_score = 20.5;
          upper_bonus_rate = 0.12;
          yahtzee_rate = 0.03;
          wins = 20;
          win_rate = 0.2;
        };
        {
          name = "Greedy";
          average_score = 180.4;
          median_score = 179.0;
          stddev_score = 18.3;
          upper_bonus_rate = 0.38;
          yahtzee_rate = 0.08;
          wins = 80;
          win_rate = 0.8;
        };
      ];
    ties = 0;
  }

(** Split a string into lines, ignoring a final empty line. *)
let lines text =
  String.split_on_char '\n' text
  |> List.filter (fun line -> line <> "")

let test_header _ =
  let csv = Tournament_csv.to_string sample_result in
  let rows = lines csv in
  let header = List.hd rows in

  assert_equal
    "name,games_played,seed,average_score,median_score,\
     stddev_score,upper_bonus_rate,yahtzee_rate,wins,win_rate,ties"
    header

let test_row_count _ =
  let csv = Tournament_csv.to_string sample_result in
  assert_equal 3 (List.length (lines csv))

let test_data_rows _ =
  let csv = Tournament_csv.to_string sample_result in

  match lines csv with
  | [ _header; random_row; greedy_row ] ->
      assert_equal
        "Random,100,42,150.250000,148.000000,20.500000,\
         0.120000,0.030000,20,0.200000,0"
        random_row;

      assert_equal
        "Greedy,100,42,180.400000,179.000000,18.300000,\
         0.380000,0.080000,80,0.800000,0"
        greedy_row
  | _ ->
      assert_failure "Unexpected CSV row structure"

let test_quoted_name _ =
  let bot : Tournament.bot_statistics =
    {
      name = "Greedy, \"Improved\"";
      average_score = 100.0;
      median_score = 100.0;
      stddev_score = 0.0;
      upper_bonus_rate = 0.0;
      yahtzee_rate = 0.0;
      wins = 1;
      win_rate = 1.0;
    }
  in

  let result =
    { sample_result with bots = [ bot ] }
  in

  let csv = Tournament_csv.to_string result in

  match lines csv with
  | [ _; data_row ] ->
      assert_bool "Bot name was not escaped correctly"
        (String.starts_with
           ~prefix:"\"Greedy, \"\"Improved\"\"\""
           data_row)
  | _ ->
      assert_failure "Unexpected CSV structure"

let test_file_export _ =
  let filename = Filename.temp_file "yahtzee_test_" ".csv" in

  Fun.protect
    ~finally:(fun () ->
      if Sys.file_exists filename then Sys.remove filename)
    (fun () ->
      Tournament_csv.export filename sample_result;

      let channel = open_in filename in
      let actual =
        Fun.protect
          ~finally:(fun () -> close_in_noerr channel)
          (fun () ->
            let length = in_channel_length channel in
            really_input_string channel length)
      in

      let expected = Tournament_csv.to_string sample_result in
      assert_equal expected actual)

let suite =
  "Tournament CSV Tests"
  >::: [
         "header" >:: test_header;
         "row_count" >:: test_row_count;
         "data_rows" >:: test_data_rows;
         "quoted_name" >:: test_quoted_name;
         "file_export" >:: test_file_export;
       ]

let () = run_test_tt_main suite
