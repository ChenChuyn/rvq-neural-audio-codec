"""Chuyển log huấn luyện runs/C*.log (dòng "step nq=.. loss=.. l1=.. mel=.. commit=.. Ns") thành results/codec_log.csv.
python log_to_csv.py runs/C16.log runs/C32.log runs/C64.log --out ../../results/codec_log.csv"""
import argparse, csv, os, re

PAT = re.compile(r"^(\d+) nq=(\d+) loss=([\d.]+) l1=([\d.]+) mel=([\d.]+) commit=([\d.]+)")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("logs", nargs="+")
    p.add_argument("--out", default="results/codec_log.csv")
    a = p.parse_args()
    rows = []
    for f in a.logs:
        C = int(re.search(r"C(\d+)", os.path.basename(f)).group(1))
        for line in open(f, encoding="utf-8", errors="replace"):
            m = PAT.match(line)
            if m:
                s, nq, *v = m.groups()
                rows.append([C, int(s), int(nq)] + [float(x) for x in v])
    assert rows, "không đọc được dòng log nào"
    with open(a.out, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["C", "step", "nq", "loss", "l1", "mel", "commit"])
        w.writerows(rows)
    print(f"{len(rows)} dòng -> {a.out}")


if __name__ == "__main__":
    main()
