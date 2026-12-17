#!/bin/bash
# Evaluate the STAP planners on the 9 paper tasks with the released checkpoints
# (scripts/download/download_checkpoints.sh -> ./models, mounted at /opt/stap/models).
# Episodes per task: N_MAIN for IRL Policy CEM and Policy CEM, N_BASE for the other
# sampling planners, N_GREEDY for Greedy (the paper uses 100 for all).
# Results: ${STAP_OUT}/planning/<domain>/<task>/<planner>/results_*.npz + summary table.
set -e
cd "$(dirname "$0")/.."
OUT="${STAP_OUT:?set STAP_OUT to a writable directory}"
N_MAIN="${N_MAIN:-20}"; N_BASE="${N_BASE:-10}"; N_GREEDY="${N_GREEDY:-100}"
TASKS="hook_reach/task0 hook_reach/task1 hook_reach/task2 constrained_packing/task0 constrained_packing/task1 constrained_packing/task2 rearrangement_push/task0 rearrangement_push/task1 rearrangement_push/task2"
RL="models/agents_rl"; RLD="models/dynamics_rl/pick_place_pull_push_dynamics/official_model.pt"
IRL="models/policies_irl"; IRLD="models/dynamics_irl/pick_place_pull_push_dynamics/final_model.pt"

run() {  # planner policy_dir ckpt_name dynamics n
  for task in $TASKS; do
    if [ "$5" -eq 0 ]; then continue; fi
    echo "[eval] $(date +%T) $1 $task n=$5"
    python scripts/eval/eval_planners.py \
      --planner-config "configs/pybullet/planners/$1.yaml" \
      --env-config "configs/pybullet/envs/official/sim_domains/$task.yaml" \
      --policy-checkpoints "$2/pick/$3.pt" "$2/place/$3.pt" "$2/pull/$3.pt" "$2/push/$3.pt" \
      --dynamics-checkpoint "$4" --seed 0 --gui 0 --closed-loop 1 --verbose 0 \
      --num-eval "$5" --path "$OUT/planning/$task" 2>&1 | grep "^Successes"
  done
}

run greedy "$RL" official_model "$RLD" "$N_GREEDY"
run irl_policy_cem "$IRL" final_model "$IRLD" "$N_MAIN"
run policy_cem "$RL" official_model "$RLD" "$N_MAIN"
run policy_shooting "$RL" official_model "$RLD" "$N_BASE"
run random_cem "$RL" official_model "$RLD" "$N_BASE"
run random_shooting "$RL" official_model "$RLD" "$N_BASE"
echo "[eval] $(date +%T) done"
python docker/summarize_results.py "$OUT/planning"
