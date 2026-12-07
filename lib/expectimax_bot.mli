(** The Expectimax bot, a strategy that uses exact probabilities instead of
    rules of thumb.

    Before each reroll, the bot looks at every distinct set of dice it could
    keep. For each one, it uses {!Probability.outcomes} to list every roll that
    could follow and how likely it is, and assumes it will also play the rest of
    the turn as well as possible. It keeps the dice with the highest expected
    value at the end of the turn. When it has to score, it picks the legal
    category with the highest value.

    This is "single-turn" expectimax: the bot plans the current turn exactly,
    but it only knows about later turns through the evaluation function it is
    built with. The default bot values a category by its raw score, so it can
    make short-sighted choices, such as filling Chance early. {!Bonus_aware}
    uses the Upper-Bonus Chaser's [utility] instead, which charges a cost for
    using up a box and rewards keeping the upper bonus alive.

    Because the order of dice never matters, the bot works with the 252
    distinct rolls of five dice. The expected values for a turn are computed
    once, cached, and reused for every decision in that turn. *)

(** An evaluation function: how good it is to put some dice in a category. *)
module type EVAL = sig
  val value : Scorecard.t -> Dice.t -> Categories.t -> float
  (** [value card dice category] is the value of scoring [dice] in [category]
      when the player's scorecard is [card]. Higher is better. *)
end

(** The operations every Expectimax bot provides. *)
module type S = sig
  val choose_keep : Random.State.t -> Bot_intf.observation -> Dice.keep_mask
  (** [choose_keep rng obs] is the keep mask with the highest expected value
      at the end of the turn. It always has five entries. If several masks are
      equally good, it prefers the one that keeps the most dice.

      Requires: [obs.rolls_remaining] > 0 and [obs.legal_categories] is
      nonempty.

      Raises: [Invalid_argument] if [obs.legal_categories] is empty.

      Doesn't use [rng], so it always gives the same answer for the same
      [obs]. *)

  val choose_category : Random.State.t -> Bot_intf.observation -> Categories.t
  (** [choose_category rng obs] is the category in [obs.legal_categories] with
      the highest value for [obs.dice]. If two categories tie, it picks
      whichever comes first in [obs.legal_categories].

      Requires: [obs.legal_categories] is nonempty.

      Raises: [Invalid_argument] if [obs.legal_categories] is empty.

      Doesn't use [rng]. *)

  val turn_value : Bot_intf.observation -> float
  (** [turn_value obs] is the expected value at the end of the turn if the bot
      plays the rest of the turn optimally from [obs]. With no rolls remaining,
      it is the value of the best legal category.

      Requires: [obs.rolls_remaining] >= 0 and [obs.legal_categories] is
      nonempty.

      Raises: [Invalid_argument] if [obs.legal_categories] is empty. *)

  val keep_value : Bot_intf.observation -> Dice.keep_mask -> float
  (** [keep_value obs keep] is the expected value at the end of the turn if the
      bot keeps [keep] now and plays optimally afterward.

      Requires: [obs.rolls_remaining] > 0, [obs.legal_categories] is nonempty,
      and [keep] has five entries.

      Raises: [Invalid_argument] if a precondition is violated. *)
end

(** [Make (E)] is an Expectimax bot that values categories with [E.value]. *)
module Make (_ : EVAL) : S

(** The default bot values a category by its raw score from
    {!Scoring.score}. *)
include S

(** An Expectimax bot that values a category with
    {!Upper_bonus_chaser.utility}: the score minus a typical score for that
    box, plus a bonus for hitting par in an upper box while the 35-point bonus
    is still reachable. *)
module Bonus_aware : S

(** {1 A whole-game evaluation}

    The evaluations above only look at the current turn, or use fixed rules of
    thumb. {!Bonus_probability} instead estimates how the rest of the game will
    go. It charges each category its expected score (the "opportunity cost" of
    using the box now), and it adds 35 points times the change in the chance
    of finishing with the upper-section bonus. *)

val chase_probability : float
(** [chase_probability] is the chance that one die ends up showing a chosen
    face when a player spends a whole turn collecting that face: the die gets
    three tries, so it is [1 - (5/6)^3 = 91/216]. *)

val bonus_probability : int -> Categories.t list -> float
(** [bonus_probability subtotal open_upper] is the estimated chance of
    reaching the 63-point upper bonus when the upper subtotal is [subtotal] and
    the upper boxes in [open_upper] are still unused.

    The model assumes each open upper box with face [v] is eventually filled by
    a turn spent collecting [v], so it scores [v * k] where [k] is binomial
    with 5 trials and success probability {!chase_probability}. It is [1.0]
    when [subtotal >= 63].

    Requires: every element of [open_upper] is an upper category, with no
    duplicates. *)

val expected_box_score : Categories.t -> float
(** [expected_box_score c] is the score the model expects for box [c] later
    in the game: [v * 5 * chase_probability] for an upper box with face [v],
    and {!Upper_bonus_chaser.par} for a lower box. *)

module Bonus_probability : S
(** An Expectimax bot whose value for scoring [dice] in [c] is
    [score - expected_box_score c + 35 * (p_after - p_before)], where the [p]
    values come from {!bonus_probability}. *)

