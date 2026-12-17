"""Summarize STAP planning results (results_*.npz) into a success-rate table."""
import pathlib
import sys

import numpy as np

PLANNERS = ["irl_policy_cem", "policy_cem", "policy_shooting", "random_cem", "random_shooting", "greedy"]
TASKS = [f"{d}/task{i}" for d in ("hook_reach", "constrained_packing", "rearrangement_push") for i in range(3)]


def main(root: pathlib.Path) -> None:
    print("task".ljust(28) + "".join(p.rjust(17) for p in PLANNERS))
    for task in TASKS:
        row = task.ljust(28)
        for planner in PLANNERS:
            files = list((root / task / planner).glob("results_*.npz"))
            if not files:
                row += "-".rjust(17)
                continue
            succ = [float(np.prod(np.load(f, allow_pickle=True)["rewards"]) > 0) for f in files]
            row += f"{np.mean(succ):.2f} ({len(succ)})".rjust(17)
        print(row)


if __name__ == "__main__":
    main(pathlib.Path(sys.argv[1]))
