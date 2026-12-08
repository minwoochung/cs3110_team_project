# Yahtzee Simulator

**CS 3110 — Fall 2026 Team Project**

**Team 36 MD SKY**

## About the Project

Yahtzee Simulator is a terminal-based Yahtzee game written in OCaml. Players can compete against different bot opponents, run automated tournaments, and explore how different strategies affect scoring performance.

Our goal is to combine an interactive game with a simulation system that allows users to compare strategies, analyze results, and study the trade-off between decision quality and computational cost.

## Team Members

- Minwoo Chung (emc358)
- Sophia Evans (sle68)
- Kevin Liu (zl2237)
- Yutong Chen (yc2623)
- Dian Yang (dy365)

## Features

- Complete Yahtzee gameplay with all 13 scoring categories, upper-section bonuses, additional Yahtzee bonuses, and Joker rules.
- Interactive terminal interface for human-versus-bot gameplay.
- Baseline strategies: Random, Greedy, and Keep-Most-Common.
- Expert strategies: Upper-Bonus Chaser, Yahtzee Hunter, and Lower-Section First.
- Probability-based strategies using Expectimax and Monte Carlo Rollout.
- Reproducible tournament simulations using fixed random seeds.
- Performance statistics, including mean, median, standard deviation, bonus rates, and win rates.
- CSV export for further statistical analysis.
- Automated tests covering game rules, bot strategies, probability calculations, simulation, and user interactions.

## Installation

See [INSTALL.md](INSTALL.md) for complete installation instructions, system requirements, dependencies, and testing procedures.

## Usage

Run all commands from the project root directory.

### Play Yahtzee

```bash
dune exec ./bin/main.exe
```

Choose one of five bot opponents:

1. Random
2. Greedy
3. Upper-Bonus Chaser
4. Yahtzee Hunter
5. Lower-Section First

During each turn, enter dice positions to keep selected dice, `none` to reroll all dice, `card` to view the scorecard, or `score` to select a scoring category.

### Run a Tournament

```bash
dune exec ./bin/tournament_demo.exe
```

This runs 1,000 games with Random, Greedy, and Upper-Bonus Chaser using a starting seed of 42.

The program prints performance statistics and exports the results to `tournament_results.csv`.

### Run Probability Experiments

```bash
dune exec ./bin/probability_experiment.exe -- 200
```

This compares different strategies over 200 solo games per strategy and reports their scoring performance and computational cost.

The number of games can be increased for larger experiments.

### Run Tests

```bash
dune build
dune runtest --force
```

## Project Structure

| Path | Description |
|---|---|
| `lib/game.ml` | Game rules, legal actions, and turn progression |
| `lib/dice.ml` | Dice rolling and rerolling |
| `lib/categories.ml` | Scoring categories |
| `lib/scoring.ml` | Category scoring rules |
| `lib/scorecard.ml` | Score tracking and bonuses |
| `lib/bot_intf.mli` | Shared bot interface |
| `lib/*_bot.ml` | Baseline and probability-based bot implementations |
| `lib/upper_bonus_chaser.ml` | Upper-section bonus strategy |
| `lib/yahtzee_hunter.ml` | Yahtzee-focused strategy |
| `lib/lower_section_first.ml` | Lower-section strategy |
| `lib/probability.ml` | Dice outcome probability calculations |
| `lib/simulator.ml` | Game simulation and statistical analysis |
| `lib/tournament.ml` | Tournament execution and strategy comparison |
| `lib/tournament_csv.ml` | CSV export |
| `lib/terminal_ui.ml` | Terminal interface |
| `bin/` | Executable programs |
| `test/` | Automated tests |

## Authors and AI Use

See [AUTHORS.md](AUTHORS.md) for team information and AI use disclosure.

## Repository

[GitHub — Yahtzee Simulator](https://github.com/minwoochung/cs3110_team_project)