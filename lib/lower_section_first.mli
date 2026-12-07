(** The "Lower-Section First" bot, a human-style strategy that goes after the
    fixed-score boxes in the lower section.

    Full House, Small Straight, Large Straight and Yahtzee are worth the same no
    matter which dice make them, and they're easiest to get early, when there
    are still lots of open boxes to fall back on if a roll goes wrong. So this
    bot treats them as the main goal and fills the upper section with whatever
    is left. It's kind of the opposite of the {!Upper_bonus_chaser}, which cares
    most about the 63 point bonus.

    When rerolling, it keeps all the dice if it already has a Yahtzee, a Large
    Straight with that box open, a Small Straight when Large Straight is already
    used, or a Full House with that box open. If not, and a straight box is
    open, any run of three or more counts as a straight draw, even if that means
    breaking up a pair of sixes. After that, two pairs with Full House open
    means it keeps both pairs. Otherwise it keeps the dice showing
    {!Upper_bonus_chaser.target_value} and rerolls the rest.

    When scoring, it takes a Yahtzee, Large Straight, Small Straight or Full
    House the moment it has one, in that order. If it doesn't have one of those,
    it picks the category with the best [utility]. Its [par] values for the
    fixed boxes are their full scores, so it would much rather put a 0 in Ones
    or Twos than give up a straight or full house. It also gives no extra credit
    for the upper bonus. *)

val choose_keep : Random.State.t -> Bot_intf.observation -> Dice.keep_mask
(** [choose_keep rng obs] is the keep mask for the current dice, using the
    reroll rules above. It always has five entries.

    Requires: [obs.rolls_remaining] > 0.

    Doesn't use [rng], so it always gives the same answer for the same [obs]. *)

val choose_category : Random.State.t -> Bot_intf.observation -> Categories.t
(** [choose_category rng obs] is the category from [obs.legal_categories] that
    the bot scores in, using the scoring rules above. If two categories tie, it
    picks whichever comes first in [obs.legal_categories].

    Requires: [obs.legal_categories] is nonempty.

    Raises: [Invalid_argument] if [obs.legal_categories] is empty.

    Doesn't use [rng], so it always gives the same answer for the same [obs]. *)

(** {1 Helpers}

    These are exposed so we can test the rules one at a time. *)

val par : Categories.t -> int
(** [par category] is the score the bot thinks is "normal" for [category]. Upper
    boxes are about two of each face ([2 * face]), since this bot isn't trying
    for the bonus. Full House, the straights and Yahtzee are set to their full
    scores (Yahtzee is lower, at 20, because it's hard to get), so scratching
    one of them costs a lot. *)

val utility : Scorecard.t -> Dice.t -> Categories.t -> int
(** [utility card dice category] is how good the bot thinks it is to put [dice]
    in [category]. It's {!Yahtzee_hunter.joker_score} minus [par category], so a
    second Yahtzee gets counted correctly under the joker rule. *)

val made_hand :
  Scorecard.t -> Dice.t -> Categories.t list -> Categories.t option
(** [made_hand card dice legal] is the first of Yahtzee, Large Straight, Small
    Straight and Full House that is in [legal] and that [dice] would score
    points in on [card], or [None] if there isn't one. *)
