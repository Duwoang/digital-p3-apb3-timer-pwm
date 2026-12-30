#!/usr/bin/env python3
"""Plot worst setup slack vs clock period from results/asic/sweep_*.csv (stdlib only)."""
import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "timing_sweep.svg"

SANS = "Inter, 'Segoe UI', Helvetica, Arial, sans-serif"
MONO = "'JetBrains Mono', Consolas, Menlo, monospace"
INK, SUB, MUTED, RULE, SURFACE = "#0F172A", "#475569", "#94A3B8", "#E2E8F0", "#F8FAFC"
BLUE, AMBER, RED_BG = "#1D4ED8", "#B45309", "#FEF2F2"


def load_csv(path):
    rows = []
    with open(path, encoding="utf-8") as f:
        for r in csv.DictReader(f):
            rows.append((float(r["period_ns"]), float(r["slack_reg_out0"]), float(r["slack_reg_out1"])))
    return sorted(rows)


def limits(rows):
    """Shortest swept period without negative slack, for both variants (read from the CSV, not typed in)."""
    p0 = min(p for p, s0, _ in rows if s0 >= 0)
    p1 = min(p for p, _, s1 in rows if s1 >= 0)
    return f"shortest period: {p0:g} → {p1:g} ns ({(p1 / p0 - 1) * 100:.0f}%)".replace("-", "−")


def panel(out, x0, pw, title, rows, x_ticks, y_min, y_max, callout):
    y0, y1 = 88, 258
    px0, px1 = x0 + 48, x0 + pw - 18
    p_min, p_max = rows[0][0], rows[-1][0]
    X = lambda p: px0 + (p - p_min) / (p_max - p_min) * (px1 - px0)
    Y = lambda s: y1 - (s - y_min) / (y_max - y_min) * (y1 - y0)

    out.append(f'<rect x="{x0}" y="66" width="{pw}" height="232" rx="8" fill="#FFFFFF" stroke="{RULE}" stroke-width="1"/>')
    out.append(f'<text x="{x0+16}" y="84" font-family="{SANS}" font-size="11.5" font-weight="600" fill="{INK}">{title}</text>')
    # Violation zone (slack < 0)
    yz = Y(0.0)
    out.append(f'<rect x="{px0}" y="{yz:.1f}" width="{px1-px0}" height="{y1-yz:.1f}" fill="{RED_BG}"/>')
    out.append(f'<line x1="{px0}" y1="{yz:.1f}" x2="{px1}" y2="{yz:.1f}" stroke="#DC2626" stroke-width="1.1" stroke-dasharray="4,3"/>')
    # Y ticks (explicit clean multiples including 0)
    y_ticks = [-4, -2, 0, 2, 4] if (y_max - y_min) <= 10 else [-2, 0, 2, 4, 6, 8, 10]
    for yv in y_ticks:
        yy = Y(yv)
        if yv != 0:
            out.append(f'<line x1="{px0}" y1="{yy:.1f}" x2="{px1}" y2="{yy:.1f}" stroke="{RULE}" stroke-width="0.9"/>')
        out.append(f'<text x="{px0-6}" y="{yy+3.5:.1f}" font-family="{MONO}" font-size="9" fill="{"#DC2626" if yv == 0 else SUB}" text-anchor="end">{yv}</text>')
    # X ticks
    for tv in x_ticks:
        xx = X(tv)
        out.append(f'<line x1="{xx:.1f}" y1="{y1}" x2="{xx:.1f}" y2="{y1+4}" stroke="{SUB}" stroke-width="1"/>')
        out.append(f'<text x="{xx:.1f}" y="{y1+16}" font-family="{MONO}" font-size="9" fill="{SUB}" text-anchor="middle">{tv}</text>')
    out.append(f'<line x1="{px0}" y1="{y1}" x2="{px1}" y2="{y1}" stroke="{SUB}" stroke-width="1.1"/>')
    out.append(f'<line x1="{px0}" y1="{y0}" x2="{px0}" y2="{y1}" stroke="{SUB}" stroke-width="1.1"/>')
    out.append(f'<text x="{x0+14}" y="{(y0+y1)/2:.1f}" font-family="{SANS}" font-size="9" fill="{SUB}" text-anchor="middle" transform="rotate(-90 {x0+14} {(y0+y1)/2:.1f})">Slack (ns)</text>')
    # Lines
    p0 = " ".join(f"{X(p):.1f},{Y(s0):.1f}" for p, s0, _ in rows)
    p1 = " ".join(f"{X(p):.1f},{Y(s1):.1f}" for p, _, s1 in rows)
    out.append(f'<polyline points="{p0}" fill="none" stroke="{AMBER}" stroke-width="2.1" stroke-dasharray="5,3"/>')
    out.append(f'<polyline points="{p1}" fill="none" stroke="{BLUE}" stroke-width="2.3"/>')
    for p, s0, s1 in rows:
        out.append(f'<rect x="{X(p)-2.6:.1f}" y="{Y(s0)-2.6:.1f}" width="5.2" height="5.2" fill="{AMBER}"/>')
        out.append(f'<circle cx="{X(p):.1f}" cy="{Y(s1):.1f}" r="3.0" fill="{BLUE}"/>')
    out.append(f'<text x="{(px0+px1)/2:.1f}" y="{y1+31}" font-family="{SANS}" font-size="9.5" fill="{SUB}" text-anchor="middle">Clock period (ns)</text>')
    out.append(f'<text x="{px0+6}" y="{y0+24}" font-family="{MONO}" font-size="9" font-weight="600" fill="{BLUE}">{callout}</text>')


def main():
    ss = load_csv(ROOT / "results" / "asic" / "sweep_ss_n40C_1v40.csv")
    tt = load_csv(ROOT / "results" / "asic" / "sweep_tt_025C_1v80.csv")
    W, H = 780, 340
    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">',
        f'<rect width="{W}" height="{H}" fill="#FFFFFF"/>',
        f'<text x="28" y="28" font-family="{SANS}" font-size="15" font-weight="bold" fill="{INK}">APB3 Timer/PWM: Setup Slack vs Clock Period (sky130 Pre-Layout)</text>',
        f'<text x="28" y="46" font-family="{SANS}" font-size="10.5" fill="{SUB}">Source: results/asic/sweep_*.csv  ·  registering PRDATA/PSLVERR in SETUP removes in2out path</text>',
        f'<line x1="28" y1="56" x2="{W-28}" y2="56" stroke="{RULE}" stroke-width="1"/>',
    ]
    panel(out, 28, 354, "(a) ss corner (−40 °C, 1.40 V)", ss, [8, 10, 12, 14, 16, 18, 20], -5, 5, limits(ss))
    panel(out, 398, 354, "(b) tt corner (25 °C, 1.80 V)", tt, [2, 4, 6, 8, 10, 14, 20], -2, 11, limits(tt))
    # Shared bottom legend
    yl = 320
    out.append(f'<line x1="150" y1="{yl-3}" x2="176" y2="{yl-3}" stroke="{AMBER}" stroke-width="2.1" stroke-dasharray="5,3"/>')
    out.append(f'<rect x="160.4" y="{yl-5.6}" width="5.2" height="5.2" fill="{AMBER}"/>')
    out.append(f'<text x="184" y="{yl+1}" font-family="{SANS}" font-size="10" fill="{SUB}">REG_OUT = 0 (comb in2out)</text>')
    out.append(f'<line x1="360" y1="{yl-3}" x2="386" y2="{yl-3}" stroke="{BLUE}" stroke-width="2.3"/>')
    out.append(f'<circle cx="373" cy="{yl-3}" r="3.0" fill="{BLUE}"/>')
    out.append(f'<text x="394" y="{yl+1}" font-family="{SANS}" font-size="10" fill="{BLUE}" font-weight="600">REG_OUT = 1 (registered in SETUP)</text>')
    out.append(f'<text x="{W-28}" y="{yl+1}" font-family="{SANS}" font-size="9.5" fill="#DC2626" text-anchor="end">shaded: slack &lt; 0</text>')
    out.append('</svg>\n')
    OUT.write_text("\n".join(out), encoding="utf-8")
    print("wrote", OUT)


if __name__ == "__main__":
    main()
