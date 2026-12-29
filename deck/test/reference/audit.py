# -*- coding: utf-8 -*-
"""Audit: every number in structural-cases.json must be reproducible from the
reference computation, and every case must satisfy global statics.
Exit code 0 = clean."""
import json, sys
import refdata

REF="test/reference/structural-cases.json"

def main():
    d=json.load(open(REF)); bad=[]
    for c in d["cases"]:
        got={q["name"]: q["value"] for q in getattr(refdata,"c%d"%int(c["id"][1:]))()}
        for q in c["quantities"]:
            v=got.get(q["name"])
            if v is None:
                bad.append("%s.%s missing from the generator"%(c["id"],q["name"])); continue
            if abs(v-q["value"]) > 1e-12*max(1.0,abs(q["value"])):
                bad.append("%s.%s stale: json %.12g generator %.12g"%(c["id"],q["name"],q["value"],v))
    stat=[("C01",["R_A","R_B"],50.0),("C02",["R_A","R_B"],60.0),("C06",["R_A","R_B","R_C"],120.0),
          ("C07",["R_A","R_B"],60.0),("C15",["R_A","R_B","R_C"],150.0),
          ("C16",["R_Ay","R_Dy"],144.0),("C12",["combined_R_Ay","combined_R_Ey"],120.0)]
    by={c["id"]: {q["name"]: q["value"] for q in c["quantities"]} for c in d["cases"]}
    for cid,names,total in stat:
        s=sum(by[cid][nm] for nm in names)
        ok=abs(s-total)<=1e-9*max(1,total)
        print("%-4s sum of %-30s = %12.6f  expected %10.3f  %s"%(cid,",".join(names),s,total,"OK" if ok else "MISMATCH"))
        if not ok: bad.append("%s statics: %.6f != %.3f"%(cid,s,total))
    print("\n%d quantities audited"%sum(len(c["quantities"]) for c in d["cases"]))
    if bad:
        print("PROBLEMS:"); [print("  "+b) for b in bad]; return 1
    print("all quantities reproduce; all statics sums OK")
    return 0

if __name__=="__main__":
    sys.exit(main())
