# -*- coding: utf-8 -*-
"""Compare an engine's results against test/reference/structural-cases.json.

Usage
  python3 verify.py --selftest
        compares the JSON against refdata.py, which holds the same quantities.
        A case that refdata.py COMPUTES is a second computation and this is a
        real check; a case it still restates as a literal is only a check that
        the two files have not drifted apart. Which is which is visible in
        refdata.py: a function that returns constants is a mirror, and its
        docstring must not call it a solver.
        It also cross-checks each closed-form twin (*_closed_form) against its
        stiffness value at the stated tolerance - that pair IS a second
        computation, and it is the model the rest should follow.
  python3 verify.py --actual results.json
        results.json = {"C01": {"R_A": 25.0, ...}, "C02": {...}, ...}
        (what the engine under test produced)
  python3 verify.py --json --actual results.json   -> machine-readable summary

Pass rule: abs(actual - ref) <= tol * max(1, abs(ref)), tol from the quantity
(default 1e-9). A failure always names case and quantity.
"""
import json, sys, math, argparse, os

def load_ref(path):
    with open(path) as f: return json.load(f)

def close(ref, act, tol):
    if act is None: return False, None
    return abs(act-ref) <= tol*max(1.0, abs(ref)), abs(act-ref)

def main():
    ap=argparse.ArgumentParser()
    here = os.path.dirname(os.path.abspath(__file__))
    default_ref = "test/reference/structural-cases.json"
    if not os.path.exists(default_ref):
        alt = os.path.join(here, "structural-cases.json")
        if os.path.exists(alt):
            default_ref = alt
    ap.add_argument("--ref", default=default_ref)
    ap.add_argument("--actual")
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--json", action="store_true")
    a=ap.parse_args()
    ref=load_ref(a.ref)
    actual={}
    if a.selftest:
        sys.path.insert(0, ".")
        import refdata
        for c in ref["cases"]:
            fn=getattr(refdata, "c%d"%int(c["id"][1:]))
            actual[c["id"]]={q["name"]: q["value"] for q in fn()}
    elif a.actual:
        actual=json.load(open(a.actual))
    else:
        ap.error("give --selftest or --actual FILE")

    rows=[]; fails=[]
    for c in ref["cases"]:
        got=actual.get(c["id"], {})
        for q in c["quantities"]:
            ok,diff=close(q["value"], got.get(q["name"]), q["tol"])
            rows.append(dict(case=c["id"], quantity=q["name"], unit=q["unit"],
                             expected=q["value"], actual=got.get(q["name"]),
                             diff=diff, tol=q["tol"], ok=ok))
            if not ok:
                fails.append("%s.%s" % (c["id"], q["name"]))
    # closed-form twins
    twins=[]
    for c in ref["cases"]:
        by={q["name"]: q for q in c["quantities"]}
        for q in c["quantities"]:
            base=None
            if q["name"].endswith("_closed_form"): base=q["name"][:-len("_closed_form")]
            elif q["name"].startswith("integral_"): base=q["name"][len("integral_"):]
            elif q["name"].startswith("stiff_"): base=q["name"][len("stiff_"):]
            if base:
                if base in by:
                    ok,diff=close(by[base]["value"], q["value"], q["tol"])
                    twins.append(dict(case=c["id"], pair="%s vs %s"%(base,q["name"]),
                                      stiffness=by[base]["value"], closed_form=q["value"],
                                      diff=diff, tol=q["tol"], ok=ok))
                    if not ok: fails.append("%s.%s(closed-form twin)"%(c["id"],base))
    rej=[]
    if isinstance(actual.get("rejects"), dict):
        for rc in ref.get("reject_cases", []):
            got=actual["rejects"].get(rc["id"])
            ok = (got is True)
            rej.append(dict(id=rc["id"], case=rc["case"], input=rc["input"], got=got, ok=ok))
            if not ok: fails.append("%s(%s) not rejected" % (rc["id"], rc["case"]))
    # Does a case that says it computes actually compute? A literal restated
    # from this file equals the computed value to the last digit, so the pass
    # rule above cannot tell the two apart. Nudging the load can: a computed
    # answer moves, a copied one does not, however it is written.
    computed=[]
    if a.selftest:
        declared=getattr(refdata,"COMPUTED",set())
        for cid in sorted(declared):
            fn=getattr(refdata,"c%d"%int(cid[1:]))
            try:
                base={q["name"]:q["value"] for q in fn()}
                moved={q["name"]:q["value"] for q in fn(p=0.01)}
            except TypeError:
                computed.append(dict(case=cid, ok=False,
                    note="the case takes no perturbation: it cannot show that it computes"))
                fails.append("%s(declares computed, cannot be perturbed)"%cid)
                continue
            moves=sum(1 for k,v in base.items()
                      if k in moved and abs(moved[k]-v) > 1e-9*max(1.0,abs(v)))
            ok = moves > 0
            computed.append(dict(case=cid, moved=moves, of=len(base), ok=ok))
            if not ok:
                fails.append("%s(declares computed, nothing moved when the load was nudged)"%cid)

    # Does every quantity in a computed case actually move? The case-level guard
    # above only asks whether SOMETHING moved, so a quantity that is a typed
    # constant hides inside a case that is otherwise alive - seven of them did,
    # in C10 and C11. The exceptions live in refdata.STILL with a reason each.
    stills=[]
    if a.selftest:
        declared=getattr(refdata,"COMPUTED",set())
        why=getattr(refdata,"STILL",{})
        for cid in sorted(declared):
            fn=getattr(refdata,"c%d"%int(cid[1:]))
            try:
                base={q["name"]:q["value"] for q in fn()}
                nudged={q["name"]:q["value"] for q in fn(p=0.01)}
            except TypeError:
                continue
            named=why.get(cid,{})
            for k, v in base.items():
                if k not in nudged:
                    continue
                moved = abs(nudged[k]-v) > 1e-12*max(1.0,abs(v))
                if not moved and k not in named:
                    stills.append(dict(case=cid, ok=False))
                    fails.append("%s.%s(did not move when the load was nudged, and no STILL reason)"
                                 % (cid, k))
                elif moved and k in named:
                    stills.append(dict(case=cid, ok=False))
                    fails.append("%s.%s(is in STILL but moves now: remove the entry)" % (cid, k))
                else:
                    stills.append(dict(case=cid, ok=True))
            for k in named:
                if not str(named[k]).strip():
                    fails.append("%s.%s(STILL entry has no reason)" % (cid, k))

    # Does every tolerance looser than the default say where it came from? A
    # number allowed to be 1e-4 off with nothing behind it is not a tolerance,
    # it is a cover - so the source is a field that gets read, not a comment.
    unsourced=[]
    for c in ref["cases"]:
        for qq in c["quantities"]:
            if qq["tol"] > 1e-9:
                src = (qq.get("source") or "").strip()
                if ".md" not in src:
                    unsourced.append(dict(case=c["id"], ok=False))
                    fails.append("%s.%s(tolerance %g carries no source naming a document)"
                                 % (c["id"], qq["name"], qq["tol"]))
                else:
                    unsourced.append(dict(case=c["id"], ok=True))

    # Is any tolerance written down twice? The reference keeps it, refdata.py
    # must not. Two homes for one number means two verdicts the first time one
    # of them is edited.
    dupes=[]
    if a.selftest:
        for cid in sorted(getattr(refdata,"CASES",{})):
            carried=[qq["name"] for qq in refdata.CASES[cid]()
                     if set(qq) - {"name","value","unit"}]
            if carried:
                dupes.append(dict(case=cid, ok=False, of=len(carried)))
                fails.append("%s(%d of its quantities carry a tolerance of their own, e.g. %s: "
                             "the tolerance lives in structural-cases.json)"
                             % (cid, len(carried), ", ".join(carried[:3])))

    # Does a case that does NOT compute say why? A literal case used to print a
    # row of PASS with nothing to distinguish it from a computed one, so the
    # count of what the file actually checks was invisible. Silence is a failure
    # here now, and so is a stale reason on a case that has since been converted.
    literal=[]
    if a.selftest:
        declared=getattr(refdata,"COMPUTED",set())
        why=getattr(refdata,"NOT_COMPUTED",{})
        kinds=("capability","route","not-converted")
        for c in ref["cases"]:
            cid=c["id"]
            if cid in declared:
                if cid in why:
                    literal.append(dict(case=cid, ok=False, kind=why[cid][0],
                                        reason="computes now, but still carries a not-computed reason"))
                    fails.append("%s(computes, but still carries a not-computed reason)"%cid)
                continue
            entry=why.get(cid)
            if not entry:
                literal.append(dict(case=cid, ok=False, kind=None, reason=None))
                fails.append("%s(does not compute and gives no reason)"%cid)
                continue
            kind, reason = entry if isinstance(entry,(tuple,list)) else ("unspecified", entry)
            # 'not-converted' is a temporary label: it counts as a failure so the
            # number in the summary matches the name in FAILED
            if kind not in kinds:
                ok = False
                fails.append("%s(does not compute, reason kind %r is not one of %s)"%(cid,kind,", ".join(kinds)))
            elif kind == "not-converted":
                ok = False
                fails.append("%s(does not compute and is labelled not-converted: convert it, or say what blocks it)"%cid)
            else:
                ok = True
            literal.append(dict(case=cid, ok=ok, kind=kind, reason=reason))

    # One derivation for both numbers. nfail IS the length of the FAILED list and
    # npass is what is left of the checks made, so the summary and the list under
    # it cannot disagree - which they did once, when a failing twin was named in
    # FAILED but never counted and the summary read "0 failed".
    total_checks = (len(rows) + len(rej) + len(computed) + len(literal)
                    + len(dupes) + len(twins) + len(unsourced) + len(stills))
    nfail = len(fails)
    npass = total_checks - nfail
    if nfail < 0 or npass + nfail != total_checks:
        print("INTERNAL: %d checks made, %d passed + %d failed do not add up"
              % (total_checks, npass, nfail))
        return 2
    if a.json:
        print(json.dumps(dict(passed=npass, failed=nfail, total=total_checks,
                              failures=fails, rows=rows, twins=twins, rejects=rej,
                              computed=computed, literal=literal, duplicate_tolerances=dupes,
                              sourced_tolerances=unsourced), indent=1))
    else:
        print("%-4s %-34s %20s %20s %12s  %s" % ("case","quantity","expected","actual","diff","result"))
        for r in rows:
            act = "None" if r["actual"] is None else "%.10g"%r["actual"]
            dif = "" if r["diff"] is None else "%.3e"%r["diff"]
            print("%-4s %-34s %20.10g %20s %12s  %s" % (r["case"], r["quantity"], r["expected"], act, dif,
                                                        "PASS" if r["ok"] else "FAIL"))
        if twins:
            print("\nclosed-form vs stiffness cross-checks")
            for t in twins:
                print("%-4s %-52s %12s %12s  %s" % (t["case"], t["pair"],
                      "%.8g"%t["stiffness"], "%.8g"%t["closed_form"], "PASS" if t["ok"] else "FAIL"))
        if rej:
            print("\nrejection tests")
            for t in rej:
                print("%-4s %-56s %s" % (t["id"], t["input"][:56], "PASS" if t["ok"] else "FAIL"))
        if computed:
            print("\ncomputed, not restated (the load was nudged and the answer moved)")
            for t in computed:
                print("%-4s %s" % (t["case"],
                      "%d of %d quantities moved" % (t["moved"], t["of"]) if t["ok"]
                      else "NOTHING MOVED - %s" % t.get("note", "this case is a copy")))
        if literal:
            print("\ndoes not compute, and says why")
            for t in literal:
                print("%-4s %-14s %s" % (t["case"], t["kind"] or "-",
                      t["reason"] or "NO REASON GIVEN"))
        # the label lists every category the number counts: it used to say
        # "(quantities + rejection tests)" while the total also counted the
        # closed-form pairs, the not-computed rows and the tolerance sources
        parts = [("%d quantities" % len(rows))]
        if rej:
            parts.append("%d rejection tests" % len(rej))
        if twins:
            parts.append("%d closed-form pairs" % len(twins))
        if computed:
            parts.append("%d computed rows" % len(computed))
        if literal:
            parts.append("%d not-computed rows" % len(literal))
        if dupes:
            parts.append("%d duplicate-tolerance rows" % len(dupes))
        if unsourced:
            parts.append("%d tolerance sources" % len(unsourced))
        if stills:
            parts.append("%d quantity-movement rows" % len(stills))
        print("\n%d checks (%s): %d passed, %d failed"
              % (total_checks, " + ".join(parts), npass, nfail))
        if fails:
            print("FAILED: " + ", ".join(fails))
            print("(each name is case.quantity; compare that single quantity, not the whole case)")
    return 0 if nfail==0 else 1

if __name__=="__main__":
    sys.exit(main())
