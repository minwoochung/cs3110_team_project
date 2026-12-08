# Installation and Usage Guide

## 1. System Requirements

The project is written in OCaml and uses Dune as its build system.

Tested development environment:

- Operating system: Ubuntu (WSL2)
- OCaml: 5.3.0
- Dune: 3.24.2
- OPAM: 2.x
- Testing library: OUnit2

No external datasets, API keys, databases, or background services are required.

## 2. Obtain the Source Code

Clone the GitHub repository:

```bash
git clone https://github.com/minwoochung/cs3110_team_project.git
cd cs3110_team_project
```

Alternatively, extract the submitted `source.zip` and navigate to the project root directory containing `dune-project` and `team_project.opam`.

All commands below should be run from the project root directory.

## 3. Install Dependencies

If OPAM and the required system tools are not already installed, run the following commands on Ubuntu:

```bash
sudo apt update
sudo apt install -y opam build-essential m4 pkg-config git unzip
```

If OPAM has not been initialized, run:

```bash
opam init
eval $(opam env)
```

Create a fresh local OPAM switch:

```bash
opam switch create . ocaml-base-compiler.5.3.0
eval $(opam env)
```

Install the project dependencies, including the testing library:

```bash
opam install . --deps-only --with-test -y
```

The required OCaml packages are specified in `team_project.opam`, which is generated from `dune-project`.

Check the installed versions:

```bash
ocaml -version
dune --version
opam --version
```

## 4. Build the Project

From the project root directory, run:

```bash
dune build
```

The build should complete without errors.

## 5. Run Automated Tests

Run the complete automated test suite:

```bash
dune runtest --force
```

The tests cover the following components:

- Game engine, dice, scoring, and scorecards
- Baseline bot strategies
- Upper-Bonus Chaser
- Yahtzee Hunter
- Lower-Section First
- Terminal user interface
- Probability calculations
- Expectimax and Rollout strategies
- Simulator and statistical calculations
- Tournament runner
- CSV export

All 13 registered test suites should pass.

To run the game engine and terminal interface tests separately:

```bash
dune exec ./test/test_engine.exe
dune exec ./test/test_terminal_ui.exe
```

The engine test suite contains 38 tests, and the terminal interface test suite contains 11 tests.

## 6. Play an Interactive Yahtzee Game

Start the game:

```bash
dune exec ./bin/main.exe
```

The program displays the following bot selection menu:

```text
Choose a bot opponent:
  1. Random
  2. Greedy
  3. Upper-Bonus Chaser
  4. Yahtzee Hunter
  5. Lower-Section First
```

Enter a number from 1 to 5 to select an opponent.

Each player can roll the dice up to three times per turn. During a turn, the player can enter the following commands:

| Input | Action |
|---|---|
| `1 3` | Keep dice at positions 1 and 3 and reroll the rest |
| `none` | Reroll all five dice |
| `all` | Keep all five dice |
| `card` | Display the current scorecard |
| `score` | Stop rolling and select a scoring category |

For example, entering `1 3` keeps the first and third dice, while the remaining dice are rerolled.

When selecting a scoring category, enter its displayed menu number or category name. The program displays the available categories and their potential category scores, including applicable Joker rules.

The interface also displays the bot's dice, reroll decisions, selected scoring categories, and category scores.

The game ends when both players have filled all 13 scoring categories. The program displays the final scores and announces the winner or a tie.

## 7. Run a Tournament

To compare different bot strategies, run:

```bash
dune exec ./bin/tournament_demo.exe
```

The demonstration runs 1,000 games using a fixed starting seed of 42 with the following participants:

- Random
- Greedy
- Upper-Bonus Chaser

The program reports:

- Mean score
- Median score
- Population standard deviation
- Upper bonus rate
- Yahtzee rate
- Number of wins
- Win rate
- Number of tied games

The results are also exported to:

```text
tournament_results.csv
```

To view the generated CSV file, run:

```bash
cat tournament_results.csv
```

The same tournament configuration and starting seed produce reproducible results.

The CSV file stores rates as proportions between 0 and 1, while the terminal output displays rates as percentages.

Running the tournament again overwrites the existing CSV file.

## 8. Run Probability-Based Strategy Experiments

To compare the scoring performance and computational cost of different strategies, run:

```bash
dune exec ./bin/probability_experiment.exe -- 200
```

The experiment has three parts:

1. Comparing the computational cost of multinomial and brute-force dice outcome calculations.
2. Measuring Expectimax decision times with and without cached calculations.
3. Comparing scoring performance and computational cost across different strategies.

The experiment runs 200 solo games per strategy using a fixed starting seed of 42.

The strategies include baseline bots, expert bots, different Expectimax evaluation methods, and Monte Carlo Rollout with different sample sizes.

The program reports mean scores, standard deviations, upper bonus rates, and CPU time per game.

For a smaller experiment, run:

```bash
dune exec ./bin/probability_experiment.exe -- 10
```

For a larger experiment, run:

```bash
dune exec ./bin/probability_experiment.exe -- 1000
```

Larger experiments require more computation time, particularly for the Rollout strategies. Computation times may vary across computers.

## 9. Installation and Testing Record

### Development Environment Verification

- Tester: Kevin Liu
- Operating system: Ubuntu (WSL2)
- OCaml version: 5.3.0
- Dune version: 3.24.2
- OPAM version: 2.x

The project was successfully built and the automated tests passed in this development environment.

### Independent Installation Verification

A teammate other than the author of this installation guide must verify the instructions using a fresh clone and a fresh OPAM switch.

- Tester: [Teammate name]
- Operating system: [Operating system]
- OCaml version: [OCaml version]
- Result: [Actual installation and testing result]

## 10. Troubleshooting

If OCaml packages are not found, refresh the OPAM environment:

```bash
eval $(opam env)
```

If OUnit2 or another required dependency is missing, run:

```bash
opam install . --deps-only --with-test -y
```

If build problems persist, clean the generated build files and rebuild:

```bash
dune clean
dune build
dune runtest --force
```

Make sure all commands are executed from the project root directory.

## 11. Repository

[Yahtzee Simulator — GitHub](https://github.com/minwoochung/cs3110_team_project)

CS 3110 — Fall 2026

Team 36 MD SKY