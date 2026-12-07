(** The "Lower-Section First" human-expert bot. See [lower_section_first.mli]
    for a description of every rule. *)

let faces = [ 1; 2; 3; 4; 5; 6 ]

let fixed_boxes =
  Categories.[ Yahtzee; Large_straight; Small_straight; Full_house ]

let par = function
  (* About two of each face, since this bot doesn't chase the upper bonus. *)
  | Categories.Ones -> 2
  | Twos -> 4
  | Threes -> 6
  | Fours -> 8
  | Fives -> 10
  | Sixes -> 12
  | Three_of_a_kind -> 20
  | Four_of_a_kind -> 12
  | Full_house -> 25
  | Small_straight -> 30
  | Large_straight -> 40
  | Yahtzee -> 20
  | Chance -> 22

let utility card dice category =
  Yahtzee_hunter.joker_score card dice category - par category

let made_hand card dice legal =
  List.find_opt
    (fun c -> List.mem c legal && Yahtzee_hunter.joker_score card dice c > 0)
    fixed_boxes

(** [remove_one x lst] is [lst] with its first [x] removed. *)
let rec remove_one x = function
  | [] -> []
  | h :: t -> if h = x then t else h :: remove_one x t

(** [keep_one_each values wanted] keeps one die for each value in [wanted] and
    rerolls the rest. *)
let keep_one_each values wanted =
  let _, mask =
    List.fold_left
      (fun (remaining, acc) d ->
        if List.mem d remaining then (remove_one d remaining, true :: acc)
        else (remaining, false :: acc))
      (wanted, []) values
  in
  List.rev mask

let choose_keep (_rng : Random.State.t) (obs : Bot_intf.observation) :
    Dice.keep_mask =
  let card = obs.scorecard in
  let dice = obs.dice in
  let values = Dice.to_list dice in
  let is_open = Scorecard.is_available card in
  let keep_all = List.map (fun _ -> true) values in
  let pairs = List.filter (fun v -> Scoring.count v dice = 2) faces in
  let run_start, run_len = Upper_bonus_chaser.longest_run dice in
  let straight_open =
    is_open Categories.Small_straight || is_open Categories.Large_straight
  in
  (* Rule 1: stop on a finished hand. A small straight is only finished once
     Large Straight is gone, otherwise we try to stretch it. *)
  if Scoring.is_yahtzee dice then keep_all
  else if Scoring.is_large_straight dice && is_open Large_straight then keep_all
  else if
    Scoring.is_small_straight dice
    && is_open Small_straight
    && not (is_open Large_straight)
  then keep_all
  else if Scoring.is_full_house dice && is_open Full_house then keep_all
    (* Rule 2: any run of three or more is a straight draw. *)
  else if straight_open && run_len >= 3 then
    keep_one_each values (List.init run_len (fun i -> run_start + i))
    (* Rule 3: two pairs is a full house draw. *)
  else if is_open Full_house && List.length pairs = 2 then
    List.map (fun d -> List.mem d pairs) values
  (* Rule 4: collect the target value. *)
    else
    let target = Upper_bonus_chaser.target_value card dice in
    List.map (fun d -> d = target) values

let choose_category (_rng : Random.State.t) (obs : Bot_intf.observation) :
    Categories.t =
  match obs.legal_categories with
  | [] -> invalid_arg "Lower_section_first.choose_category: no legal categories"
  | first :: rest -> (
      let card = obs.scorecard in
      let dice = obs.dice in
      (* Rule 1: take a made Yahtzee, straight or full house right away. *)
      match made_hand card dice obs.legal_categories with
      | Some c -> c
      | None ->
          (* Rule 2: best utility, ties to the first legal category. *)
          let u = utility card dice in
          List.fold_left
            (fun best c -> if u c > u best then c else best)
            first rest)
