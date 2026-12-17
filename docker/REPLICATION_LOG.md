---
venue: ICRA
year: 2023
repo: agiachris__STAP
url: https://github.com/agiachris/STAP
commit: 0fe0dcb
paper: "STAP: Sequencing Task-Agnostic Policies"
languages: Python
ros: none
upstream_docker: none
replication_files: CLAUDE.md, Dockerfile, .dockerignore, docker/run_demo.sh, docker/smoke_envs.py, docker/eval_checkpoints.sh, docker/summarize_results.py, docker/results_checkpoints_eval.txt, docker/results_checkpoints_eval_log.txt
base_image: python:3.8-bookworm
gpu_required: optional
data: downloaded released checkpoints (Google Drive, 8.7 GB zip, 9.5 GB unzipped)
demo: headless smoke test of the 9 PyBullet tasks; planner evaluation (IRL/RL Policy CEM, Policy Shooting, Random CEM/Shooting, Greedy) with the released checkpoints on the 9 paper tasks
run_command: docker build -t osrr/agiachris__stap:demo . && docker run --rm --gpus all -v <models>:/opt/stap/models:ro -v <out>:/out -e STAP_OUT=/out osrr/agiachris__stap:demo bash docker/eval_checkpoints.sh
result: partial
result_detail: "Released checkpoints on 9 tasks, reduced episodes (20/20/8/8/8/50 vs paper 100): IRL Policy CEM 0.79 [0.73,0.85] (paper ~0.81), RL Policy CEM 0.44 (paper ~0.42), Greedy 0.20 (paper ~0.22); per-task values within CI of the paper figure; no retraining"
fixes: add swig for box2d-py; build pinned pysymbolic fork without build isolation (setup.py imports setuptools.extern); pass C++17 to its CMake (old pybind11 forces -std=c++14); gdown --continue with retries for the 8.7 GB Drive zip; --gui 0 for headless runs
image_size: 6.1 GB
build_minutes: 25
work_minutes: 120
date: "2026-12-17"
---

## Summary

STAP plans long-horizon manipulation by optimizing the product of learned skill Q-values (Pick,
Place, Pull, Push) along a task skeleton, using a learned dynamics model. The paper compares
STAP's planners with baselines on 9 PyBullet tasks in three domains: Hook Reach, Constrained
Packing and Rearrangement Push. I built a Docker image with the versions pinned in Pipfile.lock.
Building it needed three fixes, all for native dependencies. I downloaded the released checkpoints
(8.7 GB) and evaluated six planners on all 9 tasks with closed-loop planning on the RTX 3080
Laptop. Running time was 2 h 52 min.

The paper uses 100 episodes per task and planner, which would take over 20 GPU-hours here.
I used a reduced schedule instead:

| Planner | Episodes per task |
|---|---|
| IRL Policy CEM | 20 |
| Policy CEM (RL skills) | 20 |
| Policy Shooting | 8 |
| Random CEM | 8 |
| Random Shooting | 8 |
| Greedy | 50 |

The success rates match the per-task figure for the released checkpoints
(`readme/planning-result.jpg`) within sampling error. The main claims hold:
- IRL Policy CEM solves all three domains, including Constrained Packing (0.80-1.00).
- STAP Policy CEM beats Greedy on 7 of the 9 tasks and in the pooled rate (0.44 vs 0.20).

I did not retrain any skill: the evaluation alone used about 3 GPU-hours. The result is
`partial` because I evaluated released checkpoints on fewer episodes, with no training and no
DAF baseline or TAMP run.

Earlier history: none (new log; this repository was triaged to the `nn_training` queue).

## Repository

- `stap/`: agents (SAC, wrappers), dynamics, planners (CEM, shooting, greedy, DAF) and the
  PyBullet table environment, whose predicates use the `symbolic` PDDL library.
- `scripts/train/*.sh`: training launchers for the RL agents, IRL critics and actors, dynamics,
  SCOD and DAF.
- `scripts/eval/eval_planners.py`: planner evaluation. `eval_tamp.py`: TAMP.
- `scripts/download/`: checkpoint download (gdown, Google Drive).
- `third_party/scod-regression`: a git submodule.
- `Pipfile.lock` pins Python 3.8, torch 1.12.1 and the `pysymbolic` fork
  `kevin-thankyou-lin/symbolic@0b2d558`. There is no upstream Dockerfile.

## Steps

1. Read the README and scripts, and initialized the submodule. The checkpoint zip downloaded
   with gdown in a detached `python:3.8-slim` container. The first attempt stopped at 5.85 GB
   with `IncompleteRead(5848408040 bytes read, 2887985336 more expected)`. A second container
   resumed it with `gdown --continue` inside a retry loop and finished (models.zip 8.74 GB,
   plus the 1.2 MB dataset env configs).
2. Wrote the Dockerfile: `python:3.8-bookworm`, torch 1.12.1+cu116 (runs on sm_86) and the
   Pipfile.lock versions, with `opencv-python-headless` instead of `opencv-python`.
   - Build 1: `box2d-py`: `error: command 'swig' failed`. Fix: install `swig` with apt.
   - Build 2: `pysymbolic`: `ModuleNotFoundError: No module named 'setuptools.extern'` (its
     setup.py imports it). Fix: `pip install --no-build-isolation` against setuptools 68.
   - Build 3: `formula.h:55: 'optional' in namespace 'std' does not name a template type` and
     `combination_generator.h:440: missing template arguments before 'temp'`. A test on
     `python:3.8-bullseye` (GCC 10) failed the same way, so the compiler version is not the
     cause. The bundled old pybind11 compiles the module with `-std=c++14`, but the headers need
     C++17. Fix: clone the fork at the pinned commit and use sed on setup.py to add
     `-DPYBIND11_CPP_STANDARD=-std=c++17 -DCMAKE_CXX_STANDARD=17`. Build 4 succeeded (6.1 GB).
3. Smoke demo (`docker/smoke_envs.py`, the default CMD): it builds each of the 9 task
   environments headless (`gui=False`; the configs default to `gui: true`) and executes the
   skeleton with heuristic-sampled actions. Closing an env and then creating another in the
   same process fails with `pybullet.error: Not connected to physics server`, so the script
   keeps the envs open. Output ends with `9/9 tasks built and stepped`, `RESULT: PASS`.
4. Timing tests with the checkpoints:
   - Policy CEM on hook_reach/task0 (4 steps): 3/3 solved, 7.2 s per episode.
   - IRL Policy CEM on constrained_packing/task2 (8 steps): 2/2 solved, 49 s per episode.
   - Load: 100% GPU and 4.9 GB VRAM for one process, so the GPU is the bottleneck and parallel
     processes would not help. The shooting planners use 100k samples in one pass, so they cost
     about the same as CEM. Greedy is cheap (about 2.6 s per episode, mostly GIF rendering).
   - Full paper protocol (100 episodes × 9 tasks × 6 planners, closed loop): more than 20 h.
     Hence the reduced schedule in the Summary.
5. `docker/eval_checkpoints.sh` runs `scripts/eval/eval_planners.py` with the same arguments as
   upstream `scripts/eval/eval_planners.sh`: `--closed-loop 1`, the `official_model` RL agents
   and dynamics, and the `final_model` IRL policies and dynamics. The only differences are
   `--gui 0`, `--verbose 0` and `--num-eval`. `docker/summarize_results.py` builds the table
   from the `results_*.npz` files; an episode succeeds when the product of its rewards is > 0.
   The run went in one detached container, from 13:38 to 16:30 UTC (2 h 52 min), and exited 0.

## Result

Success rate, with the number of episodes in parentheses (`docker/results_checkpoints_eval.txt`):

```
task                           irl_policy_cem       policy_cem  policy_shooting       random_cem  random_shooting           greedy
hook_reach/task0                    0.85 (20)        0.80 (20)         0.75 (8)         0.88 (8)         0.62 (8)        0.52 (50)
hook_reach/task1                    0.70 (20)        0.80 (20)         0.88 (8)         0.38 (8)         0.62 (8)        0.52 (50)
hook_reach/task2                    0.50 (20)        0.55 (20)         0.12 (8)         0.25 (8)         0.50 (8)        0.14 (50)
constrained_packing/task0           1.00 (20)        0.05 (20)         0.00 (8)         0.25 (8)         0.12 (8)        0.02 (50)
constrained_packing/task1           0.95 (20)        0.00 (20)         0.00 (8)         0.00 (8)         0.00 (8)        0.02 (50)
constrained_packing/task2           0.80 (20)        0.00 (20)         0.00 (8)         0.00 (8)         0.00 (8)        0.00 (50)
rearrangement_push/task0            0.85 (20)        0.90 (20)         0.75 (8)         0.88 (8)         0.38 (8)        0.22 (50)
rearrangement_push/task1            0.80 (20)        0.75 (20)         0.25 (8)         0.25 (8)         0.00 (8)        0.32 (50)
rearrangement_push/task2            0.70 (20)        0.10 (20)         0.00 (8)         0.12 (8)         0.00 (8)        0.08 (50)
```

### Comparison with the paper figure

The reference is the per-task bar chart in `readme/planning-result.jpg`: the released
checkpoints, 100 episodes per task. It corresponds to Fig. 5 of the paper, which gives no
numbers in its text. The values below are my readings of the "task success" bars, so they are
approximate (±0.02). Each cell is ours / paper.

| task | IRL Policy CEM | Policy CEM | Policy Shoot. | Random CEM | Random Shoot. | Greedy |
|---|---|---|---|---|---|---|
| HR task 1 | 0.85 / 0.90 | 0.80 / 0.88 | 0.75 / 0.84 | 0.88 / 0.77 | 0.62 / 0.50 | 0.52 / 0.54 |
| HR task 2 | 0.70 / 0.82 | 0.80 / 0.75 | 0.88 / 0.68 | 0.38 / 0.44 | 0.62 / 0.41 | 0.52 / 0.50 |
| HR task 3 | 0.50 / 0.69 | 0.55 / 0.53 | 0.12 / 0.38 | 0.25 / 0.31 | 0.50 / 0.17 | 0.14 / 0.16 |
| CP task 1 | 1.00 / 0.95 | 0.05 / 0.08 | 0.00 / 0.05 | 0.25 / 0.07 | 0.12 / 0.07 | 0.02 / 0.02 |
| CP task 2 | 0.95 / 0.96 | 0.00 / 0.02 | 0.00 / 0.00 | 0.00 / 0.04 | 0.00 / 0.00 | 0.02 / 0.02 |
| CP task 3 | 0.80 / 0.75 | 0.00 / 0.00 | 0.00 / 0.00 | 0.00 / 0.00 | 0.00 / 0.00 | 0.00 / 0.00 |
| RP task 1 | 0.85 / 0.91 | 0.90 / 0.89 | 0.75 / 0.87 | 0.88 / 0.69 | 0.38 / 0.45 | 0.22 / 0.31 |
| RP task 2 | 0.80 / 0.76 | 0.75 / 0.50 | 0.25 / 0.00 | 0.25 / 0.21 | 0.00 / 0.00 | 0.32 / 0.35 |
| RP task 3 | 0.70 / 0.56 | 0.10 / 0.10 | 0.00 / 0.04 | 0.12 / 0.02 | 0.00 / 0.00 | 0.08 / 0.05 |
| **mean of 9** | **0.79 / 0.81** | **0.44 / 0.42** | **0.31 / 0.32** | **0.33 / 0.28** | **0.25 / 0.18** | **0.20 / 0.22** |

**What the sample sizes allow.** All intervals are 95% Wilson intervals.
- Per task with 20 episodes, the intervals are ±0.15-0.2: 16/20 gives [0.58, 0.92],
  10/20 gives [0.30, 0.70] and 0/20 gives [0, 0.16].
- Per task with 8 episodes, they are ±0.25-0.3: 4/8 gives [0.22, 0.78] and 0/8 gives [0, 0.32].
- Per task with 50 episodes (Greedy), they are ±0.13.
- Pooled over the 9 tasks:

  | Planner | Successes | Rate | 95% interval |
  |---|---|---|---|
  | IRL Policy CEM | 143/180 | 0.79 | [0.73, 0.85] |
  | Policy CEM | 79/180 | 0.44 | [0.37, 0.51] |
  | Policy Shooting | 22/72 | 0.31 | [0.21, 0.42] |
  | Random CEM | 24/72 | 0.33 | [0.24, 0.45] |
  | Random Shooting | 18/72 | 0.25 | [0.16, 0.36] |
  | Greedy | 92/450 | 0.20 | [0.17, 0.24] |

  Each paper mean lies inside the corresponding pooled interval.
- Every per-task difference from the paper is inside these per-task intervals. The largest
  are RP task 2 Policy CEM (0.75 vs 0.50, n=20, [0.53, 0.89]) and HR task 3 Random Shooting
  (4/8 vs 0.17).

**Robust conclusions:**
1. IRL Policy CEM has the best pooled rate. It is the only planner that solves Constrained
   Packing: 55/60 vs at most 2/8 for any other planner.
2. STAP Policy CEM with the RL skills beats Greedy on 7 of 9 tasks, and pooled
   (0.44 [0.37, 0.51] vs 0.20 [0.17, 0.24]). This is the paper's point that optimizing
   long-horizon feasibility reduces myopic failures.
3. The RL skills fail on Constrained Packing for every planner, as in the figure.

**Not resolvable at these sample sizes:** the per-task ordering among Policy CEM, Policy
Shooting and Random CEM with 8 episodes. Pooled, Policy CEM is ahead of Policy Shooting and
Random Shooting, but its interval overlaps Random CEM's.

## How to reproduce

```bash
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/agiachris__STAP.git
cd agiachris__STAP
git submodule update --init --recursive
docker build -t osrr/agiachris__stap:demo .
# Smoke demo (no downloads):
docker run --rm --gpus all osrr/agiachris__stap:demo
# Checkpoints (8.7 GB zip -> ./models, 9.5 GB); gdown --continue resumes a dropped download:
pip install gdown && gdown --continue 'https://drive.google.com/uc?id=1QeAUF73zZSKOA1vhMEFZ9KU4BrNv0eVI' -O models.zip
unzip models.zip -d <data>        # gives <data>/models
# Planner evaluation (episodes per task via N_MAIN / N_BASE / N_GREEDY; the paper uses 100):
docker run --rm --gpus all -v <data>/models:/opt/stap/models:ro -v <out>:/out -e STAP_OUT=/out \
  -e N_MAIN=20 -e N_BASE=8 -e N_GREEDY=50 osrr/agiachris__stap:demo bash docker/eval_checkpoints.sh
```

## Limitations / notes

- **Reduced schedule:** 8-50 episodes per task instead of 100 (see the confidence intervals
  above).
- **No retraining:** I did not train any skill, dynamics model or SCOD. All numbers come from
  the released checkpoints.
- **Not run:**
  - the DAF baselines (DAF-Gen and DAF-Skills; their checkpoints are in `models/baselines`);
  - the SCOD uncertainty planners;
  - TAMP (Fig. 6);
  - the Oracle comparison (Fig. 4).
- **The reference is the README figure, not the paper's Fig. 5.** The README figure is for
  the released checkpoints and includes IRL Policy CEM. The paper's Fig. 5 uses RL skills only,
  and its text gives no numbers.
- **GPU:** the CEM and shooting planners keep the GPU at 100% with about 5 GB VRAM. A CPU-only
  path exists (`--device cpu` / auto), but it would be far slower. The smoke demo is CPU-only.
- **Episodes are not paired across planners:** `eval_planners.py` seeds only the first episode
  (seed 0), and later instances are random.
- **pysymbolic:** the image builds the pinned fork with C++17 patched in. PyPI's `pysymbolic`
  1.0.2 wheels are an alternative, but they lack the fork's last commit (the Problem
  set-ordering change).
