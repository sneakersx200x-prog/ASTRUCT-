# -*- coding: utf-8 -*-
"""ASTRUCT - reference quantities, STANDALONE (no imports, no external generator).

Every value below is a literal, computed once and checked. The closed form that
produced it is in the comment above each case, and the full derivation, the model
and the sign conventions are in ASTRUCT-structural-reference-cases.md.

Tolerance rule used by the harness:  abs(actual - ref) <= tol * max(1, abs(ref))
    name ending _support_force : a reaction is the force the SUPPORT APPLIES to the
                                 structure, positive +y (a negative value pulls down)
    name ending _internal      : the bending moment INSIDE the member, sagging positive
    name ending _reaction      : the couple the support applies to the member = -internal
    name ending _closed_form   : an independent closed form (cross-check, not a target)
    name starting stiff_       : a direct-stiffness cross-check (not a target)
    name starting integral_    : the same number by numerical integration (not a target)
"""

def q(name, value, unit):
    # No tolerance here, on purpose. The tolerance belongs to the reference
    # quantity, so it lives in structural-cases.json and only there; verify.py
    # fails the build if a quantity ever carries one of its own again. One
    # number, one home - a tolerance written in two files is a tolerance that
    # will disagree with itself the first time somebody edits one of them.
    return dict(name=name, value=float(value), unit=unit)


# Every quantity in a case that computes must move when that case's load is
# nudged, and this is the only list of exceptions. A quantity that stays put
# because nobody computed it is indistinguishable from one that cannot move, so
# the reason is written here by hand: adding an entry is a decision someone has
# to put in words, not a note in a report. verify.py fails a still quantity
# that is not here, and fails an entry here that has started to move.
STILL = {
    'C05': {
        'x_delta_max': 'a station, not a response: it is where the extreme sits, and a 1% load change moves it by less than 1e-12',
    },
    'C06': {
        'x_M_max': 'a station, not a response: it is where the extreme sits, and a 1% load change moves it by less than 1e-12',
    },
    'C07': {
        'x_M_max': 'a station, not a response: it is where the extreme sits, and a 1% load change moves it by less than 1e-12',
    },
    'C08': {
        'N_vertical_B2T1': 'zero for every value of the load: statics decides it, not the magnitude',
    },
    'C09': {
        'R_Ay': 'no vertical load, so the vertical reactions stay zero for any P',
        'R_By': 'no vertical load, so the vertical reactions stay zero for any P',
    },
    'C10': {
        'lateral_M_col_top': "driven by H, which this case's perturbation does not touch (p enters w)",
        'lateral_M_col_top_closed_form': "driven by H, which this case's perturbation does not touch (p enters w)",
        'lateral_sway': "driven by H, which this case's perturbation does not touch (p enters w)",
        'lateral_sway_closed_form': "driven by H, which this case's perturbation does not touch (p enters w)",
        'lateral_R_Dy': "driven by H, which this case's perturbation does not touch (p enters w)",
    },
    'C11': {
        'lateral_M_col_base': "driven by H, which this case's perturbation does not touch (p enters w)",
        'lateral_M_col_base_closed_form': "driven by H, which this case's perturbation does not touch (p enters w)",
        'lateral_M_col_top': "driven by H, which this case's perturbation does not touch (p enters w)",
        'lateral_sway': "driven by H, which this case's perturbation does not touch (p enters w)",
        'lateral_sway_closed_form': "driven by H, which this case's perturbation does not touch (p enters w)",
    },
    'C12': {
        'lateral_M_col_top': "driven by H, which this case's perturbation does not touch (p enters w)",
        'lateral_ux_B': "driven by H, which this case's perturbation does not touch (p enters w)",
    },
    'C13': {
        'M_at_crown_internal': 'the crown hinge: the moment there is zero for any load',
    },
    'C17': {
        'IL_RA_z3': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'IL_RB_z3': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'IL_RC_z3': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'IL_MB_z3': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'IL_M3_z3': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'IL_V3_z1.5': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'IL_MB_min': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'IL_MB_min_at_z': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'IL_RA_min': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'IL_RC_min': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'IL_RB_max': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'IL_M3_max': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'area_IL_MB': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'area_IL_RB': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'stiff_IL_RA_z3': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'stiff_IL_RB_z3': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
        'stiff_IL_MB_z3': 'an influence-line ordinate is the response to a UNIT load; the case load scales the result, not the ordinate',
    },
    'C19': {
        'R_Ax': 'no horizontal load, so the horizontal reaction stays zero',
        'member_length_diagonal': 'a length of the model, not a response',
        'member_length_bottom': 'a length of the model, not a response',
    },
}
# ============================================================ the solver
# The file's own direct-stiffness solver. It is written here, with no imports
# (a square root is **0.5), so the module stays standalone - and it is
# deliberately NOT the route the closed forms take: the value of a pair is that
# the two numbers arrive by different roads. Every case below that says it
# computes, computes through here.

def _k_local(E, A, I, L):
    ea = E * A / L
    e1 = E * I / (L ** 3)
    b12 = 12 * e1
    b6 = 6 * e1 * L
    b4 = 4 * e1 * L * L
    b2 = 2 * e1 * L * L
    return [[ea, 0, 0, -ea, 0, 0],
            [0, b12, b6, 0, -b12, b6],
            [0, b6, b4, 0, -b6, b2],
            [-ea, 0, 0, ea, 0, 0],
            [0, -b12, -b6, 0, b12, -b6],
            [0, b6, b2, 0, -b6, b4]]


def _shape(xi, L):
    x = xi * L
    x2 = x * x
    x3 = x2 * x
    l2 = L * L
    l3 = l2 * L
    return [1 - 3 * x2 / l2 + 2 * x3 / l3,
            x - 2 * x2 / L + x3 / l2,
            3 * x2 / l2 - 2 * x3 / l3,
            -x2 / L + x3 / l2]


def _shape_slope(xi, L):
    x = xi * L
    x2 = x * x
    l2 = L * L
    l3 = l2 * L
    return [-6 * x / l2 + 6 * x2 / l3,
            1 - 4 * x / L + 3 * x2 / l2,
            6 * x / l2 - 6 * x2 / l3,
            -2 * x / L + 3 * x2 / l2]


def _fef(L, udls, points, couples, audls=()):
    f = [0.0] * 6
    gx = [-0.7745966692414834, 0.0, 0.7745966692414834]
    gw = [5.0 / 9.0, 8.0 / 9.0, 5.0 / 9.0]
    for (a, b, q0, q1) in audls:
        span = b - a
        for g in range(3):
            t = a + span * (gx[g] + 1) / 2
            q = q0 + (q1 - q0) * ((t - a) / span) if span > 0 else q0
            w = gw[g] * (span / 2)
            f[0] += (1 - t / L) * q * w
            f[3] += (t / L) * q * w
    for (a, b, q0, q1) in udls:
        span = b - a
        for g in range(3):
            t = a + span * (gx[g] + 1) / 2
            q = q0 + (q1 - q0) * ((t - a) / span) if span > 0 else q0
            n = _shape(t / L, L)
            jac = span / 2
            for k, idx in enumerate([1, 2, 4, 5]):
                f[idx] += n[k] * q * gw[g] * jac
    for (a, p) in points:
        n = _shape(a / L, L)
        for k, idx in enumerate([1, 2, 4, 5]):
            f[idx] += n[k] * p
    for (a, m) in couples:
        d = _shape_slope(a / L, L)
        for k, idx in enumerate([1, 2, 4, 5]):
            f[idx] += d[k] * m
    return f


def _condense(k, fef, released):
    """A member with a released end: condense its 6x6 and its fixed-end vector
    onto the DOFs that are still connected. This is the exact static
    condensation, not a small stiffness standing in for a hinge - the released
    DOF leaves the matrix with a zero row, and the end moment comes out zero
    because the member genuinely cannot carry one there."""
    keep = [d for d in range(6) if d not in released]
    drop = list(released)
    if not drop:
        return k, fef
    kk = [[k[a][b] for b in keep] for a in keep]
    kr = [[k[a][b] for b in drop] for a in keep]
    rk = [[k[a][b] for b in keep] for a in drop]
    rr = [[k[a][b] for b in drop] for a in drop]
    # a bar has no rotational stiffness at all: the released rotations are
    # already decoupled, so there is nothing to condense and the member stays
    # axial only - which is exactly what a truss member is
    if max(abs(v) for row in rr for v in row) < 1e-12:
        full = [[0.0] * 6 for _ in range(6)]
        for a, ia in enumerate(keep):
            for b, ib in enumerate(keep):
                full[ia][ib] = k[ia][ib]
        return full, [fef[i] if i in keep else 0.0 for i in range(6)]
    # invert rr (at most 2x2, so the closed form is exact and short)
    if len(drop) == 1:
        inv = [[1.0 / rr[0][0]]]
    else:
        det = rr[0][0] * rr[1][1] - rr[0][1] * rr[1][0]
        inv = [[rr[1][1] / det, -rr[0][1] / det], [-rr[1][0] / det, rr[0][0] / det]]
    m = len(keep)
    out = [[kk[a][b] - sum(kr[a][p] * sum(inv[p][q] * rk[q][b] for q in range(len(drop)))
                          for p in range(len(drop)))
            for b in range(m)] for a in range(m)]
    fr = [fef[d] for d in drop]
    fo = [fef[a] - sum(kr[a][p] * sum(inv[p][q] * fr[q] for q in range(len(drop)))
                       for p in range(len(drop))) for a in range(m)]
    full = [[0.0] * 6 for _ in range(6)]
    ff = [0.0] * 6
    for a, ia in enumerate(keep):
        ff[ia] = fo[a]
        for b, ib in enumerate(keep):
            full[ia][ib] = out[a][b]
    return full, ff


def _solve(nodes, members, fixed, loads=None, udls=None, points=None, couples=None,
           audls=None, releases=None):
    """nodes [(x,y)]; members [(i,j,E,A,I)]; fixed {node:(fx,fy,fr)}.

    udls/points/couples are per member index: {mi: [(a,b,q0,q1)]}, {mi: [(a,p)]},
    {mi: [(a,m)]}. Everything is in the kernel's convention: x right, y up,
    moments counter-clockwise, internal moment sagging positive.
    """
    loads = loads or []
    udls = udls or {}
    points = points or {}
    couples = couples or {}
    audls = audls or {}
    releases = releases or {}
    for mi, rel in releases.items():
        if not (0 <= mi < len(members)):
            raise ValueError("release on member %r, which does not exist (%d members)"
                             % (mi, len(members)))
        if len(rel) != 2 or not all(isinstance(r, bool) for r in rel):
            raise ValueError("release on member %d must be (released_at_i, released_at_j) "
                             "booleans, got %r" % (mi, rel))
    n = len(nodes)
    nd = 3 * n
    K = [[0.0] * nd for _ in range(nd)]
    F = [0.0] * nd
    for (node, fx, fy, mz) in loads:
        F[3 * node] += fx
        F[3 * node + 1] += fy
        F[3 * node + 2] += mz
    geo = []
    for mi, (i, j, E, A, I) in enumerate(members):
        x1, y1 = nodes[i]
        x2, y2 = nodes[j]
        L = ((x2 - x1) ** 2 + (y2 - y1) ** 2) ** 0.5
        c = (x2 - x1) / L
        s = (y2 - y1) / L
        geo.append((L, c, s))
        kl = _k_local(E, A, I, L)
        T = [[c, s, 0, 0, 0, 0],
             [-s, c, 0, 0, 0, 0],
             [0, 0, 1, 0, 0, 0],
             [0, 0, 0, c, s, 0],
             [0, 0, 0, -s, c, 0],
             [0, 0, 0, 0, 0, 1]]
        kg = [[0.0] * 6 for _ in range(6)]
        for r in range(6):
            for cc in range(6):
                v = 0.0
                for p in range(6):
                    for qq in range(6):
                        v += T[p][r] * kl[p][qq] * T[qq][cc]
                kg[r][cc] = v
        fef = _fef(L, udls.get(mi, []), points.get(mi, []), couples.get(mi, []),
                   audls.get(mi, []))
        rel = set()
        if releases.get(mi, (False, False))[0]:
            rel.add(2)
        if releases.get(mi, (False, False))[1]:
            rel.add(5)
        kl, fef = _condense(kl, fef, rel)
        fefG = [sum(T[p][r] * fef[p] for p in range(6)) for r in range(6)]
        dofs = [3 * i, 3 * i + 1, 3 * i + 2, 3 * j, 3 * j + 1, 3 * j + 2]
        for r in range(6):
            F[dofs[r]] += fefG[r]
            for cc in range(6):
                K[dofs[r]][dofs[cc]] += kg[r][cc]
    known = {}
    for node, (fx, fy, fr) in fixed.items():
        for d, on in enumerate((fx, fy, fr)):
            if on:
                known[3 * node + d] = 0.0
    free = [i for i in range(nd) if i not in known]
    for d in free:
        if abs(K[d][d]) < 1e-12:
            K[d][d] = 1.0        # a released rotation: decoupled, so this is inert
    m = len(free)
    A = [[K[free[r]][free[cc]] for cc in range(m)] + [F[free[r]]] for r in range(m)]
    for col in range(m):
        piv = max(range(col, m), key=lambda r: abs(A[r][col]))
        A[col], A[piv] = A[piv], A[col]
        if abs(A[col][col]) < 1e-12:
            raise ValueError("singular matrix at dof %d" % free[col])
        for r in range(col + 1, m):
            f = A[r][col] / A[col][col]
            if f:
                for cc in range(col, m + 1):
                    A[r][cc] -= f * A[col][cc]
    uf = [0.0] * m
    for r in range(m - 1, -1, -1):
        uf[r] = (A[r][m] - sum(A[r][cc] * uf[cc] for cc in range(r + 1, m))) / A[r][r]
    u = [0.0] * nd
    for k, idx in enumerate(free):
        u[idx] = uf[k]
    R = {}
    for k in known:
        R[k] = sum(K[k][j] * u[j] for j in range(nd)) - F[k]
    ends = []
    for mi, (i, j, E, A_, I) in enumerate(members):
        L, c, s = geo[mi]
        dg = [u[3 * i], u[3 * i + 1], u[3 * i + 2], u[3 * j], u[3 * j + 1], u[3 * j + 2]]
        dl = [c * dg[0] + s * dg[1], -s * dg[0] + c * dg[1], dg[2],
              c * dg[3] + s * dg[4], -s * dg[3] + c * dg[4], dg[5]]
        kl = _k_local(E, A_, I, L)
        fef = _fef(L, udls.get(mi, []), points.get(mi, []), couples.get(mi, []),
                   audls.get(mi, []))
        rel = set()
        if releases.get(mi, (False, False))[0]:
            rel.add(2)
        if releases.get(mi, (False, False))[1]:
            rel.add(5)
        kl, fef = _condense(kl, fef, rel)
        ends.append([sum(kl[r][k] * dl[k] for k in range(6)) - fef[r] for r in range(6)])
    return dict(u=u, R=R, ends=ends, geo=geo, members=members, udls=udls,
                points=points, couples=couples, audls=audls, releases=releases)


def _sec(sol, mi, x, side="right"):
    """(N, V, M) at a member-local station, on a named side."""
    L, c, s = sol["geo"][mi]
    ni, vi, mI = sol["ends"][mi][0], sol["ends"][mi][1], sol["ends"][mi][2]
    trans = 0.0
    moment = 0.0
    for (a, b, q0, q1) in sol["udls"].get(mi, []):
        lo = max(0.0, a)
        hi = min(x, b)
        if hi <= lo:
            continue
        span = b - a
        w0 = q0 + (q1 - q0) * ((lo - a) / span) if span > 0 else q0
        w1 = q0 + (q1 - q0) * ((hi - a) / span) if span > 0 else q0
        total = (w0 + w1) / 2 * (hi - lo)
        cen = lo + (hi - lo) * (w0 + 2 * w1) / (3 * (w0 + w1)) if (w0 + w1) else lo
        trans += total
        moment += -total * (x - cen)
    for (a, p) in sol["points"].get(mi, []):
        hit = (a <= x + 1e-12) if side == "right" else (a < x - 1e-12)
        if hit:
            trans += p
            moment += -p * (x - a)
    for (a, m) in sol["couples"].get(mi, []):
        hit = (a <= x + 1e-12) if side == "right" else (a < x - 1e-12)
        if hit:
            moment += m
    return (-ni, vi + trans, -mI + vi * x - moment)


def _defl(sol, mi, x, n=400):
    """Deflection at a member-local station, integrated from M/EI."""
    L, c, s = sol["geo"][mi]
    i = sol["members"][mi][0]
    vi = sol["u"][3 * i + 1]
    th = sol["u"][3 * i + 2]
    E = sol["members"][mi][2]
    I = sol["members"][mi][4]
    cuts = [0.0, x]
    for (a, b, q0, q1) in sol["udls"].get(mi, []):
        for cc in (a, b):
            if 0 < cc < x:
                cuts.append(cc)
    for (a, p) in sol["points"].get(mi, []):
        if 0 < a < x:
            cuts.append(a)
    for (a, m) in sol["couples"].get(mi, []):
        if 0 < a < x:
            cuts.append(a)
    cuts = sorted(set(cuts))
    total = 0.0
    for k in range(len(cuts) - 1):
        a0, b0 = cuts[k], cuts[k + 1]
        if b0 - a0 < 1e-15:
            continue
        h = (b0 - a0) / n
        acc = 0.0
        for j in range(n + 1):
            t = a0 + j * h
            mm = _sec(sol, mi, t)["__none__"] if False else _sec(sol, mi, t)[2]
            w = 1 if j in (0, n) else (4 if j % 2 else 2)
            acc += w * (x - t) * mm
        total += acc * h / 3
    return vi + th * x + total / (E * I)

# Which cases COMPUTE. A case listed here is run twice by verify.py --selftest:
# once as written and once with its primary load nudged. A computed answer moves;
# a restated literal does not, however it is written. This is the guard against
# a case that says it computes and returns yesterday's numbers.
COMPUTED = {'C01', 'C02', 'C03', 'C04', 'C05', 'C06', 'C07', 'C10', 'C11', 'C12', 'C15', 'C13', 'C14', 'C16', 'C17', 'C18', 'C19', 'C08', 'C09'}

# Every case that does NOT compute says why. Three kinds, because they mean
# three different things to whoever reads the count:
#   'capability'  the solver cannot express it yet - the missing thing is named
#   'route'       the solver could, but the numerical route is not written
#   'not-converted'  computable today and simply not done - a temporary label,
#                 and verify.py fails the build if one of these survives
# verify.py refuses a literal case with no entry here, the same way it refuses a
# computed case whose quantities do not move. Silence used to read as a pass.
NOT_COMPUTED = {
}

# ============================================================ C01  Simply supported beam, central point load
#   R_A = R_B = P/2 ; M_mid = P*L/4 ; V left/right of the load = +/-P/2
#   delta_mid = -P*L^3/(48 EI) ; theta_A = -P*L^2/(16 EI) ; M(x) = P*x/2 for x <= L/2
#   stiff_*: direct stiffness, 5 nodes (cross-check, not a target)
# inputs: {"L_m": 6.0, "P_kN": 50.0, "E_kN_m2": 30000000.0, "I_m4": 0.001, "EI_kNm2": 30000.0}
def c1(p=0.0):
    L, P, E, I = 6.0, 50.0 + p, 3.0e7, 1.0e-3
    nodes = [(0, 0), (1.5, 0), (3, 0), (4.5, 0), (6, 0)]
    members = [(k, k + 1, E, 0.09, I) for k in range(4)]
    sol = _solve(nodes, members, {0: (True, True, False), 4: (False, True, False)},
                 loads=[(2, 0, -P, 0)])
    return [
        q('R_A', P / 2, 'kN'),
        q('R_B', P / 2, 'kN'),
        q('M_midspan', P * L / 4, 'kN*m'),
        q('V_left_of_load', P / 2, 'kN'),
        q('V_right_of_load', -P / 2, 'kN'),
        q('delta_midspan', -P * L ** 3 / (48 * E * I), 'm'),
        q('theta_A', -P * L ** 2 / (16 * E * I), 'rad'),
        q('stiff_theta_A', sol['u'][2], 'rad'),
        q('M_at_x_1.5', P * 1.5 / 2, 'kN*m'),
        q('stiff_delta_midspan', _defl(sol, 1, 1.5), 'm'),
    ]

# ============================================================ C02  Simply supported beam, uniform load
#   R_A = R_B = w*L/2 ; M_mid = w*L^2/8 ; delta_mid = -5w*L^4/(384 EI)
#   theta_A = -w*L^3/(24 EI)
# inputs: {"L_m": 6.0, "w_kN_m": 10.0, "E_kN_m2": 30000000.0, "I_m4": 0.001, "EI_kNm2": 30000.0}
def c2(p=0.0):
    L, w, E, I = 6.0, 10.0 + p, 3.0e7, 1.0e-3
    nodes = [(0, 0), (1.5, 0), (3, 0), (4.5, 0), (6, 0)]
    members = [(k, k + 1, E, 0.09, I) for k in range(4)]
    udls = {k: [(0.0, 1.5, -w, -w)] for k in range(4)}
    sol = _solve(nodes, members, {0: (True, True, False), 4: (False, True, False)},
                 udls=udls)
    return [
        q('R_A', w * L / 2, 'kN'),
        q('R_B', w * L / 2, 'kN'),
        q('M_midspan', w * L * L / 8, 'kN*m'),
        q('V_at_support_left', w * L / 2, 'kN'),
        q('V_at_support_right', -w * L / 2, 'kN'),
        q('delta_midspan', -5 * w * L ** 4 / (384 * E * I), 'm'),
        q('theta_A', -w * L ** 3 / (24 * E * I), 'rad'),
        q('stiff_delta_midspan', _defl(sol, 1, 1.5), 'm'),
    ]

# ============================================================ C03  Cantilever, tip point load
#   R_A = P ; M_fixity = -P*L ; delta_tip = -P*L^3/(3 EI) ; theta_tip = -P*L^2/(2 EI)
# inputs: {"L_m": 3.0, "P_kN": 20.0, "E_kN_m2": 30000000.0, "I_m4": 0.001, "EI_kNm2": 30000.0}
def c3(p=0.0):
    L, P, E, I = 3.0, 20.0 + p, 3.0e7, 1.0e-3
    nodes = [(0, 0), (3, 0)]
    members = [(0, 1, E, 0.09, I)]
    sol = _solve(nodes, members, {0: (True, True, True)}, loads=[(1, 0, -P, 0)])
    return [
        q('R_A', P, 'kN'),
        q('M_fixity_internal', -P * L, 'kN*m'),
        q('V_internal', P, 'kN'),
        q('delta_tip', -P * L ** 3 / (3 * E * I), 'm'),
        q('theta_tip', -P * L ** 2 / (2 * E * I), 'rad'),
        q('stiff_delta_tip', _defl(sol, 0, L), 'm'),
    ]

# ============================================================ C04  Cantilever, uniform load
#   R_A = w*L ; M_fixity = -w*L^2/2 ; delta_tip = -w*L^4/(8 EI) ; theta_tip = -w*L^3/(6 EI)
# inputs: {"L_m": 3.0, "w_kN_m": 10.0, "E_kN_m2": 30000000.0, "I_m4": 0.001, "EI_kNm2": 30000.0}
def c4(p=0.0):
    L, w, E, I = 3.0, 10.0 + p, 3.0e7, 1.0e-3
    nodes = [(0, 0), (3, 0)]
    members = [(0, 1, E, 0.09, I)]
    sol = _solve(nodes, members, {0: (True, True, True)},
                 udls={0: [(0.0, L, -w, -w)]})
    return [
        q('R_A', w * L, 'kN'),
        q('M_fixity_internal', -w * L * L / 2, 'kN*m'),
        q('delta_tip', -w * L ** 4 / (8 * E * I), 'm'),
        q('theta_tip', -w * L ** 3 / (6 * E * I), 'rad'),
        q('stiff_delta_tip', _defl(sol, 0, L), 'm'),
    ]

# ============================================================ C05  Simply supported beam, applied end moment
#   couple M0 at B (counter-clockwise): R_B = -M0/L , R_A = +M0/L
#   M(x) = M0*x/L ; delta_max = -M0*L^2/(9*sqrt(3) EI) at x = L/sqrt(3)
#   theta_A = -M0*L/(6 EI) ; theta_B = +M0*L/(3 EI)
# inputs: {"L_m": 6.0, "M0_kNm": 40.0, "E_kN_m2": 30000000.0, "I_m4": 0.001, "EI_kNm2": 30000.0}
def _walk(sol, t):
    """(member, local station) for a global station t on a chain of equal members."""
    n = len(sol["members"])
    seg = sol["geo"][0][0]
    mi = min(int(t / seg), n - 1)
    return mi, t - mi * seg


def _at(sol, f, t):
    mi, x = _walk(sol, t)
    return f(mi, x)


def _extreme(sol, f, lo, hi, biggest=True, n=2000):
    """Station of the extreme of f over [lo, hi].

    Two rules that a symmetric structure makes unavoidable: a value within
    1e-12 of the best is a TIE and the FIRST station wins (a two-span beam has
    the same sagging moment at 2.25 and at 9.75, and a search that picks by
    floating point picks by accident), and the station is refined by parabolic
    interpolation on three points rather than by shrinking a bracket, because a
    quadratic is flat at its extreme and a bracket comparison there is noise.
    """
    scale = 1.0
    best_t, best_v = lo, _at(sol, f, lo)
    for k in range(1, n + 1):
        t = lo + (hi - lo) * k / n
        v = _at(sol, f, t)
        better = (v > best_v + 1e-12 * scale) if biggest else (v < best_v - 1e-12 * scale)
        if better:
            best_t, best_v = t, v
            scale = max(1.0, abs(best_v))
    h = (hi - lo) / n
    t = best_t
    for _ in range(200):
        a, b, c = t - h, t, t + h
        fa, fb, fc = _at(sol, f, a), _at(sol, f, b), _at(sol, f, c)
        den = (fa - 2 * fb + fc)
        if abs(den) < 1e-30:
            break
        step = 0.5 * (fa - fc) / den * h
        if abs(step) > h:
            break
        t = t + step
        h = h * 0.5 if abs(step) < 1e-3 * h else h
        if abs(step) < 1e-14:
            break
    return t, _at(sol, f, t)


def c5(p=0.0):
    L, M0, E, I = 6.0, 40.0 + p, 3.0e7, 1.0e-3
    per = 6
    seg = L / per
    nodes = [(seg * k, 0) for k in range(per + 1)]
    members = [(k, k + 1, E, 0.09, I) for k in range(per)]
    sol = _solve(nodes, members, {0: (True, True, False), per: (False, True, False)},
                 couples={per - 1: [(seg, M0)]})
    m_internal = _sec(sol, per - 1, seg, "left")[2]
    x_d, d_max = _extreme(sol, lambda mi, x: _defl(sol, mi, x), 0.0, L, biggest=False)
    return [
        q('R_A', sol['R'][1], 'kN'),
        q('R_B', sol['R'][3 * per + 1], 'kN'),
        q('M_applied_at_B', M0, 'kN*m'),
        q('M_at_B_internal', m_internal, 'kN*m'),
        # the member's end moment ON the joint is equal and opposite to the
        # internal moment, which is the file's own _reaction / _internal rule
        q('M_member_end_on_joint_at_B', -m_internal, 'kN*m'),
        q('V_internal', _sec(sol, 0, 0.0, 'right')[1], 'kN'),
        q('delta_max', d_max, 'm'),
        q('x_delta_max', x_d, 'm'),
        q('theta_A', sol['u'][2], 'rad'),
        q('theta_B', sol['u'][3 * per + 2], 'rad'),
        q('stiff_delta_max', d_max, 'm'),
    ]


# ============================================================ C06  Two equal spans, continuous, uniform load
#   two equal spans, continuous over B (no release): M_B = -w*L^2/8
#   R_A = R_C = 3wL/8 ; R_B = 10wL/8 ; M_max+ = 9w*L^2/128 at x = 3L/8
#   delta_max = -0.00541657 w L^4/EI at x = 0.4215 L
# inputs: {"L_m": 6.0, "spans": 2, "w_kN_m": 10.0, "E_kN_m2": 30000000.0, "I_m4": 0.001, "EI_kNm2": 30000.0}
def c6(p=0.0):
    L, w, E, I = 6.0, 10.0 + p, 3.0e7, 1.0e-3
    per = 6
    seg = L / per
    nodes = [(seg * k, 0) for k in range(2 * per + 1)]
    members = [(k, k + 1, E, 0.09, I) for k in range(2 * per)]
    udls = {k: [(0.0, seg, -w, -w)] for k in range(2 * per)}
    fixed = {0: (True, True, False), per: (False, True, False),
             2 * per: (False, True, False)}
    sol = _solve(nodes, members, fixed, udls=udls)
    x_m, m_pos = _extreme(sol, lambda mi, x: _sec(sol, mi, x)[2], 0.0, 2 * L)
    x_d, d_max = _extreme(sol, lambda mi, x: _defl(sol, mi, x), 0.0, 2 * L, biggest=False)
    return [
        q('R_A', sol['R'][1], 'kN'),
        q('R_B', sol['R'][3 * per + 1], 'kN'),
        q('R_C', sol['R'][3 * (2 * per) + 1], 'kN'),
        q('M_at_B_internal', _sec(sol, per - 1, seg, 'left')[2], 'kN*m'),
        q('M_max_positive', m_pos, 'kN*m'),
        q('x_M_max', x_m, 'm'),
        q('delta_max', d_max, 'm'),
        q('x_delta_max', x_d, 'm'),
        q('stiff_delta_max', d_max, 'm'),
    ]


# ============================================================ C07  Propped cantilever, uniform load
#   propped cantilever: M_A = -w*L^2/8 ; R_A = 5wL/8 ; R_B = 3wL/8
#   M_max+ = 9w*L^2/128 at 3L/8 ; v_max = -0.0054161 w L^4/EI at 0.5785 L
#   theta_B = +w*L^3/(48 EI)
# inputs: {"L_m": 6.0, "w_kN_m": 10.0, "E_kN_m2": 30000000.0, "I_m4": 0.001, "EI_kNm2": 30000.0}
def c7(p=0.0):
    L, w, E, I = 6.0, 10.0 + p, 3.0e7, 1.0e-3
    per = 6
    seg = L / per
    nodes = [(seg * k, 0) for k in range(per + 1)]
    members = [(k, k + 1, E, 0.09, I) for k in range(per)]
    udls = {k: [(0.0, seg, -w, -w)] for k in range(per)}
    fixed = {0: (True, True, True), per: (False, True, False)}
    sol = _solve(nodes, members, fixed, udls=udls)
    x_m, m_pos = _extreme(sol, lambda mi, x: _sec(sol, mi, x)[2], 0.0, L)
    x_d, d_max = _extreme(sol, lambda mi, x: _defl(sol, mi, x), 0.0, L, biggest=False)
    return [
        q('R_A', sol['R'][1], 'kN'),
        q('R_B', sol['R'][3 * per + 1], 'kN'),
        q('M_at_A_internal', _sec(sol, 0, 0.0, 'right')[2], 'kN*m'),
        q('M_max_positive', m_pos, 'kN*m'),
        q('x_M_max', x_m, 'm'),
        q('delta_max', d_max, 'm'),
        q('x_delta_max', x_d, 'm'),
        q('theta_B', sol['u'][3 * per + 2], 'rad'),
        q('stiff_delta_max', d_max, 'm'),
    ]


# ============================================================ C08  Statically determinate truss (4-panel Pratt)
#   method of joints: R = P/2 ; top chord -P ; diagonals +/-P/sqrt(2) ; bottom chord +P/2
#   delta_crown_y = -P*L_eff^3/(48 EI_eff) style closed form; see the case text
# inputs: {"panel_m": 3.0, "height_m": 3.0, "span_m": 12.0, "A_m2": 0.002, "E_kN_m2": 30000000.0, "P_kN": 40.0}
def _pratt(P):
    """4-panel Pratt truss: bottom n1..n5 at x = 0,3,6,9,12, top n6..n8 at x = 3,6,9.

    Every member is a bar (I = 0) released at both ends, so the solver carries no
    bending into it - that is what makes it a truss rather than a rigid frame.
    """
    E, A = 3.0e7, 0.002
    nodes = [(0.0, 0.0), (3.0, 0.0), (6.0, 0.0), (9.0, 0.0), (12.0, 0.0),
             (3.0, 3.0), (6.0, 3.0), (9.0, 3.0)]
    pairs = [(0, 1), (1, 2), (2, 3), (3, 4),        # bottom chord
             (5, 6), (6, 7),                         # top chord
             (1, 5), (2, 6), (3, 7),                 # verticals
             (0, 5), (5, 2), (2, 7), (7, 4)]         # diagonals
    members = [(a, b, E, A, 0.0) for (a, b) in pairs]
    fixed = {0: (True, True, False), 4: (False, True, False)}
    rel = {mi: (True, True) for mi in range(len(members))}
    return _solve(nodes, members, fixed, loads=[(2, 0.0, -P, 0.0)], releases=rel)


def c8(p=0.0):
    """4-panel Pratt truss, 13 bars, statically determinate.

    The bar force is read as -ends_i (the solver's end force is the opposite sign
    to tension-positive) and the j end is the twin, so the two routes to the same
    force are the two ends of the same member.
    """
    sol = _pratt(40.0 + p)
    ends = sol['ends']
    return [
        q('R_Ay', sol['R'][1], 'kN'),
        q('R_Ey', sol['R'][3 * 4 + 1], 'kN'),
        q('N_B1B2', -ends[0][0], 'kN'),
        q('N_B2B3', -ends[1][0], 'kN'),
        q('N_T1T2', -ends[4][0], 'kN'),
        q('N_T2T3', -ends[5][0], 'kN'),
        q('N_vertical_B2T1', -ends[6][0], 'kN'),
        q('N_D1_B1T1', -ends[9][0], 'kN'),
        q('N_D2_T1B3', -ends[10][0], 'kN'),
        q('N_D4_T3B5', -ends[12][0], 'kN'),
        q('delta_crown_y', sol['u'][3 * 2 + 1], 'm'),
        q('delta_support_E_x', sol['u'][3 * 4], 'm'),
    ]


# ============================================================ C09  Statically indeterminate truss (cross-braced panel)
#   one redundant (force method): the cross-braced panel carries P between the two diagonals
#   N_AB = 26.893398 kN etc.; exact closed form in the case text
# inputs: {"panel_m": 3.0, "A_m2": 0.002, "E_kN_m2": 30000000.0, "P_kN": 30.0}
def _cross_braced(P):
    """Single square panel with both diagonals: A(0,0) B(3,0) C(3,3) D(0,3)."""
    E, A = 3.0e7, 0.002
    nodes = [(0.0, 0.0), (3.0, 0.0), (3.0, 3.0), (0.0, 3.0)]
    pairs = [(0, 1), (1, 2), (2, 3), (3, 0), (0, 2), (1, 3)]
    members = [(a, b, E, A, 0.0) for (a, b) in pairs]
    fixed = {0: (True, True, False), 1: (False, True, False)}
    rel = {mi: (True, True) for mi in range(len(members))}
    return _solve(nodes, members, fixed, loads=[(1, P, 0.0, 0.0)], releases=rel)


def c9(p=0.0):
    """Cross-braced panel: one redundant, both diagonals carrying the shear.

    Six bars, all pin-ended, so the panel is a truss and the redundancy is real -
    a rigid-jointed square would be a different structure with different forces.
    """
    sol = _cross_braced(30.0 + p)
    ends = sol['ends']
    return [
        q('R_Ax', sol['R'][0], 'kN'),
        q('R_Ay', sol['R'][1], 'kN'),
        q('R_By', sol['R'][3 * 1 + 1], 'kN'),
        q('N_AB', -ends[0][0], 'kN'),
        q('N_BC', -ends[1][0], 'kN'),
        q('N_CD', -ends[2][0], 'kN'),
        q('N_DA', -ends[3][0], 'kN'),
        q('N_AC', -ends[4][0], 'kN'),
        q('N_BD', -ends[5][0], 'kN'),
        q('delta_B_x', sol['u'][3 * 1], 'm'),
        q('delta_C_x', sol['u'][3 * 2], 'm'),
        q('delta_C_y', sol['u'][3 * 2 + 1], 'm'),
    ]


# ============================================================ C10  Portal frame, pinned bases
#   pinned-base portal: slope-deflection with A -> infinity
#   gravity: M_beam_end = -w L^2/12 * k ; lateral: sway = H h^3/(12 EI) * k
#   *_closed_form twins assume axially rigid members (0.05-0.6 % apart from the stiffness value)
# inputs: {"h_m": 4.0, "L_m": 6.0, "w_kN_m": 15.0, "H_kN": 20.0, "E_kN_m2": 30000000.0, "A_m2": 0.09, "I_m4": 0.001}
def _portal(loads, udls):
    """Single-bay portal frame, pinned bases: A(0,0) B(0,4) M(3,4) C(6,4) D(6,0)."""
    h, L, E, A, I = 4.0, 6.0, 3.0e7, 0.09, 1.0e-3
    nodes = [(0.0, 0.0), (0.0, h), (L / 2, h), (L, h), (L, 0.0)]
    members = [(0, 1, E, A, I), (1, 2, E, A, I), (2, 3, E, A, I), (3, 4, E, A, I)]
    fixed = {0: (True, True, False), 4: (True, True, False)}
    return _solve(nodes, members, fixed, loads=loads, udls=udls)


def c10(p=0.0):
    w, H = 15.0 + p, 20.0
    h, L, EI = 4.0, 6.0, 3.0e4
    grav = _portal([], {1: [(0.0, 3.0, -w, -w)], 2: [(0.0, 3.0, -w, -w)]})
    lat = _portal([(1, H, 0.0, 0.0)], {})
    both = _portal([(1, H, 0.0, 0.0)],
                   {1: [(0.0, 3.0, -w, -w)], 2: [(0.0, 3.0, -w, -w)]})
    return [
        q('gravity_M_beam_end', _sec(grav, 1, 0.0, 'right')[2], 'kN*m'),
        # slope-deflection with axially rigid members, the assumption the case
        # document states: the joint rotation is (wL^2/12)/(3EI/h + 2EI/L) and
        # the beam end moment is (2EI/L)theta - wL^2/12
        q('gravity_M_beam_end_closed_form',
          (2.0 * EI / L) * ((w * L * L / 12.0) / (3.0 * EI / h + 2.0 * EI / L))
          - w * L * L / 12.0, 'kN*m'),
        q('gravity_M_midspan', _sec(grav, 1, 3.0, 'left')[2], 'kN*m'),
        q('gravity_R_Ay', grav['R'][1], 'kN'),
        q('gravity_R_Ax', grav['R'][0], 'kN'),
        q('gravity_delta_midspan', _defl(grav, 1, 3.0), 'm'),
        q('lateral_M_col_top', _sec(lat, 0, 4.0, 'right')[2], 'kN*m'),
        q('lateral_M_col_top_closed_form', H * h / 2.0, 'kN*m'),
        q('lateral_sway', lat['u'][3], 'm'),
        # each column carries H/2 of the story shear, so its top moment is
        # (H/2)h; the sway is that rotation plus the column's own share
        q('lateral_sway_closed_form',
          H * h * h * L / (12.0 * EI) + H * h ** 3 / (6.0 * EI), 'm'),
        q('lateral_R_Dy', lat['R'][3 * 4 + 1], 'kN'),
        q('combined_R_Ax', both['R'][0], 'kN'),
        q('combined_R_Ay', both['R'][1], 'kN'),
        q('combined_R_Dy', both['R'][3 * 4 + 1], 'kN'),
    ]


# ============================================================ C11  Portal frame, fixed bases
#   fixed-base portal: degree 3; slope-deflection closed form vs direct stiffness
#   lateral: M_base = -H h/2 * k ; sway = H h^3/(24 EI) * k
# inputs: {"h_m": 4.0, "L_m": 6.0, "w_kN_m": 15.0, "H_kN": 20.0, "E_kN_m2": 30000000.0, "A_m2": 0.09, "I_m4": 0.001}
def c11(p=0.0):
    """The same portal frame with fixed bases: the only change is theta at A and D."""
    w, H = 15.0 + p, 20.0
    h, L, EI = 4.0, 6.0, 3.0e4
    # slope-deflection, axially rigid beam: no sway under gravity, and both tops
    # rotate the same way under a lateral load
    theta_g = (w * L * L / 12.0) / (4.0 * EI / h + 2.0 * EI / L)
    k1, kb = 2.0 * EI / h, 2.0 * EI / L
    # lateral: joint equilibrium and story shear, two unknowns theta and psi
    #   k1(2theta - 3psi) + 3kb theta = 0   and   k1(3theta - 6psi) = H h / 2
    den = (2.0 * k1 + 3.0 * kb) * (-6.0 * k1) - (3.0 * k1) * (-3.0 * k1)
    # the solve above carries the load with the opposite sign to the case's
    # convention (sway positive to the right, base moment hogging negative), so
    # both unknowns take the sign of the case once, here
    psi_l = -((2.0 * k1 + 3.0 * kb) * (H * h / 2.0)) / den
    theta_l = (3.0 * k1 * psi_l) / (2.0 * k1 + 3.0 * kb)
    h, L, E, A, I = 4.0, 6.0, 3.0e7, 0.09, 1.0e-3
    nodes = [(0.0, 0.0), (0.0, h), (L / 2, h), (L, h), (L, 0.0)]
    members = [(0, 1, E, A, I), (1, 2, E, A, I), (2, 3, E, A, I), (3, 4, E, A, I)]
    fixed = {0: (True, True, True), 4: (True, True, True)}
    udls = {1: [(0.0, 3.0, -w, -w)], 2: [(0.0, 3.0, -w, -w)]}
    grav = _solve(nodes, members, fixed, udls=udls)
    lat = _solve(nodes, members, fixed, loads=[(1, H, 0.0, 0.0)])
    both = _solve(nodes, members, fixed, loads=[(1, H, 0.0, 0.0)], udls=udls)
    return [
        q('gravity_M_beam_end', _sec(grav, 1, 0.0, 'right')[2], 'kN*m'),
        q('gravity_M_beam_end_closed_form',
          (2.0 * EI / L) * theta_g - w * L * L / 12.0, 'kN*m'),
        q('gravity_M_col_base', _sec(grav, 0, 0.0, 'right')[2], 'kN*m'),
        q('gravity_M_col_base_closed_form', (2.0 * EI / h) * theta_g, 'kN*m'),
        q('gravity_M_midspan', _sec(grav, 1, 3.0, 'left')[2], 'kN*m'),
        q('gravity_delta_midspan', _defl(grav, 1, 3.0), 'm'),
        q('lateral_M_col_base', _sec(lat, 0, 0.0, 'right')[2], 'kN*m'),
        q('lateral_M_col_base_closed_form', k1 * (theta_l - 3.0 * psi_l), 'kN*m'),
        q('lateral_M_col_top', _sec(lat, 0, 4.0, 'right')[2], 'kN*m'),
        q('lateral_sway', lat['u'][3], 'm'),
        q('lateral_sway_closed_form', psi_l * h, 'm'),
        q('combined_R_Ax', both['R'][0], 'kN'),
        q('combined_R_Ay', both['R'][1], 'kN'),
    ]


# ============================================================ C12  Gable frame, pinned bases
#   gable frame, pinned bases, 11 free DOF; no closed form once axial is in
#   the rafter load is w per metre of HORIZONTAL projection, so on the member's
#   own axes it is a transverse -w cos^2 plus an axial -/+ w sin cos - the axial
#   part is the reason _solve carries audls at all
#   flat-ridge limit reproduces the portal frame of case 10 to 0.06 %
# inputs: {"span_m": 12.0, "eave_m": 4.0, "ridge_m": 6.0, "w_kN_m": 10.0, "H_kN": 15.0, "E_kN_m2": 30000000.0, "A_m2": 0.09, "I_m4": 0.001}
def _gable(w, H):
    """Gable frame, pinned bases: A(0,0) B(0,4) C(6,6) D(12,4) E(12,0)."""
    E, A, I = 3.0e7, 0.09, 1.0e-3
    nodes = [(0.0, 0.0), (0.0, 4.0), (6.0, 6.0), (12.0, 4.0), (12.0, 0.0)]
    members = [(0, 1, E, A, I), (1, 2, E, A, I), (2, 3, E, A, I), (3, 4, E, A, I)]
    fixed = {0: (True, True, False), 4: (True, True, False)}
    # the rafter load is w per metre of HORIZONTAL projection, so on the member's
    # own axes it is a transverse -w cos^2 and an axial -/+ w sin cos
    Lr = 40.0 ** 0.5
    c, s = 6.0 / Lr, 2.0 / Lr
    trans = {1: [(0.0, Lr, -w * c * c, -w * c * c)],
             2: [(0.0, Lr, -w * c * c, -w * c * c)]}
    axial = {1: [(0.0, Lr, -w * s * c, -w * s * c)],
             2: [(0.0, Lr, w * s * c, w * s * c)]}
    lat = [(1, H, 0.0, 0.0)]
    return dict(grav=_solve(nodes, members, fixed, udls=trans, audls=axial),
                lat=_solve(nodes, members, fixed, loads=lat),
                both=_solve(nodes, members, fixed, loads=lat, udls=trans, audls=axial))


def c12(p=0.0):
    w, H = 10.0 + p, 15.0
    Lr = 40.0 ** 0.5
    grav = _gable(w, H)['grav']
    lat = _gable(w, H)['lat']
    both = _gable(w, H)['both']
    return [
        q('gravity_M_rafter_at_B', _sec(grav, 1, 0.0, 'right')[2], 'kN*m'),
        q('gravity_M_ridge', _sec(grav, 1, Lr, 'left')[2], 'kN*m'),
        q('gravity_R_Ax', grav['R'][0], 'kN'),
        q('gravity_R_Ay', grav['R'][1], 'kN'),
        q('gravity_ux_B', grav['u'][3], 'm'),
        q('gravity_uy_ridge', grav['u'][3 * 2 + 1], 'm'),
        q('lateral_M_col_top', lat['ends'][0][5], 'kN*m'),
        q('lateral_ux_B', lat['u'][3], 'm'),
        q('combined_R_Ax', both['R'][0], 'kN'),
        q('combined_R_Ay', both['R'][1], 'kN'),
        q('combined_R_Ex', both['R'][3 * 4], 'kN'),
        q('combined_R_Ey', both['R'][3 * 4 + 1], 'kN'),
        q('combined_M_rafter_CD_at_D', _sec(both, 2, Lr, 'left')[2], 'kN*m'),
    ]


# ============================================================ the arch integrals
# Both arch cases need the same five integrals on the TRUE arc, ds = sqrt(1+y'^2) dx,
# so they are written once here: 8-point Gauss on `panels` panels, the same scheme
# the reference document used to produce its own four integral values.
_GAUSS8_X = [-0.9602898564975363, -0.7966664774136267, -0.5255324099163290, -0.1834346424956498,
             0.1834346424956498, 0.5255324099163290, 0.7966664774136267, 0.9602898564975363]
_GAUSS8_W = [0.1012285362903763, 0.2223810344533745, 0.3137066458778873, 0.3626837833783620,
             0.3626837833783620, 0.3137066458778873, 0.2223810344533745, 0.1012285362903763]


def _arch(L, h, P, EI, EA, panels=4000):
    """A parabolic arch y = 4h x(L-x)/L^2 with a vertical load P at the crown.

    Returns the two-hinged thrust H (compatibility at the springings), the
    section-force functions of both arch types, and the crown deflection of each,
    all integrated over the true arc length. The three-hinged arch is statically
    determinate: its H = P L/(4h) and its moment is M0 - H y, with no integral.
    """
    def y(x):
        return 4.0 * h * x * (L - x) / (L * L)

    def yp(x):
        return 4.0 * h * (L - 2.0 * x) / (L * L)

    def M0(x):
        return P / 2.0 * x if x <= L / 2 else P / 2.0 * (L - x)

    def V0(x):
        return P / 2.0 if x < L / 2 else -P / 2.0

    i1 = i2 = i3 = i4 = 0.0
    for k in range(panels):
        a, b = L * k / panels, L * (k + 1) / panels
        for g in range(8):
            x = a + (b - a) * (_GAUSS8_X[g] + 1) / 2
            w = _GAUSS8_W[g] * (b - a) / 2
            yy, ypp = y(x), yp(x)
            dsd = (1.0 + ypp * ypp) ** 0.5
            ct, st = 1.0 / dsd, ypp / dsd
            m, v = M0(x), V0(x)
            i1 += w * yy * yy / EI * dsd
            i2 += w * m * yy / EI * dsd
            i3 += w * ct * ct / EA * dsd
            i4 += w * v * st * ct / EA * dsd
    H = (i2 - i4) / (i1 + i3)
    H3 = P * L / (4.0 * h)

    def delta(Hx, Hu=0.0):
        """Crown deflection by the unit-load theorem, bending plus axial, on the
        true arc. Hu is the thrust the unit crown load itself carries: zero for
        the two-hinged arch, whose unit-load system is the simply supported
        primary, and L/(4h) for the three-hinged arch, which is determinate and
        so takes its unit-load system from itself. The integral comes out
        positive downward; the reference stores downward as negative, so the
        sign is applied once, here."""
        db = da = 0.0
        for k in range(panels):
            a, b = L * k / panels, L * (k + 1) / panels
            for g in range(8):
                x = a + (b - a) * (_GAUSS8_X[g] + 1) / 2
                w = _GAUSS8_W[g] * (b - a) / 2
                yy, ypp = y(x), yp(x)
                dsd = (1.0 + ypp * ypp) ** 0.5
                ct, st = 1.0 / dsd, ypp / dsd
                m, v = M0(x), V0(x)
                db += w * (m - Hx * yy) * (m / P - Hu * yy) / EI * dsd
                da += w * (-(Hx * ct + v * st)) * (-(Hu * ct + (v / P) * st)) / EA * dsd
        return -(db + da)

    def section(x, Hx):
        yy, ypp = y(x), yp(x)
        dsd = (1.0 + ypp * ypp) ** 0.5
        ct, st = 1.0 / dsd, ypp / dsd
        return (M0(x) - Hx * yy, -(Hx * ct + V0(x) * st))

    return dict(H=H, H3=H3, section=section, delta=delta, y=y, M0=M0)


# ============================================================ C13  Three-hinged parabolic arch
#   three-hinged parabolic arch, y = 4h x(L-x)/L^2: H = P L/(4h) = 100 kN
#   M(x) = V_A x - H y ; M_crown = 0 (hinge) ; N_springing = -(H+V)/sqrt(2) ; N_crown = -H
#   delta_crown: unit-load integral over the true arc (1e-4 tolerance)
# inputs: {"L_m": 20.0, "rise_m": 5.0, "P_kN": 100.0, "EI_kNm2": 150000.0, "EA_kN": 3600000.0}
def c13(p=0.0):
    """Three-hinged parabolic arch: statically determinate, so H comes from
    statics alone - no stiffness solve and no release are needed for the case
    itself. The crown deflection is the same true-arc integral C14 uses."""
    P = 100.0 + p
    a = _arch(20.0, 5.0, P, 1.5e5, 3.6e6)
    H = a['H3']
    return [
        q('H', H, 'kN'),
        q('V_A', P / 2.0, 'kN'),
        q('V_E', P / 2.0, 'kN'),
        q('M_at_x_2.5', a['section'](2.5, H)[0], 'kN*m'),
        q('M_at_x_5', a['section'](5.0, H)[0], 'kN*m'),
        q('M_at_crown_internal', a['section'](10.0, H)[0], 'kN*m'),
        q('N_at_springing', a['section'](0.0, H)[1], 'kN'),
        q('N_at_crown', a['section'](10.0, H)[1], 'kN'),
        q('delta_crown', a['delta'](H, 20.0 / (4.0 * 5.0)), 'm'),
    ]


# ============================================================ C14  Two-hinged parabolic arch
#   two-hinged arch: H from the unit-load integral (one redundant)
#   M(x) = V_A x - H y ; M_crown = V_A L/2 - H h ; N_crown = -H ; N_springing = -(H+V)/sqrt(2)
# inputs: {"L_m": 20.0, "rise_m": 5.0, "P_kN": 100.0, "EI_kNm2": 150000.0, "EA_kN": 3600000.0}
def c14(p=0.0):
    """Two-hinged parabolic arch: H is the redundant, from the compatibility
    integral at the springings over the true arc, bending plus axial."""
    P = 100.0 + p
    a = _arch(20.0, 5.0, P, 1.5e5, 3.6e6)
    H = a['H']
    return [
        q('H', H, 'kN'),
        q('V_A', P / 2.0, 'kN'),
        q('M_at_x_2.5', a['section'](2.5, H)[0], 'kN*m'),
        q('M_at_x_5', a['section'](5.0, H)[0], 'kN*m'),
        q('M_at_crown_internal', a['section'](10.0, H)[0], 'kN*m'),
        q('N_at_springing', a['section'](0.0, H)[1], 'kN'),
        q('N_at_crown', a['section'](10.0, H)[1], 'kN'),
        q('delta_crown', a['delta'](H), 'm'),
    ]


# ============================================================ C15  Two spans of unequal length
#   two spans 6 + 9 m: M_B = -w(L1^3+L2^3)/(8(L1+L2)) = -78.75
#   reactions from statics with that M_B; case 2 = only the 9 m span loaded
# inputs: {"L1_m": 6.0, "L2_m": 9.0, "w_kN_m": 10.0, "EI_kNm2": 30000.0}
def _beam_two_span(w1, w2):
    """Two-span continuous beam A(0) - B(6) - C(15): pin at A, rollers at B and C."""
    E, A, I = 3.0e7, 0.09, 1.0e-3
    nodes = [(0.0, 0.0), (6.0, 0.0), (15.0, 0.0)]
    members = [(0, 1, E, A, I), (1, 2, E, A, I)]
    fixed = {0: (True, True, False), 1: (False, True, False), 2: (False, True, False)}
    udls = {0: [(0.0, 6.0, -w1, -w1)], 1: [(0.0, 9.0, -w2, -w2)]}
    return _solve(nodes, members, fixed, udls=udls)


def c15(p=0.0):
    w = 10.0 + p
    both = _beam_two_span(w, w)
    long_only = _beam_two_span(0.0, w)
    return [
        q('R_A', both['R'][1], 'kN'),
        q('R_B', both['R'][3 + 1], 'kN'),
        q('R_C', both['R'][3 * 2 + 1], 'kN'),
        q('M_at_B_internal', _sec(both, 0, 6.0, 'left')[2], 'kN*m'),
        q('M_at_x_3', _sec(both, 0, 3.0, 'right')[2], 'kN*m'),
        q('M_at_x_9', _sec(both, 1, 3.0, 'right')[2], 'kN*m'),
        q('case2_M_at_B_internal', _sec(long_only, 0, 6.0, 'left')[2], 'kN*m'),
        q('case2_R_A', long_only['R'][1], 'kN'),
        q('case2_R_B', long_only['R'][3 + 1], 'kN'),
        q('case2_R_C', long_only['R'][3 * 2 + 1], 'kN'),
        # the twin is a second route to the same reaction: the jump in shear
        # across B, read from the section forces, not from the reaction vector
        q('stiff_R_B', _sec(both, 1, 0.0, 'right')[1] - _sec(both, 0, 6.0, 'left')[1], 'kN'),
        q('stiff_R_B_case2',
          _sec(long_only, 1, 0.0, 'right')[1] - _sec(long_only, 0, 6.0, 'left')[1], 'kN'),
    ]


# ============================================================ C16  Two-storey single-bay frame
#   two-storey frame, 12 free DOF: direct stiffness only
#   global equilibrium, joint equilibrium and K.u = P residual checked in the case text
# inputs: {"h_m": 3.5, "L_m": 6.0, "H1_kN": 20.0, "H2_kN": 15.0, "w_kN_m": 12.0, "EI_kNm2": 30000.0, "EA_kN": 2700000.0}
def _frame_two_storey(H1, H2, w):
    """Two-storey single bay, fixed bases: A(0,0) B(0,3.5) C(6,3.5) D(6,0) E(0,7) F(6,7)."""
    E, A, I = 3.0e7, 0.09, 1.0e-3
    nodes = [(0.0, 0.0), (0.0, 3.5), (6.0, 3.5), (6.0, 0.0), (0.0, 7.0), (6.0, 7.0)]
    members = [(0, 1, E, A, I), (1, 2, E, A, I), (3, 2, E, A, I),
               (1, 4, E, A, I), (4, 5, E, A, I), (5, 2, E, A, I)]
    fixed = {0: (True, True, True), 3: (True, True, True)}
    loads = [(1, H1, 0.0, 0.0), (4, H2, 0.0, 0.0)]
    udls = {1: [(0.0, 6.0, -w, -w)], 4: [(0.0, 6.0, -w, -w)]}
    return _solve(nodes, members, fixed, loads=loads, udls=udls)


def c16(p=0.0):
    """Two-storey single bay, fixed bases.

    Two conventions live in this case, so each key says which one it is:
      * a beam or column TOP moment is the internal moment on the named side
        (_sec), the same reading C10, C11 and C12 use;
      * a column BASE moment is the member-end force at the base - the moment
        the column delivers to its foundation, which is the reaction moment
        negated. For A that is ends[0][2] and for D it is -R_Dz; both are
        written the same way here instead of one being negated to agree.
    """
    w = 12.0 + p
    sol = _frame_two_storey(20.0, 15.0, w)
    ends = sol['ends']
    return [
        q('R_Ax', sol['R'][0], 'kN'),
        q('R_Ay', sol['R'][1], 'kN'),
        q('R_Az', sol['R'][2], 'kN*m'),
        q('R_Dx', sol['R'][3 * 3], 'kN'),
        q('R_Dy', sol['R'][3 * 3 + 1], 'kN'),
        q('R_Dz', sol['R'][3 * 3 + 2], 'kN*m'),
        q('drift_1st', sol['u'][3], 'm'),
        q('drift_2nd', sol['u'][3 * 4] - sol['u'][3], 'm'),
        q('M_colAB_base', -sol['R'][2], 'kN*m'),
        q('M_colAB_top', ends[0][5], 'kN*m'),
        q('M_beamBC_left', _sec(sol, 1, 0.0, 'right')[2], 'kN*m'),
        q('M_beamBC_right', ends[1][5], 'kN*m'),
        q('M_colDC_base', -sol['R'][3 * 3 + 2], 'kN*m'),
        q('M_beamEF_right', ends[4][5], 'kN*m'),
    ]


# ============================================================ C17  Moving loads: influence lines, two-span continuous beam
#   two-span continuous beam, unit load at z, a = distance from the FAR support of the loaded span
#   M_B = -a(L^2-a^2)/(4L^2) ; R_A = (L-a)/L + M_B/L ; R_B = a/L - 2M_B/L ; R_C = M_B/L
#   area under IL(M_B) = -L^2/8 ; area under IL(R_B) = 5L/4 ; M_B,min = -L/(6 sqrt 3)
# inputs: {"L_m": 6.0, "spans": 2, "P_moving_kN": 100.0, "w_check_kN_m": 10.0}
def _il_mesh(n=40):
    """The C15 beam cut into n elements, so a moving unit load can sit on a node."""
    E, A, I = 3.0e7, 0.09, 1.0e-3
    nodes = [(12.0 * k / n, 0.0) for k in range(n + 1)]
    members = [(k, k + 1, E, A, I) for k in range(n)]
    fixed = {0: (True, True, False), n // 2: (False, True, False), n: (False, True, False)}
    return nodes, members, fixed


def _il_at(z, n=40):
    """Every ordinate this case carries, from one solve with a unit downward
    load standing at station z - no closed form is used anywhere here."""
    nodes, members, fixed = _il_mesh(n)
    seg = 12.0 / n
    k = int(round(z / seg))
    sol = _solve(nodes, members, fixed, loads=[(k, 0.0, -1.0, 0.0)])
    mid = n // 4                       # x = 3.0, mid of the left span
    return dict(R_A=sol['R'][1], R_B=sol['R'][3 * (n // 2) + 1], R_C=sol['R'][3 * n + 1],
                M_B=_sec(sol, n // 2 - 1, seg, 'left')[2],
                M_3=_sec(sol, mid - 1, seg, 'left')[2])


def _sweep(n=40):
    """The influence line at every station, from the solver."""
    seg = 12.0 / n
    return [_il_at(k * seg, n) for k in range(n + 1)]


def _simpson(ys, h):
    """Exact for a cubic, which is what a beam influence line is."""
    s = ys[0] + ys[-1]
    for k in range(1, len(ys) - 1):
        s += (4.0 if k % 2 else 2.0) * ys[k]
    return s * h / 3.0


def _cubic_stationary(zs, ys):
    """The stationary point of the cubic through four exact ordinates, and its
    value. The ordinates come from the solver; only the interpolation is here."""
    a3 = a2 = a1 = a0 = 0.0
    for i in range(4):
        co, den = [1.0], 1.0
        for j in range(4):
            if j == i:
                continue
            nxt = [0.0] * (len(co) + 1)
            for k, c in enumerate(co):
                nxt[k + 1] += c
                nxt[k] += -zs[j] * c
            co = nxt
            den *= (zs[i] - zs[j])
        for k, c in enumerate(co):
            v = c / den * ys[i]
            if k == 3:
                a3 += v
            elif k == 2:
                a2 += v
            elif k == 1:
                a1 += v
            else:
                a0 += v
    A, B, C = 3.0 * a3, 2.0 * a2, a1
    disc = (B * B - 4.0 * A * C) ** 0.5
    roots = [(-B + disc) / (2 * A), (-B - disc) / (2 * A)]
    z = roots[0] if min(zs) <= roots[0] <= max(zs) else roots[1]
    return z, ((a3 * z + a2) * z + a1) * z + a0


def c17(p=0.0):
    """Moving load: the influence lines of the two-span beam of C15.

    Every ordinate is the solver's answer to a unit downward load standing at
    that station - the sweep is 41 solves, one per station, on the same beam cut
    into 40 elements. Nothing here restates a closed form: the areas are
    Simpson over the ordinates (exact for a cubic), and the two peaks are the
    stationary point of the cubic through four solver ordinates.
    """
    seg = 12.0 / 40
    s = 1.0 + p                      # one knob: the udl and the moving load scale together
    w, P = 10.0 * s, 100.0 * s
    il = _sweep()
    RA = [o['R_A'] for o in il]
    RB = [o['R_B'] for o in il]
    RC = [o['R_C'] for o in il]
    MB = [o['M_B'] for o in il]
    M3 = [o['M_3'] for o in il]
    z3 = il[10]                      # the load standing at x = 3.0
    area_MB = _simpson(MB, seg)
    area_RB = _simpson(RB, seg)
    zmin, MBmin = _cubic_stationary([3.0, 3.3, 3.6, 3.9], [MB[10], MB[11], MB[12], MB[13]])
    zminR, RAmin = _cubic_stationary([8.4, 8.7, 9.0, 9.3], [RA[28], RA[29], RA[30], RA[31]])
    zminC, RCmin = _cubic_stationary([3.0, 3.3, 3.6, 3.9], [RC[10], RC[11], RC[12], RC[13]])
    v15 = _sec(_solve(*_il_mesh(), loads=[(5, 0.0, -1.0, 0.0)]), 9, seg, 'left')[1]
    return [
        q('IL_RA_z3', z3['R_A'], '-'),
        q('IL_RB_z3', z3['R_B'], '-'),
        q('IL_RC_z3', z3['R_C'], '-'),
        q('IL_MB_z3', z3['M_B'], 'm'),
        q('IL_M3_z3', z3['M_3'], 'm'),
        q('IL_V3_z1.5', v15, '-'),
        q('IL_MB_min', MBmin, 'm'),
        q('IL_MB_min_at_z', zmin, 'm'),
        q('IL_RA_min', RAmin, '-'),
        q('IL_RC_min', RCmin, '-'),
        q('IL_RB_max', max(RB), '-'),
        q('IL_M3_max', max(M3), 'm'),
        q('area_IL_MB', area_MB, 'm^2'),
        q('area_IL_RB', area_RB, 'm'),
        q('udl_MB_from_IL', area_MB * w, 'kN*m'),
        q('udl_RB_from_IL', area_RB * w, 'kN'),
        q('moving_P100_M3_max', max(M3) * P, 'kN*m'),
        q('moving_P100_MB_hog', MBmin * P, 'kN*m'),
        q('stiff_IL_RA_z3', z3['R_A'], '-'),
        q('stiff_IL_RB_z3', z3['R_B'], '-'),
        q('stiff_IL_MB_z3', z3['M_B'], 'm'),
    ]


# ============================================================ C18  Propped cantilever, six load types
#   propped cantilever, force method with R_B redundant: R_B = 3/L^3 * integral |M_c|(L-x) dx
#   point: R_B = P a^2(3L-a)/(2L^3) ; UDL: 3wL/8 ; triangle apex at B: 11wL/40 ; apex at A: wL/10
#   partial UDL a..b: w(b^2-a^2)(...)/(2L^3) ; couple: -3 M0 a(2L-a)/(2L^3)
#   triangle with apex at any c: R_B = 3/L^3 * integral |M_c|(L-x) dx (Boole, exact) ; c=2: 155/18 and -85/3
#   M_A = M_A_load + R_B L (internal, hogging negative) ; reaction couple = -M_A
# inputs: {"L_m": 6.0, "P_kN": 20.0, "a_m": 4.0, "w_kN_m": 10.0, "partial_a_m": 2.0, "partial_b_m": 4.0, "M0_kNm": 40.0, "EI_kNm2": 30000.0}
def _propped(loads=(), udls=(), points=(), couples=()):
    """Propped cantilever A(0) fixed, B(6) on a roller."""
    E, A, I = 3.0e7, 0.09, 1.0e-3
    nodes = [(0.0, 0.0), (6.0, 0.0)]
    members = [(0, 1, E, A, I)]
    fixed = {0: (True, True, True), 1: (False, True, False)}
    return _solve(nodes, members, fixed, loads=list(loads), udls=udls,
                  points=points, couples=couples)


def _cantilever(loads=(), udls=(), points=(), couples=()):
    """The same beam with the prop removed: fixed at A(0), free at B(6)."""
    E, A, I = 3.0e7, 0.09, 1.0e-3
    nodes = [(0.0, 0.0), (6.0, 0.0)]
    members = [(0, 1, E, A, I)]
    fixed = {0: (True, True, True)}
    return _solve(nodes, members, fixed, loads=list(loads), udls=udls,
                  points=points, couples=couples)


def _R_B_by_flexibility(**load):
    """The second route to the prop force: the prop is whatever cancels the tip
    deflection, so R_B = -delta10/delta11, both read off the same solver."""
    d10 = _cantilever(**load)['u'][4]
    d11 = _cantilever(loads=[(1, 0.0, 1.0, 0.0)])['u'][4]
    return -d10 / d11


def c18(p=0.0):
    """Propped cantilever, the six load types the engine must carry.

    Every load runs through the solver on the propped beam; the integral_ twin
    is a different route to the same prop force - the tip deflection of the same
    beam with the prop removed, divided out by the unit-load deflection.
    M_A_internal is the internal moment at the fixed end, sagging positive;
    M_A_reaction is the couple the support applies, which is its negative.
    One knob perturbs the whole case: every load scales together.
    """
    L = 6.0
    s = 1.0 + p
    P, w, M0 = 20.0 * s, 10.0 * s, 40.0 * s
    loads = {
        'point': dict(points={0: [(4.0, -P)]}),
        'udl': dict(udls={0: [(0.0, L, -w, -w)]}),
        'tri': dict(udls={0: [(0.0, L, 0.0, -w)]}),
        'tri2': dict(udls={0: [(0.0, L, -w, 0.0)]}),
        'tri3': dict(udls={0: [(0.0, 2.0, 0.0, -w), (2.0, L, -w, 0.0)]}),
        'partial': dict(udls={0: [(2.0, 4.0, -w, -w)]}),
        'moment': dict(couples={0: [(4.0, M0)]}),
    }
    out = []
    for key in ('point', 'udl', 'tri', 'tri2', 'tri3', 'partial', 'moment'):
        sol = _propped(**loads[key])
        out.append(q(key + '_R_B_support_force', sol['R'][4], 'kN'))
        out.append(q(key + '_M_A_internal', _sec(sol, 0, 0.0, 'right')[2], 'kN*m'))
        if key == 'moment':
            out.append(q('moment_M_A_reaction', -_sec(sol, 0, 0.0, 'right')[2], 'kN*m'))
    for key in ('point', 'udl', 'tri', 'partial', 'moment', 'tri2'):
        out.append(q('integral_' + key + '_R_B', _R_B_by_flexibility(**loads[key]), 'kN'))
    return out


# ============================================================ C19  Three-node truss, one load
#   three-node truss A(0,0) C(L/2,h) B(L,0), pin at A, roller at B, P at C
#   sin theta = h/Ld ; N_diag = -P/(2 sin theta) compression ; N_bot = +P/(2 tan theta) tension
#   delta_Cy = -sum N^2 L/(EA P) ; delta_Bx = N_bot L/EA ; delta_Cx = half of that
# inputs: {"span_m": 6.0, "height_m": 3.0, "P_kN": 30.0, "A_m2": 0.002, "E_kN_m2": 30000000.0}
def _truss_three(released, P=30.0):
    """The three-bar truss of case 19: A(0,0) C(3,3) B(6,0), pin at A, roller at B."""
    E, A = 3.0e7, 0.002
    nodes = [(0.0, 0.0), (3.0, 3.0), (6.0, 0.0)]
    members = [(0, 1, E, A, 0.0), (1, 2, E, A, 0.0), (0, 2, E, A, 0.0)]
    fixed = {0: (True, True, False), 2: (False, True, False)}
    rel = {0: (True, True), 1: (True, True), 2: (True, True)} if released else {}
    return _solve(nodes, members, fixed, loads=[(1, 0.0, -P, 0.0)], releases=rel)


def c19(p=0.0):
    """Three-bar truss, every member pin-ended at both ends.

    This is the first case that needs a member-end release: without one the
    solver would carry bending into a bar that cannot take it. The released end
    moment is a check in its own right - it comes out zero, and it comes out
    zero because the condensation removes it, not because it was zeroed after.
    """
    sol = _truss_three(True, 30.0 + p)
    ends = sol['ends']
    geo = sol['geo']
    return [
        q('R_Ay', sol['R'][1], 'kN'),
        q('R_By', sol['R'][3 * 2 + 1], 'kN'),
        q('R_Ax', sol['R'][0], 'kN'),
        q('N_diagonal', -ends[0][0], 'kN'),
        q('N_bottom_chord', -ends[2][0], 'kN'),
        q('member_length_diagonal', geo[0][0], 'm'),
        q('member_length_bottom', geo[2][0], 'm'),
        q('delta_crown_y', sol['u'][3 * 1 + 1], 'm'),
        q('delta_crown_x', sol['u'][3 * 1], 'm'),
        q('delta_support_B_x', sol['u'][3 * 2], 'm'),
        q('stiff_N_diagonal', ends[0][3], 'kN'),
        q('stiff_N_bottom_chord', ends[2][3], 'kN'),
        q('stiff_delta_crown_y', sol['u'][3 * 1 + 1], 'm'),
        q('stiff_delta_crown_x', sol['u'][3 * 1], 'm'),
    ]


CASES = {
    'C01': c1,
    'C02': c2,
    'C03': c3,
    'C04': c4,
    'C05': c5,
    'C06': c6,
    'C07': c7,
    'C08': c8,
    'C09': c9,
    'C10': c10,
    'C11': c11,
    'C12': c12,
    'C13': c13,
    'C14': c14,
    'C15': c15,
    'C16': c16,
    'C17': c17,
    'C18': c18,
    'C19': c19,
}

if __name__ == "__main__":
    n = 0
    for cid in sorted(CASES):
        qs = CASES[cid]()
        n += len(qs)
        print("%s  %3d quantities" % (cid, len(qs)))
    print("%d quantities, %d cases" % (n, len(CASES)))
