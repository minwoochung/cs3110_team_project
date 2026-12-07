(** The "Yahtzee Hunter" human-expert bot. See [yahtzee_hunter.mli] for a
    description of every rule. *)

let hunt_on card = Scorecard.get card Categories.Yahtzee <> Some 0

let par = function
  | (Categories.Ones | Twos | Threes | Fours | Fives | Sixes) as c ->
      Upper_bonus_chaser.par c
  (* Rounded per-box averages of this bot over 10,000 simulated games. *)
  | Three_of_a_kind -> 20
  | Four_of_a_kind -> 15
  | Full_house -> 13
  | Small_straight -> 9
  | Large_straight -> 13
  | Yahtzee -> 23
  | Chance -> 20

(** [upper_of_value v] is the upper category for face [v]. Requires: [v] is
    between 1 and 6. *)
let upper_of_value v =
  List.nth Categories.[ Ones; Twos; Threes; Fours; Fives; Sixes ] (v - 1)

let joker_score card dice category =
  let joker_applies =
    Scoring.is_yahtzee dice
    && Scorecard.get card Categories.Yahtzee <> None
    && not
         (Scorecard.is_available card
            (upper_of_value (List.hd (Dice.to_list dice))))
  in
  match category with
  | Categories.Full_house when joker_applies -> 25
  | Small_straight when joker_applies -> 30
  | Large_straight when joker_applies -> 40
  | _ -> Scoring.score dice category

let utility card dice category =
  let score = joker_score card dice category in
  let base = score - par category in
  if
    Categories.is_upper category
    && score >= par category
    && Upper_bonus_chaser.bonus_live card
  then base + Upper_bonus_chaser.bonus_push
  else base

let choose_keep (rng : Random.State.t) (obs : Bot_intf.observation) :
    Dice.keep_mask =
  let card = obs.scorecard in
  let dice = obs.dice in
  let values = Dice.to_list dice in
  let keep_all = List.map (fun _ -> true) values in
  (* Hunt over: extra Yahtzees earn nothing, so play it safe. *)
  if not (hunt_on card) then Upper_bonus_chaser.choose_keep rng obs
    (* Rule 1: keep a Yahtzee. *)
  else if Scoring.is_yahtzee dice then keep_all
    (* Rule 2: keep a Large Straight while its box is open. *)
  else if
    Scoring.is_large_straight dice
    && Scorecard.is_available card Categories.Large_straight
  then keep_all
  (* Rule 3: keep the target value, reroll everything else. *)
    else
    let target = Upper_bonus_chaser.target_value card dice in
    List.map (fun d -> d = target) values

let choose_category (_rng : Random.State.t) (obs : Bot_intf.observation) :
    Categories.t =
  match obs.legal_categories with
  | [] -> invalid_arg "Yahtzee_hunter.choose_category: no legal categories"
  | legal ->
      let dice = obs.dice in
      (* Rule 1: a Yahtzee with the box open is always 50 points. *)
      if Scoring.is_yahtzee dice && List.mem Categories.Yahtzee legal then
        Categories.Yahtzee
      else
        (* Rule 2: never scratch the Yahtzee box if anything else is legal. *)
        let candidates =
          match List.filter (fun c -> c <> Categories.Yahtzee) legal with
          | [] -> legal
          | others -> others
        in
        (* Rule 3: best utility, ties to the first legal category. *)
        let u = utility obs.scorecard dice in
        List.fold_left
          (fun best c -> if u c > u best then c else best)
          (List.hd candidates) (List.tl candidates)
