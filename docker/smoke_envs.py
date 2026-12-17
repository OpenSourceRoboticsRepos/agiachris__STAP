"""Smoke test: build each of the 9 STAP evaluation tasks headless and execute the
task's action skeleton once with heuristic-sampled actions (no learned models)."""
import sys

import numpy as np

from stap import envs

TASKS = [f"{d}/task{i}" for d in ("hook_reach", "constrained_packing", "rearrangement_push") for i in range(3)]


def main() -> int:
    ok = 0
    for task in TASKS:
        env = envs.EnvFactory(config=f"configs/pybullet/envs/official/sim_domains/{task}.yaml")(gui=False)
        env.reset(seed=0)
        rewards = []
        for primitive in env.action_skeleton:
            env.set_primitive(primitive)
            _, reward, _, _, _ = env.step(primitive.sample())
            rewards.append(reward)
        print(f"[demo] {task}: skeleton={[str(p) for p in env.action_skeleton]} rewards={np.round(rewards, 2).tolist()}")
        ok += 1
    print(f"[demo] {ok}/{len(TASKS)} tasks built and stepped")
    print("[demo] RESULT:", "PASS" if ok == len(TASKS) else "FAIL")
    return 0 if ok == len(TASKS) else 1


if __name__ == "__main__":
    sys.exit(main())
