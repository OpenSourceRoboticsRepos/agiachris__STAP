# CLAUDE.md

## What this is
STAP (Sequencing Task-Agnostic Policies, ICRA 2023): long-horizon manipulation planning by
optimizing the product of learned skill Q-values (Pick, Place, Pull, Push) over a task's
action skeleton, with a learned latent dynamics model. PyBullet tabletop environment
(Franka Panda), PyTorch 1.12.

## Layout
- `stap/` - package: `agents/` (SAC, policies, oracle/random/Gaussian wrappers), `dynamics/`,
  `planners/` (CEM, shooting, greedy, DAF; `utils.py` has open/closed-loop planning),
  `envs/pybullet/` (table env, primitives, predicates using `symbolic` PDDL), `trainers/`.
- `scripts/train/*.sh` - training launchers (RL agents, IRL values/policies, dynamics, SCOD, DAF).
- `scripts/eval/eval_planners.py` (+ `.sh`) - planner evaluation, `eval_tamp.py` - TAMP.
- `configs/pybullet/` - env (`envs/official/sim_domains/<domain>/task<k>.yaml`), planner,
  agent, trainer configs. 9 evaluation tasks: hook_reach, constrained_packing,
  rearrangement_push x task0-2.
- `third_party/scod-regression` - git submodule (SCOD uncertainty).

## Build / run (Docker)
- `docker build -t osrr/agiachris__stap:demo .` (needs the submodule checked out).
- Default `docker run --rm --gpus all osrr/agiachris__stap:demo`: `docker/run_demo.sh` builds
  the 9 tasks headless and executes each action skeleton with heuristic actions
  (`[demo] RESULT: PASS`). No downloads.
- Planner evaluation with released checkpoints (`scripts/download/download_checkpoints.sh`,
  8.7 GB zip, 9.5 GB unzipped) mounted at `/opt/stap/models`:
  `docker run --rm --gpus all -v <models>:/opt/stap/models:ro -v <out>:/out -e STAP_OUT=/out
  osrr/agiachris__stap:demo bash docker/eval_checkpoints.sh` (env `N_MAIN`, `N_BASE`,
  `N_GREEDY` = episodes per task); `docker/summarize_results.py` prints the success table.
- Env configs default to `gui: true`; pass `--gui 0` headless.

## Docker notes
- Base `python:3.8-bookworm`; torch 1.12.1+cu116 (works on sm_86); versions from Pipfile.lock.
- box2d-py needs `swig`. The pinned `pysymbolic` fork needs `--no-build-isolation`
  (setup.py imports `setuptools.extern`) and C++17 passed to CMake (its pybind11 defaults
  to `-std=c++14`); patched with sed inside the Dockerfile.
- One CEM/shooting planner process uses ~5 GB VRAM and 100% GPU; closed-loop planning costs
  ~7 s per episode on 4-step tasks and ~50 s on 8-step tasks (RTX 3080 Laptop).
- Calling `env.close()` and then creating another env in the same process fails
  ("Not connected to physics server").
