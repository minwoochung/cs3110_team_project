(* Internally, a roll is identified by an index into [rolls], the 252 sorted
   lists of five faces. Working with indices and arrays instead of lists keeps
   each turn's calculation to a few milliseconds. *)

module type EVAL = sig
  val value : Scorecard.t -> Dice.t -> Categories.t -> float
end

module type S = sig
  val choose_keep : Random.State.t -> Bot_intf.observation -> Dice.keep_mask
  val choose_category : Random.State.t -> Bot_intf.observation -> Categories.t
  val turn_value : Bot_intf.observation -> float
  val keep_value : Bot_intf.observation -> Dice.keep_mask -> float
end

(* [multisets n lo] is every sorted list of [n] faces, each at least [lo]. *)
let rec multisets n lo =
  if n = 0 then [ [] ]
  else
    List.concat_map
      (fun f -> List.map (fun rest -> f :: rest) (multisets (n - 1) f))
      (List.init (7 - lo) (fun i -> lo + i))

let rolls = Array.of_list (multisets 5 1)
let num_rolls = Array.length rolls
let roll_dice = Array.map Dice.of_list rolls

let index_of_roll =
  let tbl = Hashtbl.create num_rolls in
  Array.iteri (fun i r -> Hashtbl.add tbl r i) rolls;
  fun faces -> Hashtbl.find tbl (List.sort compare faces)

(* [masks] is all 32 keep masks, starting with "keep everything", so that when
   two keeps are equally good the one that keeps more dice is found first. *)
let masks =
  List.init 32 (fun m ->
      let m = 31 - m in
      List.init 5 (fun i -> m land (1 lsl i) <> 0))

let kept_faces faces mask =
  List.combine faces mask
  |> List.filter_map (fun (f, k) -> if k then Some f else None)

(* [transition kept] is every roll index reachable by keeping the faces
   [kept] (sorted) and rerolling the rest, with its probability. Computed with
   [Probability.outcomes] and cached, since there are only 462 kept sets. *)
let transition =
  let cache = Hashtbl.create 512 in
  fun kept ->
    match Hashtbl.find_opt cache kept with
    | Some t -> t
    | None ->
        let n = List.length kept in
        let faces = kept @ List.init (5 - n) (fun _ -> 1) in
        let mask = List.init 5 (fun i -> i < n) in
        let t =
          Probability.outcomes (Dice.of_list faces) mask
          |> List.map (fun (d, p) -> (index_of_roll (Dice.to_list d), p))
          |> Array.of_list
        in
        Hashtbl.add cache kept t;
        t

(* [keeps.(i)] is one (mask, transition) pair for each distinct set of dice
   that can be kept from roll [i], in the order of [masks]. *)
let keeps =
  Array.map
    (fun faces ->
      let seen = Hashtbl.create 32 in
      List.filter_map
        (fun mask ->
          let kept = kept_faces faces mask in
          if Hashtbl.mem seen kept then None
          else (
            Hashtbl.add seen kept ();
            Some (mask, transition kept)))
        masks)
    rolls

let expect t values =
  Array.fold_left (fun acc (j, p) -> acc +. (p *. values.(j))) 0. t

module Make (E : EVAL) = struct
  let check_legal (obs : Bot_intf.observation) =
    if obs.legal_categories = [] then
      invalid_arg "Expectimax_bot: no legal categories"

  (* [best_category card legal dice] is the best category and its value. *)
  let best_category card legal dice =
    List.fold_left
      (fun (bc, bv) c ->
        let v = E.value card dice c in
        if v > bv then (Some c, v) else (bc, bv))
      (None, neg_infinity) legal

  (* [levels card legal r] is an array whose element [k] (for k = 0..r) gives,
     for every roll, its expected end-of-turn value with [k] rolls left. The
     most recent result is cached, so the second decision of a turn reuses the
     first one's work. *)
  let cache = ref None

  let levels card legal r =
    match !cache with
    | Some (c, l, lv) when l = legal && c = card && Array.length lv > r -> lv
    | _ ->
        let lv = Array.make (r + 1) [||] in
        lv.(0) <-
          Array.map (fun d -> snd (best_category card legal d)) roll_dice;
        for k = 1 to r do
          lv.(k) <-
            Array.init num_rolls (fun i ->
                List.fold_left
                  (fun acc (_, t) -> Float.max acc (expect t lv.(k - 1)))
                  neg_infinity keeps.(i))
        done;
        cache := Some (card, legal, lv);
        lv

  let turn_value (obs : Bot_intf.observation) =
    check_legal obs;
    let r = obs.rolls_remaining in
    let lv = levels obs.scorecard obs.legal_categories r in
    lv.(r).(index_of_roll (Dice.to_list obs.dice))

  let keep_value (obs : Bot_intf.observation) keep =
    check_legal obs;
    if obs.rolls_remaining <= 0 then
      invalid_arg "Expectimax_bot.keep_value: no rolls remaining";
    if List.length keep <> 5 then
      invalid_arg "Expectimax_bot.keep_value: keep mask must have five values";
    let r = obs.rolls_remaining in
    let lv = levels obs.scorecard obs.legal_categories (r - 1) in
    let kept = List.sort compare (kept_faces (Dice.to_list obs.dice) keep) in
    expect (transition kept) lv.(r - 1)

  let choose_keep _rng (obs : Bot_intf.observation) =
    check_legal obs;
    let faces = Dice.to_list obs.dice in
    let r = obs.rolls_remaining in
    let lv = levels obs.scorecard obs.legal_categories (r - 1) in
    let best, _ =
      List.fold_left
        (fun (bm, bv) mask ->
          let kept = List.sort compare (kept_faces faces mask) in
          let v = expect (transition kept) lv.(r - 1) in
          if v > bv +. 1e-12 then (mask, v) else (bm, bv))
        (List.hd masks, neg_infinity)
        masks
    in
    best

  let choose_category _rng (obs : Bot_intf.observation) =
    check_legal obs;
    match best_category obs.scorecard obs.legal_categories obs.dice with
    | Some c, _ -> c
    | None, _ -> List.hd obs.legal_categories
end

include Make (struct
  let value _card dice c = float_of_int (Scoring.score dice c)
end)

module Bonus_aware = Make (struct
  let value card dice c = float_of_int (Upper_bonus_chaser.utility card dice c)
end)

(* A whole-game evaluation based on a simple model of the upper bonus. *)

let chase_probability = 1. -. ((5. /. 6.) ** 3.)

let face_of = function
  | Categories.Ones -> 1
  | Twos -> 2
  | Threes -> 3
  | Fours -> 4
  | Fives -> 5
  | Sixes -> 6
  | _ -> invalid_arg "Expectimax_bot: not an upper category"

let rec choose n k = if k = 0 || k = n then 1 else choose (n - 1) (k - 1) + choose (n - 1) k

(* [count_dist.(k)] is the probability that a box chased for a whole turn ends
   with exactly [k] dice of its face. *)
let count_dist =
  let q = chase_probability in
  Array.init 6 (fun k ->
      float_of_int (choose 5 k) *. (q ** float_of_int k)
      *. ((1. -. q) ** float_of_int (5 - k)))

let bonus_probability_uncached subtotal open_upper =
  let need = 63 - subtotal in
  if need <= 0 then 1.0
  else
    (* [dist.(s)] is the probability that the open boxes have added [s]
       points so far, with every total of [need] or more stored at [need]. *)
    let dist = Array.make (need + 1) 0. in
    dist.(0) <- 1.;
    List.iter
      (fun c ->
        let v = face_of c in
        let next = Array.make (need + 1) 0. in
        Array.iteri
          (fun s p ->
            if p > 0. then
              Array.iteri
                (fun k pk ->
                  let s' = min need (s + (v * k)) in
                  next.(s') <- next.(s') +. (p *. pk))
                count_dist)
          dist;
        Array.blit next 0 dist 0 (need + 1))
      open_upper;
    dist.(need)

(* The answer only depends on the subtotal and the open boxes, and a game
   only reaches a few thousand such pairs, so results are cached. *)
let bonus_cache = Hashtbl.create 4096

let bonus_probability subtotal open_upper =
  let key = (min subtotal 63, List.sort compare open_upper) in
  match Hashtbl.find_opt bonus_cache key with
  | Some p -> p
  | None ->
      let p = bonus_probability_uncached subtotal open_upper in
      Hashtbl.add bonus_cache key p;
      p

let expected_box_score c =
  if Categories.is_upper c then
    float_of_int (face_of c) *. 5. *. chase_probability
  else float_of_int (Upper_bonus_chaser.par c)

module Bonus_probability = Make (struct
  let value card dice c =
    let score = Scoring.score dice c in
    let subtotal = Scorecard.upper_subtotal card in
    let open_upper =
      List.filter Categories.is_upper (Scorecard.available_categories card)
    in
    let before = bonus_probability subtotal open_upper in
    let after =
      if Categories.is_upper c then
        bonus_probability (subtotal + score)
          (List.filter (fun u -> u <> c) open_upper)
      else before
    in
    float_of_int score -. expected_box_score c +. (35. *. (after -. before))
end)
