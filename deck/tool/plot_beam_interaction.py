"""Draw the two curves of beam_interaction.dart from the CSV the engine wrote.

    dart run tool/beam_interaction_points.dart > /tmp/curves.csv
    python3 tool/plot_beam_interaction.py /tmp/curves.csv /tmp/curves.png

The numbers are the engine's; this file only puts them on axes. It draws the
shape and the marked points so a person can look at them, and it is not the
app's chart: the app's chart is a painter in Flutter and takes the same numbers
from the same functions.
"""
import csv
import sys

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402


def read(path):
    series = {}
    with open(path, newline="") as f:
        for row in csv.DictReader(f):
            series.setdefault(row["curve"], []).append(
                (float(row["x"]), float(row["y"]))
            )
    return series


def main(src, dst):
    s = read(src)
    for name in ("flexure", "shear"):
        if name not in s or len(s[name]) < 2:
            raise SystemExit("the CSV has no %s curve: %s" % (name, src))

    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(12, 4.6), dpi=160)

    xs = [p[0] for p in s["flexure"]]
    ys = [p[1] for p in s["flexure"]]
    ax1.plot(xs, ys, color="#1565C0", lw=2, label="Mu from the steel in it")
    for name, label, colour in (
        ("minsteel", "As,min", "#2E7D32"),
        ("full", "x = d", "#C62828"),
    ):
        if name in s:
            ax1.plot([s[name][0][0]], [s[name][0][1]], "o", color=colour, label=label)
    ax1.set_xlabel("As, mm2")
    ax1.set_ylabel("Mu, kN.m")
    ax1.set_title("flexure: the moment the steel carries")
    ax1.grid(alpha=0.3)
    ax1.legend()

    xs = [p[0] for p in s["shear"]]
    ys = [p[1] for p in s["shear"]]
    ax2.plot(xs, ys, color="#1565C0", lw=2, label="capacity at a spacing")
    if "concrete" in s:
        ax2.axhline(s["concrete"][0][1], color="#2E7D32", ls="--",
                    label="the concrete alone")
    if "ceiling" in s:
        ax2.axhline(s["ceiling"][0][1], color="#C62828", ls="--",
                    label="the ceiling, Eq 4-27")
    ax2.set_xlabel("stirrup spacing, mm")
    ax2.set_ylabel("shear, kN")
    ax2.set_title("shear: concrete plus stirrups, held to the ceiling")
    ax2.grid(alpha=0.3)
    ax2.legend()

    fig.tight_layout()
    fig.savefig(dst)
    print(dst)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    main(sys.argv[1], sys.argv[2])
