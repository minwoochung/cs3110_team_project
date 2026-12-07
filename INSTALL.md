# Yahtzee Simulator — Installation Guide

This guide explains how to install, build, test, and run our Yahtzee Simulator project. All commands should be run from the project root directory unless otherwise specified.

## 1. System Requirements

Our project is written in OCaml and uses Dune for building and OUnit2 for automated testing.

The development environment is:

- **Operating system:** Ubuntu on Windows Subsystem for Linux (WSL2)
- **OCaml:** 5.3.0
- **OPAM:** 2.x
- **Dune:** 3.24.2
- **Testing library:** OUnit2

No external datasets, API keys, or online services are required after installation.

## 2. Download the Project

Open an Ubuntu terminal in WSL2 and clone the repository:

```bash
git clone https://github.com/minwoochung/cs3110_team_project.git
cd cs3110_team_project
```

If using the submitted `source.zip`, extract it and open the extracted project directory instead.

All remaining commands should be run from this directory.

## 3. Install OCaml and Dependencies

Install the required Ubuntu packages:

```bash
sudo apt update
sudo apt install -y opam build-essential m4 pkg-config git unzip
```

Initialize OPAM if it has not already been initialized:

```bash
opam init
eval $(opam env)
```

Create a fresh local OPAM switch using OCaml 5.3.0:

```bash
opam switch create . ocaml-base-compiler.5.3.0
eval $(opam env)
```

Install the project dependencies, including OUnit2 for testing:

```bash
opam install . --deps-only --with-test -y
```

Confirm the installed versions:

```bash
ocaml -version
dune --version
```

## 4. Build the Project

Build the entire project:

```bash
dune build
```

The build should complete without errors.

## 5. Run Automated Tests

Run all registered tests:

```bash
dune runtest --force
```

The tests cover dice operations, scoring rules, game progression, baseline bots, the expert bot, probability calculations, the simulator, tournament execution, CSV export, and terminal UI.

In our final development run, all 141 tests across nine test suites passed.

## 6. Play Yahtzee

Start the interactive game:

```bash
dune exec ./bin/main.exe
```

Choose a bot opponent from the menu:

```text
1. Random
2. Greedy
3. Expert (Upper-Bonus Chaser)
```

During each turn, enter dice positions such as `1 3` to keep the first and third dice and reroll the others. Enter `none` to reroll all five dice, `card` to view the scorecard, or `score` to select a scoring category.

Each player can roll up to three times per turn. The game ends when both players have completed all 13 scoring categories. The program then displays the final scores and winner.

## 7. Run a Tournament

Run the tournament demonstration:

```bash
dune exec ./bin/tournament_demo.exe
```

This runs 1,000 games using a starting seed of 42 with three baseline strategies: Random, Greedy, and Keep-Most-Common.

The program displays each bot's mean score, median score, standard deviation, upper bonus rate, Yahtzee rate, number of wins, and win rate.

It also generates `tournament_results.csv` in the project root directory. The CSV file contains the same statistics printed in the terminal and can be opened in Excel, R, or Python for further analysis.

Running the tournament again with the same code, bot order, and seed produces identical results.

## 8. Run Probability-Based Strategy Experiments

To compare the performance and computational cost of different strategies, run:

```bash
dune exec ./bin/probability_experiment.exe -- 200
```

This runs 200 solo games per strategy using a fixed starting seed of 42. It compares baseline strategies, expert strategies, Expectimax, and Rollout bots.

The program reports average scores, standard deviations, upper bonus rates, and computation times. It also compares the computational cost of different probability calculation methods.

For a larger experiment, replace `200` with `1000`. Larger experiments require more computation time.

## 9. Installation Test Record

**Tester:** Kevin Liu

**Operating system:** Ubuntu (WSL2)

**OCaml version:** 5.3.0

**Dune version:** 3.24.2

**Results:** Kevin successfully built the project and ran all 141 automated tests. He also ran the 1,000-game tournament and verified that the CSV output matched the terminal results.

**Issues and fixes:** No failures were observed during the final development build, automated tests, or tournament run.

**Independent installation verification:** A separate team member must verify the instructions using a fresh clone and a fresh OPAM switch if Kevin is the author of this guide. The tester's name, operating system, OCaml version, and actual results must be recorded here before submission.