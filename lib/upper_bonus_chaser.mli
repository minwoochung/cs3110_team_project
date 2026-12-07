(** The "Upper-Bonus Chaser" bot, a human-style strategy that tries to get the
    63 point upper section bonus.

    It doesn't do any probability math. It just follows a few rules, kind of
    like how an experienced player would think about their turn.

    When rerolling, it first checks if it already has a hand worth stopping on.
    That means a Yahtzee, a Large Straight with that box open, a Small Straight
    when Small Straight is open but Large Straight isn't, or a Full House with
    that box open. If it has one of those, it keeps all the dice. If not, and a
    straight box is still open, it goes for a straight when the dice have four
    in a row, or three in a row with no repeats. After that, if it has two pairs
    and Full House is open, it keeps both pairs. If none of that applies, it
    keeps every die showing [target_value] and rerolls the rest.

    When scoring, it picks the legal category with the highest [utility]. The
    utility compares the score to a "par" score for that box, so a bad roll ends
    up wherever it hurts the least (usually Ones or Chance). Hitting par in an
    upper box gets an extra boost while the bonus is still possible, which is
    what pushes the bot toward the 63. *)

val choose_keep : Random.State.t -> Bot_intf.observation -> Dice.keep_mask
(** [choose_keep rng obs] is the keep mask for the current dice, using the
    reroll rules above. It always has five entries.

    Requires: [obs.rolls_remaining] > 0.

    Doesn't use [rng], so it always gives the same answer for the same [obs]. *)

val choose_category : Random.State.t -> Bot_intf.observation -> Categories.t
(** [choose_category rng obs] is the category in [obs.legal_categories] with the
    highest [utility]. If two categories tie, it picks whichever comes first in
    [obs.legal_categories].

    Requires: [obs.legal_categories] is nonempty.

    Raises: [Invalid_argument] if [obs.legal_categories] is empty.

    Doesn't use [rng], so it always gives the same answer for the same [obs]. *)

(** {1 Helpers}

    These are exposed so we can test the rules one at a time. *)

val par : Categories.t -> int
(** [par category] is the score the bot thinks is "normal" for [category].

    For an upper box with face [v], par is [3 * v]. Getting three of every face
    adds up to exactly 63, which is the bonus line. For the lower section, par
    is about what a good player usually averages in that box. *)

val bonus_push : int
(** [bonus_push] is the extra utility an upper box gets when it's scored at or
    above par and the bonus is still possible. *)

val bonus_live : Scorecard.t -> bool
(** [bonus_live card] is [true] if the bonus hasn't been earned yet on [card]
    but could still be reached, assuming the best case of five of each face in
    every open upper box. *)

val utility : Scorecard.t -> Dice.t -> Categories.t -> int
(** [utility card dice category] is how good the bot thinks it is to put [dice]
    in [category]. It's [Scoring.score dice category - par category], plus
    [bonus_push] if [category] is an upper box scored at or above par and
    [bonus_live card] is true. *)

val longest_run : Dice.t -> int * int
(** [longest_run dice] is [(start, length)] for the longest run of consecutive
    values in [dice]. If two runs are the same length, it picks the higher one.
    For example, [3; 1; 4; 2; 6] gives [(1, 4)]. *)

val target_value : Scorecard.t -> Dice.t -> int
(** [target_value card dice] is the value the bot keeps when it's collecting
    matching dice. It's whichever value shows up most in [dice]. If there's a
    tie, it prefers a value whose upper box is still open on [card], and then
    the higher value. *)
