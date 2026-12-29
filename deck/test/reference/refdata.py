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

def q(name, value, unit, tol=1e-9):
    return dict(name=name, value=float(value), unit=unit, tol=tol)

# ============================================================ C01  Simply supported beam, central point load
#   R_A = R_B = P/2 ; M_mid = P*L/4 ; V left/right of the load = +/-P/2
#   delta_mid = -P*L^3/(48 EI) ; theta_A = -P*L^2/(16 EI) ; M(x) = P*x/2 for x <= L/2
#   stiff_*: direct stiffness, 5 nodes (cross-check, not a target)
# inputs: {"L_m": 6.0, "P_kN": 50.0, "E_kN_m2": 30000000.0, "I_m4": 0.001, "EI_kNm2": 30000.0}
def c1():
    return [
        q('R_A', 25.0, 'kN', 1e-09),
        q('R_B', 25.0, 'kN', 1e-09),
        q('M_midspan', 75.0, 'kN*m', 1e-09),
        q('V_left_of_load', 25.0, 'kN', 1e-09),
        q('V_right_of_load', -25.0, 'kN', 1e-09),
        q('delta_midspan', -0.0075, 'm', 1e-09),
        q('theta_A', -0.00375, 'rad', 1e-09),
        q('stiff_theta_A', -0.003749999999999992, 'rad', 1e-09),
        q('M_at_x_1.5', 37.5, 'kN*m', 1e-09),
        q('stiff_delta_midspan', -0.007499999999999983, 'm', 1e-09),
    ]

# ============================================================ C02  Simply supported beam, uniform load
#   R_A = R_B = w*L/2 ; M_mid = w*L^2/8 ; delta_mid = -5w*L^4/(384 EI)
#   theta_A = -w*L^3/(24 EI)
# inputs: {"L_m": 6.0, "w_kN_m": 10.0, "E_kN_m2": 30000000.0, "I_m4": 0.001, "EI_kNm2": 30000.0}
def c2():
    return [
        q('R_A', 30.0, 'kN', 1e-09),
        q('R_B', 30.0, 'kN', 1e-09),
        q('M_midspan', 45.0, 'kN*m', 1e-09),
        q('V_at_support', 30.0, 'kN', 1e-09),
        q('V_at_support_left', 30.0, 'kN', 1e-09),
        q('V_at_support_right', -30.0, 'kN', 1e-09),
        q('delta_midspan', -0.005625, 'm', 1e-09),
        q('theta_A', -0.003, 'rad', 1e-09),
        q('stiff_delta_midspan', -0.005624999999999988, 'm', 1e-09),
    ]

# ============================================================ C03  Cantilever, tip point load
#   R_A = P ; M_fixity = -P*L ; delta_tip = -P*L^3/(3 EI) ; theta_tip = -P*L^2/(2 EI)
# inputs: {"L_m": 3.0, "P_kN": 20.0, "E_kN_m2": 30000000.0, "I_m4": 0.001, "EI_kNm2": 30000.0}
def c3():
    return [
        q('R_A', 20.0, 'kN', 1e-09),
        q('M_fixity', -60.0, 'kN*m', 1e-09),
        q('V', 20.0, 'kN', 1e-09),
        q('delta_tip', -0.006, 'm', 1e-09),
        q('theta_tip', -0.003, 'rad', 1e-09),
        q('stiff_delta_tip', -0.006000000000000035, 'm', 1e-09),
    ]

# ============================================================ C04  Cantilever, uniform load
#   R_A = w*L ; M_fixity = -w*L^2/2 ; delta_tip = -w*L^4/(8 EI) ; theta_tip = -w*L^3/(6 EI)
# inputs: {"L_m": 3.0, "w_kN_m": 10.0, "E_kN_m2": 30000000.0, "I_m4": 0.001, "EI_kNm2": 30000.0}
def c4():
    return [
        q('R_A', 30.0, 'kN', 1e-09),
        q('M_fixity', -45.0, 'kN*m', 1e-09),
        q('delta_tip', -0.003375, 'm', 1e-09),
        q('theta_tip', -0.0015, 'rad', 1e-09),
        q('stiff_delta_tip', -0.0033750000000000208, 'm', 1e-09),
    ]

# ============================================================ C05  Simply supported beam, applied end moment
#   couple M0 at B (counter-clockwise): R_B = -M0/L , R_A = +M0/L
#   M(x) = M0*x/L ; delta_max = -M0*L^2/(9*sqrt(3) EI) at x = L/sqrt(3)
#   theta_A = -M0*L/(6 EI) ; theta_B = +M0*L/(3 EI)
# inputs: {"L_m": 6.0, "M0_kNm": 40.0, "E_kN_m2": 30000000.0, "I_m4": 0.001, "EI_kNm2": 30000.0}
def c5():
    return [
        q('R_A', 6.666666666666667, 'kN', 1e-09),
        q('R_B', -6.666666666666667, 'kN', 1e-09),
        q('M_applied_at_B', 40.0, 'kN*m', 1e-09),
        q('M_at_B_internal', 40.0, 'kN*m', 1e-09),
        q('M_member_end_on_joint_at_B', -40.0, 'kN*m', 1e-09),
        q('V', 6.666666666666667, 'kN', 1e-09),
        q('delta_max', -0.0030792014356780043, 'm', 1e-09),
        q('x_delta_max', 3.464101615137755, 'm', 1e-09),
        q('theta_A', -0.0013333333333333333, 'rad', 1e-09),
        q('theta_B', 0.0026666666666666666, 'rad', 1e-09),
        q('stiff_delta_max', -0.0030792014356771217, 'm', 1e-09),
    ]

# ============================================================ C06  Two equal spans, continuous, uniform load
#   two equal spans, continuous over B (no release): M_B = -w*L^2/8
#   R_A = R_C = 3wL/8 ; R_B = 10wL/8 ; M_max+ = 9w*L^2/128 at x = 3L/8
#   delta_max = -0.00541657 w L^4/EI at x = 0.4215 L
# inputs: {"L_m": 6.0, "spans": 2, "w_kN_m": 10.0, "E_kN_m2": 30000000.0, "I_m4": 0.001, "EI_kNm2": 30000.0}
def c6():
    return [
        q('R_A', 22.5, 'kN', 1e-09),
        q('R_B', 75.0, 'kN', 1e-09),
        q('R_C', 22.5, 'kN', 1e-09),
        q('M_at_B_internal', -45.0, 'kN*m', 1e-09),
        q('M_max_positive', 25.3125, 'kN*m', 1e-09),
        q('x_M_max', 2.25, 'm', 1e-09),
        q('delta_max', -0.002339764533718011, 'm', 1e-09),
        q('x_delta_max', 2.5292109924517607, 'm', 1e-09),
        q('stiff_delta_max', -0.0023397645336676065, 'm', 1e-09),
    ]

# ============================================================ C07  Propped cantilever, uniform load
#   propped cantilever: M_A = -w*L^2/8 ; R_A = 5wL/8 ; R_B = 3wL/8
#   M_max+ = 9w*L^2/128 at 3L/8 ; v_max = -0.0054161 w L^4/EI at 0.5785 L
#   theta_B = +w*L^3/(48 EI)
# inputs: {"L_m": 6.0, "w_kN_m": 10.0, "E_kN_m2": 30000000.0, "I_m4": 0.001, "EI_kNm2": 30000.0}
def c7():
    return [
        q('R_A', 37.5, 'kN', 1e-09),
        q('R_B', 22.5, 'kN', 1e-09),
        q('M_at_A', -45.0, 'kN*m', 1e-09),
        q('M_max_positive', 25.3125, 'kN*m', 1e-09),
        q('x_M_max', 3.75, 'm', 1e-09),
        q('delta_max', -0.0023397645337180114, 'm', 1e-09),
        q('x_delta_max', 3.4707890075482393, 'm', 1e-09),
        q('theta_B', 0.0015, 'rad', 1e-09),
        q('stiff_delta_max', -0.002339764533667807, 'm', 1e-09),
    ]

# ============================================================ C08  Statically determinate truss (4-panel Pratt)
#   method of joints: R = P/2 ; top chord -P ; diagonals +/-P/sqrt(2) ; bottom chord +P/2
#   delta_crown_y = -P*L_eff^3/(48 EI_eff) style closed form; see the case text
# inputs: {"panel_m": 3.0, "height_m": 3.0, "span_m": 12.0, "A_m2": 0.002, "E_kN_m2": 30000000.0, "P_kN": 40.0}
def c8():
    return [
        q('R_Ay', 20.0, 'kN', 1e-09),
        q('R_Ey', 20.0, 'kN', 1e-09),
        q('N_B1B2', 20.000000000000064, 'kN', 1e-09),
        q('N_B2B3', 20.000000000000064, 'kN', 1e-09),
        q('N_T1T2', -40.00000000000011, 'kN', 1e-09),
        q('N_T2T3', -40.00000000000011, 'kN', 1e-09),
        q('N_vertical_B2T1', 0.0, 'kN', 1e-09),
        q('N_D1_B1T1', -28.284271247461973, 'kN', 1e-09),
        q('N_D2_T1B3', 28.284271247461966, 'kN', 1e-09),
        q('N_D4_T3B5', -28.284271247461998, 'kN', 1e-09),
        q('delta_crown_y', -0.01165685424949241, 'm', 1e-09),
        q('delta_support_E_x', 0.004000000000000014, 'm', 1e-09),
    ]

# ============================================================ C09  Statically indeterminate truss (cross-braced panel)
#   one redundant (force method): the cross-braced panel carries P between the two diagonals
#   N_AB = 26.893398 kN etc.; exact closed form in the case text
# inputs: {"panel_m": 3.0, "A_m2": 0.002, "E_kN_m2": 30000000.0, "P_kN": 30.0}
def c9():
    return [
        q('R_Ax', -30.0, 'kN', 1e-09),
        q('R_Ay', 0.0, 'kN', 1e-09),
        q('R_By', 0.0, 'kN', 1e-09),
        q('N_AB', 26.89339828220179, 'kN', 1e-09),
        q('N_BC', -3.1066017177982146, 'kN', 1e-09),
        q('N_CD', -3.106601717798214, 'kN', 1e-09),
        q('N_DA', -3.1066017177982146, 'kN', 1e-09),
        q('N_AC', 4.393398282201787, 'kN', 1e-09),
        q('N_BD', 4.393398282201787, 'kN', 1e-09),
        q('delta_B_x', 0.0013446699141100894, 'm', 1e-09),
        q('delta_C_x', 0.0005946699141100893, 'm', 1e-09),
        q('delta_C_y', -0.00015533008588991074, 'm', 1e-09),
    ]

# ============================================================ C10  Portal frame, pinned bases
#   pinned-base portal: slope-deflection with A -> infinity
#   gravity: M_beam_end = -w L^2/12 * k ; lateral: sway = H h^3/(12 EI) * k
#   *_closed_form twins assume axially rigid members (0.05-0.6 % apart from the stiffness value)
# inputs: {"h_m": 4.0, "L_m": 6.0, "w_kN_m": 15.0, "H_kN": 20.0, "E_kN_m2": 30000000.0, "A_m2": 0.09, "I_m4": 0.001}
def c10():
    return [
        q('gravity_M_beam_end', -31.138875540605476, 'kN*m', 1e-09),
        q('gravity_M_beam_end_closed_form', -31.153846153846153, 'kN*m', 0.005),
        q('gravity_M_midspan', 36.36112445939452, 'kN*m', 1e-09),
        q('gravity_R_Ay', 45.0, 'kN', 1e-09),
        q('gravity_R_Ax', 7.784718885151369, 'kN', 1e-09),
        q('gravity_delta_midspan', -0.0038333353355758447, 'm', 1e-09),
        q('lateral_M_col_top', 40.019221528111686, 'kN*m', 1e-09),
        q('lateral_M_col_top_closed_form', 40.0, 'kN*m', 0.005),
        q('lateral_sway', 0.012481887664801924, 'm', 1e-09),
        q('lateral_sway_closed_form', 0.012444444444444445, 'm', 0.005),
        q('lateral_R_Dy', 13.333333333333396, 'kN', 1e-09),
        q('combined_R_Ax', -2.2200864968765543, 'kN', 1e-09),
        q('combined_R_Ay', 31.666666666666615, 'kN', 1e-09),
        q('combined_R_Dy', 58.333333333333385, 'kN', 1e-09),
    ]

# ============================================================ C11  Portal frame, fixed bases
#   fixed-base portal: degree 3; slope-deflection closed form vs direct stiffness
#   lateral: M_base = -H h/2 * k ; sway = H h^3/(24 EI) * k
# inputs: {"h_m": 4.0, "L_m": 6.0, "w_kN_m": 15.0, "H_kN": 20.0, "E_kN_m2": 30000000.0, "A_m2": 0.09, "I_m4": 0.001}
def c11():
    return [
        q('gravity_M_beam_end', -33.71055707051032, 'kN*m', 1e-09),
        q('gravity_M_beam_end_closed_form', -33.75, 'kN*m', 0.005),
        q('gravity_M_col_base', 16.77639267627581, 'kN*m', 1e-09),
        q('gravity_M_col_base_closed_form', 16.875, 'kN*m', 0.01),
        q('gravity_M_midspan', 33.78944292948968, 'kN*m', 1e-09),
        q('gravity_delta_midspan', -0.003447583106090118, 'm', 1e-09),
        q('lateral_M_col_base', -24.09369883664374, 'kN*m', 1e-09),
        q('lateral_M_col_base_closed_form', -24.0, 'kN*m', 0.005),
        q('lateral_M_col_top', 16.015377906635678, 'kN*m', 1e-09),
        q('lateral_sway', 0.0028597350903690486, 'm', 1e-09),
        q('lateral_sway_closed_form', 0.0028444444444444446, 'm', 0.005),
        q('combined_R_Ax', 2.5944682508766768, 'kN', 1e-09),
        q('combined_R_Ay', 39.671928959052885, 'kN', 1e-09),
    ]

# ============================================================ C12  Gable frame, pinned bases
#   gable frame, pinned bases, 11 free DOF; direct stiffness only
#   flat-ridge limit reproduces the portal frame of case 10 to 0.06 %
# inputs: {"span_m": 12.0, "eave_m": 4.0, "ridge_m": 6.0, "w_kN_m": 10.0, "H_kN": 15.0, "E_kN_m2": 30000000.0, "A_m2": 0.09, "I_m4": 0.001}
def c12():
    return [
        q('gravity_M_rafter_at_B', -87.74071301702976, 'kN*m', 1e-09),
        q('gravity_M_ridge', 48.388930474454725, 'kN*m', 1e-09),
        q('gravity_R_Ax', 21.935178254257444, 'kN', 1e-09),
        q('gravity_R_Ay', 59.99999999999993, 'kN', 1e-09),
        q('gravity_ux_B', -0.006892296075750181, 'm', 1e-09),
        q('gravity_uy_ridge', -0.020990194673399753, 'm', 1e-09),
        q('lateral_M_col_top', 35.58217030347235, 'kN*m', 1e-09),
        q('lateral_ux_B', 0.014323747501386696, 'm', 1e-09),
        q('combined_R_Ax', 13.039635678389356, 'kN', 1e-09),
        q('combined_R_Ay', 54.99999999999991, 'kN', 1e-09),
        q('combined_R_Ex', -28.039635678389345, 'kN', 1e-09),
        q('combined_R_Ey', 64.99999999999986, 'kN', 1e-09),
        q('combined_M_rafter_CD_at_D', -112.1585427135573, 'kN*m', 1e-09),
    ]

# ============================================================ C13  Three-hinged parabolic arch
#   three-hinged parabolic arch, y = 4h x(L-x)/L^2: H = P L/(4h) = 100 kN
#   M(x) = V_A x - H y ; M_crown = 0 (hinge) ; N_springing = -(H+V)/sqrt(2) ; N_crown = -H
#   delta_crown: unit-load integral over the true arc (1e-4 tolerance)
# inputs: {"L_m": 20.0, "rise_m": 5.0, "P_kN": 100.0, "EI_kNm2": 150000.0, "EA_kN": 3600000.0}
def c13():
    return [
        q('H', 100.0, 'kN', 1e-09),
        q('V_A', 50.0, 'kN', 1e-09),
        q('V_E', 50.0, 'kN', 1e-09),
        q('M_at_x_2.5', -93.75, 'kN*m', 1e-09),
        q('M_at_x_5', -125.0, 'kN*m', 1e-09),
        q('M_at_crown', 0.0, 'kN*m', 1e-09),
        q('N_at_springing', -106.06601717798212, 'kN', 1e-09),
        q('N_at_crown', -100.0, 'kN', 1e-09),
        q('delta_crown', -0.013321250497208887, 'm', 0.0001),
    ]

# ============================================================ C14  Two-hinged parabolic arch
#   two-hinged arch: H from the unit-load integral (one redundant)
#   M(x) = V_A x - H y ; M_crown = V_A L/2 - H h ; N_crown = -H ; N_springing = -(H+V)/sqrt(2)
# inputs: {"L_m": 20.0, "rise_m": 5.0, "P_kN": 100.0, "EI_kNm2": 150000.0, "EA_kN": 3600000.0}
def c14():
    return [
        q('H', 77.10533743816937, 'kN', 1e-09),
        q('V_A', 50.0, 'kN', 1e-09),
        q('M_at_x_2.5', -43.667925645995496, 'kN*m', 1e-09),
        q('M_at_x_5', -39.14501539313517, 'kN*m', 1e-09),
        q('M_at_crown', 114.47331280915313, 'kN*m', 1e-09),
        q('N_at_springing', -89.87704602753391, 'kN', 1e-09),
        q('N_at_crown', -77.10533743816937, 'kN', 1e-09),
        q('delta_crown', -0.0033573681875973802, 'm', 0.0001),
    ]

# ============================================================ C15  Two spans of unequal length
#   two spans 6 + 9 m: M_B = -w(L1^3+L2^3)/(8(L1+L2)) = -78.75
#   reactions from statics with that M_B; case 2 = only the 9 m span loaded
# inputs: {"L1_m": 6.0, "L2_m": 9.0, "w_kN_m": 10.0, "EI_kNm2": 30000.0}
def c15():
    return [
        q('R_A', 16.875, 'kN', 1e-09),
        q('R_B', 96.875, 'kN', 1e-09),
        q('R_C', 36.25, 'kN', 1e-09),
        q('M_at_B_internal', -78.75, 'kN*m', 1e-09),
        q('M_at_x_3', 5.625, 'kN*m', 1e-09),
        q('M_at_x_9', 37.5, 'kN*m', 1e-09),
        q('case2_M_at_B_internal', -60.75, 'kN*m', 1e-09),
        q('case2_R_A', -10.125, 'kN', 1e-09),
        q('case2_R_B', 61.875, 'kN', 1e-09),
        q('case2_R_C', 38.25, 'kN', 1e-09),
        q('stiff_R_B', 96.87499999999983, 'kN', 1e-09),
        q('stiff_R_B_case2', 61.87499999999983, 'kN', 1e-09),
    ]

# ============================================================ C16  Two-storey single-bay frame
#   two-storey frame, 12 free DOF: direct stiffness only
#   global equilibrium, joint equilibrium and K.u = P residual checked in the case text
# inputs: {"h_m": 3.5, "L_m": 6.0, "H1_kN": 20.0, "H2_kN": 15.0, "w_kN_m": 12.0, "EI_kNm2": 30000.0, "EA_kN": 2700000.0}
def c16():
    return [
        q('R_Ax', -12.946968223621088, 'kN', 1e-09),
        q('R_Ay', 56.0060741886163, 'kN', 1e-09),
        q('R_Az', 34.2058369206605, 'kN*m', 1e-09),
        q('R_Dx', -22.053031776379306, 'kN', 1e-09),
        q('R_Dy', 87.99392581138369, 'kN', 1e-09),
        q('R_Dz', 44.830608211039774, 'kN*m', 1e-09),
        q('drift_1st', 0.0038997958013695525, 'm', 1e-09),
        q('drift_2nd', 0.0037453691017961133, 'm', 1e-09),
        q('M_colAB_base', -34.20583692066051, 'kN*m', 1e-09),
        q('M_colAB_top', 11.1085518620133, 'kN*m', 1e-09),
        q('M_beamBC_left', -1.9830597300649373, 'kN*m', 1e-09),
        q('M_beamBC_right', -63.82096035516285, 'kN*m', 1e-09),
        q('M_colDC_base', -44.83060821103959, 'kN*m', 1e-09),
        q('M_beamEF_right', -46.05101721658653, 'kN*m', 1e-09),
    ]

# ============================================================ C17  Moving loads: influence lines, two-span continuous beam
#   two-span continuous beam, unit load at z, a = distance from the FAR support of the loaded span
#   M_B = -a(L^2-a^2)/(4L^2) ; R_A = (L-a)/L + M_B/L ; R_B = a/L - 2M_B/L ; R_C = M_B/L
#   area under IL(M_B) = -L^2/8 ; area under IL(R_B) = 5L/4 ; M_B,min = -L/(6 sqrt 3)
# inputs: {"L_m": 6.0, "spans": 2, "P_moving_kN": 100.0, "w_check_kN_m": 10.0}
def c17():
    return [
        q('IL_RA_z3', 0.40625, '-', 1e-09),
        q('IL_RB_z3', 0.6875, '-', 1e-09),
        q('IL_RC_z3', -0.09375, '-', 1e-09),
        q('IL_MB_z3', -0.5625, 'm', 1e-09),
        q('IL_M3_z3', 1.21875, 'm', 1e-09),
        q('IL_V3_z1.5', -0.30859375, '-', 1e-09),
        q('IL_MB_min', -0.5773502691896257, 'm', 1e-09),
        q('IL_MB_min_at_z', 3.464101615137755, 'm', 1e-09),
        q('IL_RA_min', -0.09622504486493762, '-', 1e-09),
        q('IL_RC_min', -0.09622504486493762, '-', 1e-09),
        q('IL_RB_max', 1.0, '-', 1e-09),
        q('IL_M3_max', 1.21875, 'm', 1e-09),
        q('area_IL_MB', -4.5, 'm^2', 1e-09),
        q('area_IL_RB', 7.5, 'm', 1e-09),
        q('udl_MB_from_IL', -45.0, 'kN*m', 1e-09),
        q('udl_RB_from_IL', 75.0, 'kN', 1e-09),
        q('moving_P100_M3_max', 121.875, 'kN*m', 1e-09),
        q('moving_P100_MB_hog', -57.735026918962575, 'kN*m', 1e-09),
        q('stiff_IL_RA_z3', 0.40624999999890576, '-', 1e-09),
        q('stiff_IL_RB_z3', 0.6874999999988773, '-', 1e-09),
        q('stiff_IL_MB_z3', -0.5624999999991648, 'm', 1e-09),
    ]

# ============================================================ C18  Propped cantilever, six load types
#   propped cantilever, force method with R_B redundant: R_B = 3/L^3 * integral |M_c|(L-x) dx
#   point: R_B = P a^2(3L-a)/(2L^3) ; UDL: 3wL/8 ; triangle apex at B: 11wL/40 ; apex at A: wL/10
#   partial UDL a..b: w(b^2-a^2)(...)/(2L^3) ; couple: -3 M0 a(2L-a)/(2L^3)
#   triangle with apex at any c: R_B = 3/L^3 * integral |M_c|(L-x) dx (Boole, exact) ; c=2: 155/18 and -85/3
#   M_A = M_A_load + R_B L (internal, hogging negative) ; reaction couple = -M_A
# inputs: {"L_m": 6.0, "P_kN": 20.0, "a_m": 4.0, "w_kN_m": 10.0, "partial_a_m": 2.0, "partial_b_m": 4.0, "M0_kNm": 40.0, "EI_kNm2": 30000.0}
def c18():
    return [
        q('point_R_B_support_force', 10.37037037037037, 'kN', 1e-09),
        q('point_M_A_internal', -17.77777777777778, 'kN*m', 1e-09),
        q('udl_R_B_support_force', 22.5, 'kN', 1e-09),
        q('udl_M_A_internal', -45.0, 'kN*m', 1e-09),
        q('tri_R_B_support_force', 16.5, 'kN', 1e-09),
        q('tri_M_A_internal', -21.0, 'kN*m', 1e-09),
        q('tri2_R_B_support_force', 6.0, 'kN', 1e-09),
        q('tri2_M_A_internal', -24.0, 'kN*m', 1e-09),
        q('tri3_R_B_support_force', 8.61111111111111, 'kN', 1e-09),
        q('tri3_M_A_internal', -28.333333333333332, 'kN*m', 1e-09),
        q('partial_R_B_support_force', 6.388888888888889, 'kN', 1e-09),
        q('partial_M_A_internal', -21.666666666666668, 'kN*m', 1e-09),
        q('moment_R_B_support_force', -8.88888888888889, 'kN', 1e-09),
        q('moment_M_A_internal', -13.333333333333334, 'kN*m', 1e-09),
        q('moment_M_A_reaction', 13.333333333333334, 'kN*m', 1e-09),
        q('integral_point_R_B', 10.370370370370376, 'kN', 1e-09),
        q('integral_udl_R_B', 22.499999999999975, 'kN', 1e-09),
        q('integral_tri_R_B', 16.5, 'kN', 1e-09),
        q('integral_partial_R_B', 6.388888888888895, 'kN', 1e-09),
        q('integral_moment_R_B', -8.888888888888896, 'kN', 1e-09),
        q('integral_tri2_R_B', 6.0000000000000036, 'kN', 1e-09),
    ]

# ============================================================ C19  Three-node truss, one load
#   three-node truss A(0,0) C(L/2,h) B(L,0), pin at A, roller at B, P at C
#   sin theta = h/Ld ; N_diag = -P/(2 sin theta) compression ; N_bot = +P/(2 tan theta) tension
#   delta_Cy = -sum N^2 L/(EA P) ; delta_Bx = N_bot L/EA ; delta_Cx = half of that
# inputs: {"span_m": 6.0, "height_m": 3.0, "P_kN": 30.0, "A_m2": 0.002, "E_kN_m2": 30000000.0}
def c19():
    return [
        q('R_Ay', 15.0, 'kN', 1e-09),
        q('R_By', 15.0, 'kN', 1e-09),
        q('R_Ax', 0.0, 'kN', 1e-09),
        q('N_diagonal', -21.213203435596423, 'kN', 1e-09),
        q('N_bottom_chord', 15.0, 'kN', 1e-09),
        q('member_length_diagonal', 4.242640687119285, 'm', 1e-09),
        q('member_length_bottom', 6.0, 'm', 1e-09),
        q('delta_crown_y', -0.002871320343559642, 'm', 1e-09),
        q('delta_crown_x', 0.00075, 'm', 1e-09),
        q('delta_support_B_x', 0.0015, 'm', 1e-09),
        q('stiff_N_diagonal', -21.213203435596427, 'kN', 1e-09),
        q('stiff_N_bottom_chord', 15.000000000000002, 'kN', 1e-09),
        q('stiff_delta_crown_y', -0.0028713203435596422, 'm', 1e-09),
        q('stiff_delta_crown_x', 0.0007500000000000001, 'm', 1e-09),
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
