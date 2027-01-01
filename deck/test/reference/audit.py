# -*- coding: utf-8 -*-
"""Audit the reference JSON three ways:

1. every number must be reproducible from refdata.py (catches a stale JSON),
2. global statics per case (sum of reactions = total load),
3. every quantity that has a second, independent value for the same physical
   number (a `stiff_*` twin, a `*_closed_form` twin, an `integral_*` twin) must
   agree with it inside the declared tolerance AND carry the same sign,
4. quantities that are exact by construction (a hinge moment, a crown thrust,
   the area under an influence line against the Case 6 response) are checked
   against their exact value.

Exit code 0 = clean."""
import json, sys, math, os
import refdata

_here = os.path.dirname(os.path.abspath(__file__))
REF = "test/reference/structural-cases.json"
if not os.path.exists(REF):
    _alt = os.path.join(_here, "structural-cases.json")
    if os.path.exists(_alt):
        REF = _alt

def main():
    d = json.load(open(REF)); bad = []
    by = {}
    for c in d["cases"]:
        got = {q["name"]: q["value"] for q in getattr(refdata, "c%d" % int(c["id"][1:]))()}
        by[c["id"]] = {q["name"]: q for q in c["quantities"]}
        # ---- 1. reproducibility
        for q in c["quantities"]:
            v = got.get(q["name"])
            if v is None:
                bad.append("%s.%s missing from the generator" % (c["id"], q["name"])); continue
            # The threshold sits on the noise floor, measured and not guessed.
            # Regenerating this file from refdata on 1 Jan 2027 moved 129 of
            # 221 values by up to 2.3e-11 relative - a different summation
            # order in double precision, with the same number to ten
            # significant digits. At 1e-12 this check was red on arithmetic
            # noise every time refdata was touched, and a guard that cries on
            # noise teaches its reader to skip it, which is how a real change
            # gets through. 1e-9 is 43x that measured floor and still catches
            # any engineering change; the proof is in the commit that raised
            # it: a value moved by 1e-6 relative is still named here.
            if abs(v - q["value"]) > 1e-9 * max(1.0, abs(q["value"])):
                bad.append("%s.%s stale: json %.12g generator %.12g" % (c["id"], q["name"], q["value"], v))
        # ---- 3. twin agreement (value and sign)
        for q in c["quantities"]:
            base = None
            if q["name"].startswith("stiff_"):        base = q["name"][6:]
            elif q["name"].endswith("_closed_form"):  base = q["name"][:-12]
            elif q["name"].startswith("integral_"):   base = q["name"][9:]
            if not base or base not in by[c["id"]]:
                continue
            t = by[c["id"]][base]
            lim = 1.5 * max(q["tol"], t["tol"]) * max(1.0, abs(t["value"]))
            dev = abs(q["value"] - t["value"])
            if dev > lim:
                bad.append("%s: %s %.12g vs %s %.12g differ by %.3g > %.3g"
                           % (c["id"], q["name"], q["value"], base, t["value"], dev, lim))
            elif (abs(q["value"]) > 10 * q["tol"] and abs(t["value"]) > 10 * t["tol"]
                  and (q["value"] > 0) != (t["value"] > 0)):
                bad.append("%s: %s %.12g and %s %.12g have opposite signs"
                           % (c["id"], q["name"], q["value"], base, t["value"]))

    # ---- 2. statics
    stat = [("C01", ["R_A", "R_B"], 50.0), ("C02", ["R_A", "R_B"], 60.0),
            ("C06", ["R_A", "R_B", "R_C"], 120.0), ("C07", ["R_A", "R_B"], 60.0),
            ("C15", ["R_A", "R_B", "R_C"], 150.0), ("C16", ["R_Ay", "R_Dy"], 144.0), ("C19", ["R_Ay", "R_By"], 30.0),
            ("C12", ["combined_R_Ay", "combined_R_Ey"], 120.0)]
    for cid, names, total in stat:
        s = sum(by[cid][nm]["value"] for nm in names)
        ok = abs(s - total) <= 1e-9 * max(1, total)
        print("%-4s sum %-28s = %12.6f  expected %10.3f  %s"
              % (cid, ",".join(names), s, total, "OK" if ok else "MISMATCH"))
        if not ok:
            bad.append("%s statics: %.6f != %.3f" % (cid, s, total))

    # ---- 4. exact-by-construction values
    def q(cid, nm): return by[cid][nm]["value"]
    H13, H14 = q("C13", "H"), q("C14", "H")
    exact = [
        ("C13.M_at_crown_internal",     q("C13", "M_at_crown_internal"),      0.0),
        ("C13.N_at_crown",     q("C13", "N_at_crown"),     -H13),
        ("C13.N_at_springing", q("C13", "N_at_springing"), -(H13 + 50.0) / math.sqrt(2.0)),
        ("C14.N_at_crown",     q("C14", "N_at_crown"),     -H14),
        ("C14.M_at_crown_internal",     q("C14", "M_at_crown_internal"),      50.0 * 10.0 - H14 * 5.0),
        ("C17.area_IL_MB",     q("C17", "area_IL_MB"),     -6.0 * 6.0 / 8.0),
        ("C17.area_IL_RB",     q("C17", "area_IL_RB"),      5.0 * 6.0 / 4.0),
        ("C17.udl_MB_from_IL", q("C17", "udl_MB_from_IL"),  q("C06", "M_at_B_internal")),
        ("C17.udl_RB_from_IL", q("C17", "udl_RB_from_IL"),  q("C06", "R_B")),
        ("C18.tri_R_B_support_force",        q("C18", "tri_R_B_support_force"),         11.0 * 10.0 * 6.0 / 40.0),
        ("C18.tri2_R_B_support_force",       q("C18", "tri2_R_B_support_force"),        10.0 * 6.0 / 10.0),
        ("C05.M_applied+M_member_end", q("C05", "M_applied_at_B") + q("C05", "M_member_end_on_joint_at_B"), 0.0),
        ("C05.M_at_B_internal", q("C05", "M_at_B_internal"), q("C05", "M_applied_at_B")),
        ("C19.N_diagonal",     q("C19", "N_diagonal"),   -15.0 * math.sqrt(2.0)),
        ("C19.N_bottom_chord", q("C19", "N_bottom_chord"), 15.0),
        ("C18.tri3_R_B",       q("C18", "tri3_R_B_support_force"),        155.0 / 18.0),
        ("C18.tri3_M_A",       q("C18", "tri3_M_A_internal"),       -85.0 / 3.0),
        ("C18.moment_M_A_reaction", q("C18", "moment_M_A_reaction"), -q("C18", "moment_M_A_internal")),
    ]
    for name, got_v, want in exact:
        ok = abs(got_v - want) <= 1e-12 * max(1.0, abs(want))
        print("%-22s %16.10f   exact %16.10f  %s" % (name, got_v, want, "OK" if ok else "MISMATCH"))
        if not ok:
            bad.append("%s: %.12g != exact %.12g" % (name, got_v, want))

    # ---- 5. a fixed base: the internal moment at the base is minus the
    # reaction couple. C16 carried the top-of-column value under a _base name
    # until this line existed.
    for cid, mname, rname in (("C16", "M_colAB_base", "R_Az"),
                              ("C16", "M_colDC_base", "R_Dz")):
        if mname in by[cid] and rname in by[cid]:
            got_v, rev = q(cid, mname), q(cid, rname)
            ok = abs(got_v + rev) <= 1e-9 * max(1.0, abs(rev))
            print("%-22s %16.10f   -reaction %16.10f  %s"
                  % (cid + "." + mname, got_v, -rev, "OK" if ok else "MISMATCH"))
            if not ok:
                bad.append("%s.%s = %.12g but -%s = %.12g: a base moment is minus the reaction couple"
                           % (cid, mname, got_v, rname, -rev))

    # ---- 6. stations: every case measures x from one declared origin
    for c in d["cases"]:
        stationed = [qq["name"] for qq in c["quantities"]
                     if qq["name"].startswith("x_") or "_at_x_" in qq["name"]
                     or qq["name"].endswith("_at_z")]
        if not stationed:
            continue
        origin = c.get("station_origin")
        if not origin:
            bad.append("%s: %d station quantities but no station_origin declared"
                       % (c["id"], len(stationed)))
            continue
        mixed = [qq["name"] for qq in c["quantities"]
                 if qq.get("from") and qq["from"] != origin]
        if mixed:
            bad.append("%s: %s measured from another origin than %s"
                       % (c["id"], ",".join(mixed), origin))

    print("\n%d quantities audited" % sum(len(c["quantities"]) for c in d["cases"]))
    if bad:
        print("PROBLEMS:"); [print("  " + b) for b in bad]; return 1
    print("all quantities reproduce; all twins agree; all statics and exact identities OK")
    return 0

if __name__ == "__main__":
    sys.exit(main())
