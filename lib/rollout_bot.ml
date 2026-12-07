module type CONFIG = sig
  val samples : int
end

module type S = sig
  val choose_keep : Random.State.t -> Bot_intf.observation -> Dice.keep_mask
  val choose_category : Random.State.t -> Bot_intf.observation -> Categories.t
  val estimate : Random.State.t -> Bot_intf.observation -> Dice.keep_mask -> float
end

(* All 32 masks, starting with "keep everything" so ties favor keeping more. *)
let masks =
  List.init 32 (fun m ->
      let m = 31 - m in
      List.init 5 (fun i -> m land (1 lsl i) <> 0))

let kept_faces dice mask =
  List.combine (Dice.to_list dice) mask
  |> List.filter_map (fun (f, k) -> if k then Some f else None)
  |> List.sort compare

let value (obs : Bot_intf.observation) dice c =
  float_of_int (Upper_bonus_chaser.utility obs.scorecard dice c)

(* [best obs dice] is the best category for [dice] and its value. *)
let best (obs : Bot_intf.observation) dice =
  List.fold_left
    (fun (bc, bv) c ->
      let v = value obs dice c in
      if v > bv then (Some c, v) else (bc, bv))
    (None, neg_infinity) obs.legal_categories

let check_legal (obs : Bot_intf.observation) =
  if obs.legal_categories = [] then invalid_arg "Rollout_bot: no legal categories"

module Make (C : CONFIG) = struct
  let () = if C.samples <= 0 then invalid_arg "Rollout_bot: samples must be positive"

  (* [finish rng obs dice r] plays out [r] more rerolls with the
     keep-most-common rule, then is the value of the best category. *)
  let rec finish rng obs dice r =
    if r = 0 then snd (best obs dice)
    else
      let keep =
        Keep_most_common.choose_keep rng { obs with Bot_intf.dice; rolls_remaining = r }
      in
      finish rng obs (Dice.reroll rng dice keep) (r - 1)

  let estimate rng (obs : Bot_intf.observation) keep =
    check_legal obs;
    if obs.rolls_remaining <= 0 then
      invalid_arg "Rollout_bot.estimate: no rolls remaining";
    if List.length keep <> 5 then
      invalid_arg "Rollout_bot.estimate: keep mask must have five values";
    let total = ref 0. in
    for _ = 1 to C.samples do
      let next = Dice.reroll rng obs.dice keep in
      total := !total +. finish rng obs next (obs.rolls_remaining - 1)
    done;
    !total /. float_of_int C.samples

  let choose_keep rng (obs : Bot_intf.observation) =
    check_legal obs;
    let seen = Hashtbl.create 32 in
    let best_mask, _ =
      List.fold_left
        (fun (bm, bv) mask ->
          let kept = kept_faces obs.dice mask in
          if Hashtbl.mem seen kept then (bm, bv)
          else (
            Hashtbl.add seen kept ();
            let v = estimate rng obs mask in
            if v > bv then (mask, v) else (bm, bv)))
        (List.hd masks, neg_infinity)
        masks
    in
    best_mask

  let choose_category _rng (obs : Bot_intf.observation) =
    check_legal obs;
    match best obs obs.dice with
    | Some c, _ -> c
    | None, _ -> List.hd obs.legal_categories
end
