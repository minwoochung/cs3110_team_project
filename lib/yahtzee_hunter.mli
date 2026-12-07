(** The "Yahtzee Hunter" bot, a human-style strategy that goes after Yahtzees.

    The bot keeps whatever value it has the most of and rerolls everything
    else, even if that means breaking up a full house or a straight draw. A
    Yahtzee is worth 50, and every Yahtzee after that is worth a 100 point
    bonus, so we figured it's worth giving up some of the safer lower section
    hands to chase them.

    It only hunts while the Yahtzee box is still open or has a 50 in it. If the
    Yahtzee box gets scratched with a 0, extra Yahtzees aren't worth anything,
    so the bot just plays like {!Upper_bonus_chaser} for the rest of the game.

    When rerolling, it keeps all the dice if it already has a Yahtzee, or if it
    has a Large Straight and that box is open (five different dice don't give it
    anything to hunt with anyway). Otherwise it keeps the dice showing
    {!Upper_bonus_chaser.target_value} and rerolls the rest.

    When scoring, it always takes the 50 if it rolled a Yahtzee and the box is
    open. It won't scratch the Yahtzee box unless that's the only legal
    category left. Otherwise it picks the category with the best [utility],
    which is the same idea as the Upper-Bonus Chaser but uses this bot's own
    [par] values. Since it hardly ever gets straights or full houses, it
    expects less from those boxes and is more willing to throw them away. *)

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

val hunt_on : Scorecard.t -> bool
(** [hunt_on card] is [true] unless the Yahtzee box on [card] has been
    scratched with a 0. *)

val par : Categories.t -> int
(** [par category] is the score the bot thinks is "normal" for [category].
    For the upper section it's the same as {!Upper_bonus_chaser.par}
    ([3 * face]). For the lower section we ran 10,000 games with this bot and
    used its rounded average in each box, which is why the straights and full
    house are a lot lower than the Upper-Bonus Chaser's and Four of a Kind is
    higher. The Yahtzee value only matters when Yahtzee is the last category
    left, since the scoring rules handle it otherwise. *)

val joker_score : Scorecard.t -> Dice.t -> Categories.t -> int
(** [joker_score card dice category] is how many points [dice] would get in
    [category] on [card], including the joker rule. If [dice] is a second
    Yahtzee and the matching upper box is already filled, Full House, Small
    Straight and Large Straight get their full 25, 30 and 40. Otherwise this is
    just [Scoring.score dice category]. *)

val utility : Scorecard.t -> Dice.t -> Categories.t -> int
(** [utility card dice category] is how good the bot thinks it is to put [dice]
    in [category]. It's [joker_score card dice category - par category], plus
    {!Upper_bonus_chaser.bonus_push} when [category] is an upper category
    scored at or above par and {!Upper_bonus_chaser.bonus_live} is true. *)
