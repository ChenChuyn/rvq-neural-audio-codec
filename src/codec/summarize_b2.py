"""Tổng hợp hai lần chạy B2. Chạy từ gốc repo sau các lệnh trong notes/B.md."""
import csv
from pathlib import Path

from log_to_csv import PAT


def main():
    runs = Path("runs")
    with (runs / "B2-delay.csv").open(encoding="utf-8") as f:
        delay = {row["run"]: row for row in csv.DictReader(f)}

    rows = []
    for run, lf in [("B2a", 1), ("B2b", 0)]:
        losses = {}
        for line in (runs / f"{run}.log").read_text(encoding="utf-8").splitlines():
            match = PAT.match(line)
            if match:
                step, _, _, l1, mel, _ = match.groups()
                losses[int(step)] = (l1, mel)
        timing = (runs / f"{run}.seconds").read_text().strip()
        metrics = delay[run]
        first_l1, first_mel = losses[1]
        last_l1, last_mel = losses[300]
        rows.append({
            "run": run, "C": 16, "n_q": 0, "batch_size": 8, "seed": 0,
            "lt": 1, "lf": lf, "steps": 300,
            "l1_first": first_l1, "l1_last": last_l1,
            "mel_first": first_mel, "mel_last": last_mel,
            "train_seconds": timing, "n_files": 5,
            "snr_raw_db": metrics["snr_raw"], "snr_aligned_db": metrics["snr_aligned"],
            "lag_median_samples": metrics["lag_median"], "corr_mean": metrics["corr_mean"],
        })

    with Path("results/diag_local.csv").open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=rows[0].keys(), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


if __name__ == "__main__":
    main()
