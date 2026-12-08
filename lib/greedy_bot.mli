(** A greedy bot that keeps the most frequent die value
    and selects the legal category with the highest immediate score.

    Scoring ties are resolved by selecting the first legal category. *)

include Bot_intf.BOT