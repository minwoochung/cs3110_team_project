(** The Rollout bot, a Monte Carlo strategy that estimates probabilities by
    sampling instead of computing them exactly.

    For each distinct set of dice it could keep, the bot plays the rest of the
    turn [samples] times with random rerolls, finishing each sample with a
    simple rule (keep the most common value, as in {!Keep_most_common}) and
    scoring the best category. It keeps the dice with the highest average.
    Categories are valued with {!Upper_bonus_chaser.utility}, the same
    evaluation as {!Expectimax_bot.Bonus_aware}, so the two bots differ only in
    how they handle chance: sampling here, exact calculation there.

    More samples give better estimates but take longer, which is the trade-off
    our score-vs-compute experiment measures. *)

(** How many samples the bot takes for each keep. *)
module type CONFIG = sig
  val samples : int
  (** Requires: [samples] > 0. *)
end

(** The operations every Rollout bot provides. *)
module type S = sig
  val choose_keep : Random.State.t -> Bot_intf.observation -> Dice.keep_mask
  (** [choose_keep rng obs] is the keep mask with the highest estimated value.
      It always has five entries. Ties go to the mask that keeps more dice.
      The answer depends on [rng], but is the same for the same seed.

      Requires: [obs.rolls_remaining] > 0 and [obs.legal_categories] is
      nonempty.

      Raises: [Invalid_argument] if [obs.legal_categories] is empty. *)

  val choose_category : Random.State.t -> Bot_intf.observation -> Categories.t
  (** [choose_category rng obs] is the category in [obs.legal_categories] with
      the highest {!Upper_bonus_chaser.utility}. Ties go to the category listed
      first. Doesn't use [rng].

      Requires: [obs.legal_categories] is nonempty.

      Raises: [Invalid_argument] if [obs.legal_categories] is empty. *)

  val estimate : Random.State.t -> Bot_intf.observation -> Dice.keep_mask -> float
  (** [estimate rng obs keep] is the average value, over [samples] sampled
      completions of the turn, of keeping [keep] now.

      Requires: [obs.rolls_remaining] > 0, [obs.legal_categories] is nonempty,
      and [keep] has five entries.

      Raises: [Invalid_argument] if a precondition is violated. *)
end

(** [Make (C)] is a Rollout bot that takes [C.samples] samples per keep. *)
module Make (C : CONFIG) : S
