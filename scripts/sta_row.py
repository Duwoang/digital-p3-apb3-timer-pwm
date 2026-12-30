"""Print one summary row from a scripts/sta.tcl log. Usage: sta_row.py <name> <log> <netlist>
Exit 0: target met, 1: negative slack, 2: flow problem (missing constraint, warning, error)."""
import re
import sys

name, path, netlist = sys.argv[1:4]
text = open(path, encoding="utf-8", errors="replace").read()
net = open(netlist, encoding="utf-8").read()
worst = [float(x) for x in re.findall(r"worst slack\s+(-?[\d.]+)", text)]
setup = re.search(r"== check_setup[^\n]*\n(.*?)== end check_setup", text, re.S)

# Outputs tied to a constant (conb cell) have no timing path; they are the only unconstrained endpoints accepted.
const_nets = set(re.findall(r"\.(?:HI|LO)\((\S+?)\)", net))
tied = {x for a, x in re.findall(r"\.A\((\S+?)\),\s*\.X\((\S+?)\)", net) if a in const_nets} | const_nets
issues = []
if len(worst) < 2 or setup is None:
    issues.append("STA did not finish")
else:
    lines = [ln.strip() for ln in setup.group(1).splitlines() if ln.strip()]
    ends = [ln for ln in lines if not ln.startswith("Warning")]
    other = [ln for ln in lines if ln.startswith("Warning") and "unconstrained endpoint" not in ln]
    missing = [e for e in ends if e not in tied]
    if missing or other:
        issues.append("check_setup: " + ", ".join((other + missing)[:3]))
rest = text.replace(setup.group(1), "") if setup else text
issues += [ln[:90] for ln in rest.splitlines() if re.match(r"(Error|Warning)", ln)][:2]


def group(g):
    block = re.search(rf"== PATH setup {g}\n(.*?)(?=\n== )", text, re.S)
    m = re.findall(r"(-?[\d.]+)\s+slack", block.group(1)) if block else []
    return f"{float(m[-1]):8.3f}" if m else "       -"


s, h = (worst + [float("nan")] * 2)[:2]
cols = " ".join(group(g) for g in ("in2reg", "reg2reg", "reg2out", "in2out"))
print(f"{name:6} {s:8.3f} {h:8.3f} | {cols}" + "".join(f"\n       ! {i}" for i in issues))
sys.exit(2 if issues else (0 if s >= 0 and h >= 0 else 1))
