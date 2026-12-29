# -*- coding: utf-8 -*-
"""Reference quantities for the ASTRUCT structural-analysis engine.
Every quantity is the exact solution of the model stated in the case.
`closed` gives the textbook closed form where one exists; `stiff` gives the
direct-stiffness solution of the same model. Both are recorded so the harness
can cross-check them (see verify.py --selftest)."""
import numpy as np
from b_common import *

E_, I_, A_ = E, I, A

def q(name, value, unit, tol=1e-9):
    return dict(name=name, value=float(value), unit=unit, tol=tol)

# ---------------------------------------------------------------- 1
def c1():
    L,P=6.0,50.0; EI_=EI
    xs=[0,1.5,3.0,4.5,6.0]
    r=beam_model(xs,{0:[1,1,0],4:[0,1,0]},[(2,0,-P,0)],[])
    return [q("R_A",P/2,"kN"), q("R_B",P/2,"kN"), q("M_midspan",P*L/4,"kN*m"),
            q("V_left_of_load",P/2,"kN"), q("V_right_of_load",-P/2,"kN"),
            q("delta_midspan",-P*L**3/(48*EI_),"m"), q("theta_A",P*L**2/(16*EI_),"rad"),
            q("M_at_x_1.5",P*1.5/2,"kN*m"), q("stiff_delta_midspan",uy_at(r,xs,3.0),"m")]
# ---------------------------------------------------------------- 2
def c2():
    L,w=6.0,10.0
    xs=[0,1.5,3.0,4.5,6.0]
    r=beam_model(xs,{0:[1,1,0],4:[0,1,0]},[],[(k,-w,0) for k in range(4)])
    return [q("R_A",w*L/2,"kN"), q("R_B",w*L/2,"kN"), q("M_midspan",w*L**2/8,"kN*m"),
            q("V_at_support",w*L/2,"kN"), q("delta_midspan",-5*w*L**4/(384*EI),"m"),
            q("theta_A",-w*L**3/(24*EI),"rad"), q("stiff_delta_midspan",uy_at(r,xs,3.0),"m")]
# ---------------------------------------------------------------- 3
def c3():
    L,P=3.0,20.0
    xs=[0,1.0,2.0,3.0]
    r=beam_model(xs,{0:[1,1,1]},[(3,0,-P,0)],[])
    return [q("R_A",P,"kN"), q("M_fixity",-P*L,"kN*m"), q("V",P,"kN"),
            q("delta_tip",-P*L**3/(3*EI),"m"), q("theta_tip",-P*L**2/(2*EI),"rad"),
            q("stiff_delta_tip",uy_at(r,xs,3.0),"m")]
# ---------------------------------------------------------------- 4
def c4():
    L,w=3.0,10.0
    xs=[0,1.0,2.0,3.0]
    r=beam_model(xs,{0:[1,1,1]},[],[(k,-w,0) for k in range(3)])
    return [q("R_A",w*L,"kN"), q("M_fixity",-w*L**2/2,"kN*m"),
            q("delta_tip",-w*L**4/(8*EI),"m"), q("theta_tip",-w*L**3/(6*EI),"rad"),
            q("stiff_delta_tip",uy_at(r,xs,3.0),"m")]
# ---------------------------------------------------------------- 5
def c5():
    L,M0=6.0,40.0
    xm=L/np.sqrt(3)
    xs=sorted(set([0,1.5,3.0,round(xm,4),4.5,6.0]))
    r=beam_model(xs,{0:[1,1,0],len(xs)-1:[0,1,0]},[(len(xs)-1,0,0,M0)],[])
    return [q("R_A",M0/L,"kN"), q("R_B",-M0/L,"kN"), q("M_at_B",M0,"kN*m"),
            q("V",M0/L,"kN"), q("delta_max",-M0*L**2/(9*np.sqrt(3)*EI),"m"),
            q("x_delta_max",xm,"m"), q("theta_A",-M0*L/(6*EI),"rad"),
            q("theta_B",M0*L/(3*EI),"rad"), q("stiff_delta_max",uy_at(r,xs,round(xm,4)),"m")]
# ---------------------------------------------------------------- 6
def c6():
    L,w=6.0,10.0
    u=(1+np.sqrt(33))/16; xm=u*L
    xs=sorted(set([0,1.5,2.25,round(xm,4),3.0,4.5,6.0,7.5,round(2*L-xm,4),9.0,10.5,12.0]))
    sup={0:[1,1,0]}
    for k,x in enumerate(xs):
        if abs(x-6.0)<1e-9 or abs(x-12.0)<1e-9: sup[k]=[0,1,0]
    r=beam_model(xs,sup,[],[(k,-w,0) for k in range(len(xs)-1)])
    d=(w*L*xm**3/16-w*xm**4/24-w*L**3*xm/48)/EI
    return [q("R_A",3*w*L/8,"kN"), q("R_B",10*w*L/8,"kN"), q("M_at_B",-w*L**2/8,"kN*m"),
            q("M_max_positive",9*w*L**2/128,"kN*m"), q("x_M_max",3*L/8,"m"),
            q("delta_max",d,"m"), q("x_delta_max",xm,"m"), q("stiff_delta_max",uy_at(r,xs,round(xm,4)),"m")]
# ---------------------------------------------------------------- 7
def c7():
    L,w=6.0,10.0
    u=(15-np.sqrt(33))/16; xm=u*L
    xs=sorted(set([0,1.5,3.0,3.75,round(xm,4),4.5,6.0]))
    r=beam_model(xs,{0:[1,1,1],len(xs)-1:[0,1,0]},[],[(k,-w,0) for k in range(len(xs)-1)])
    d=-(w*L**4/EI)*(5*u**3/48-u**4/24-u**2/16)
    return [q("R_A",5*w*L/8,"kN"), q("R_B",3*w*L/8,"kN"), q("M_at_A",-w*L**2/8,"kN*m"),
            q("M_max_positive",9*w*L**2/128,"kN*m"), q("x_M_max",3*L/8,"m"),
            q("delta_max",d,"m"), q("x_delta_max",xm,"m"), q("theta_B",w*L**3/(48*EI),"rad"),
            q("stiff_delta_max",uy_at(r,xs,round(xm,4)),"m")]
# ---------------------------------------------------------------- 8
def c8():
    Atr=2.0e-3; Etr=3.0e7
    nodes=[(0,0),(3,0),(6,0),(9,0),(12,0),(3,3),(6,3),(9,3)]
    mem=[(0,1),(1,2),(2,3),(3,4),(5,6),(6,7),(1,5),(2,6),(3,7),(0,5),(5,2),(2,7),(7,4)]
    r=truss_solve(nodes,[(i,j,Atr) for i,j in mem],{0:[1,1],4:[0,1]},{2:(0,-40.0)},Etr)
    N=r['N']
    return [q("R_Ay",20.0,"kN"), q("R_Ey",20.0,"kN"),
            q("N_B1B2",N[0],"kN"), q("N_B2B3",N[1],"kN"), q("N_T1T2",N[4],"kN"),
            q("N_T2T3",N[5],"kN"), q("N_vertical_B2T1",N[6],"kN"),
            q("N_D1_B1T1",N[9],"kN"), q("N_D2_T1B3",N[10],"kN"),
            q("N_D4_T3B5",N[12],"kN"),
            q("delta_crown_y",r['u'][5],"m"), q("delta_support_E_x",r['u'][8],"m")]
# ---------------------------------------------------------------- 9
def c9():
    Atr=2.0e-3; Etr=3.0e7
    nodes=[(0,0),(3,0),(3,3),(0,3)]
    mem=[(0,1),(1,2),(2,3),(3,0),(0,2),(1,3)]
    r=truss_solve(nodes,[(i,j,Atr) for i,j in mem],{0:[1,1],1:[0,1]},{1:(30.0,0.0)},Etr)
    N=r['N']
    return [q("R_Ax",-30.0,"kN"), q("R_Ay",0.0,"kN"), q("R_By",0.0,"kN"),
            q("N_AB",N[0],"kN"), q("N_BC",N[1],"kN"), q("N_CD",N[2],"kN"),
            q("N_DA",N[3],"kN"), q("N_AC",N[4],"kN"), q("N_BD",N[5],"kN"),
            q("delta_B_x",r['u'][2],"m"), q("delta_C_x",r['u'][4],"m"), q("delta_C_y",r['u'][5],"m")]

# ---------------------------------------------------------------- 10/11
def portal(fixed, H=0.0, w=0.0):
    h,L=4.0,6.0
    nodes=[(0,0),(0,h),(3,h),(L,h),(L,0)]
    els=[dict(i=0,j=1,E=E,A=A,I=I),dict(i=1,j=2,E=E,A=A,I=I),
         dict(i=2,j=3,E=E,A=A,I=I),dict(i=3,j=4,E=E,A=A,I=I)]
    sup={0:[1,1,1 if fixed else 0],4:[1,1,1 if fixed else 0]}
    ul=[(1,-w,0),(2,-w,0)] if w else []
    nl=[(1,H,0,0)] if H else []
    return frame_solve(nodes,els,sup,None,nl,ul,[])
def c10():
    h,L,H,w=4.0,6.0,20.0,15.0
    rg=portal(False,0,w); rl=portal(False,H,0); rc=portal(False,H,w)
    Mg=w*L**2/12*3*L/(3*L+2*h); sway=H*h**2*(1/(12*(EI/L))+1/(6*(EI/h)))
    return [q("gravity_M_beam_end",section_force_udl(rg,1,0.0,-w)[2],"kN*m"),
            q("gravity_M_beam_end_closed_form",-Mg,"kN*m",5e-3),
            q("gravity_M_midspan",section_force_udl(rg,1,3.0,-w)[2],"kN*m"),
            q("gravity_R_Ay",rg['R'][1],"kN"), q("gravity_R_Ax",rg['R'][0],"kN"),
            q("gravity_delta_midspan",rg['u'][7],"m"),
            q("lateral_M_col_top",section_force_udl(rl,0,4.0)[2],"kN*m"),
            q("lateral_M_col_top_closed_form",H*h/2,"kN*m",5e-3),
            q("lateral_sway",rl['u'][3],"m"), q("lateral_sway_closed_form",sway,"m",5e-3),
            q("lateral_R_Dy",rl['R'][13],"kN"),
            q("combined_R_Ax",rc['R'][0],"kN"), q("combined_R_Ay",rc['R'][1],"kN"),
            q("combined_R_Dy",rc['R'][13],"kN")]
def c11():
    h,L,H,w=4.0,6.0,20.0,15.0
    rg=portal(True,0,w); rl=portal(True,H,0); rc=portal(True,H,w)
    Mg=w*L**2/12*4*L/(4*L+2*h); Mbase=Mg/2
    k=EI/L; c=EI/h; th=6*c/(4*c+6*k); psi=(H*h/2)/(6*c*(2-th)); sway=psi*h
    return [q("gravity_M_beam_end",section_force_udl(rg,1,0.0,-w)[2],"kN*m"),
            q("gravity_M_beam_end_closed_form",-Mg,"kN*m",5e-3),
            q("gravity_M_col_base",section_force_udl(rg,0,0.0)[2],"kN*m"),
            q("gravity_M_col_base_closed_form",Mbase,"kN*m",1e-2),
            q("gravity_M_midspan",section_force_udl(rg,1,3.0,-w)[2],"kN*m"),
            q("gravity_delta_midspan",rg['u'][7],"m"),
            q("lateral_M_col_base",section_force_udl(rl,0,0.0)[2],"kN*m"),
            q("lateral_M_col_base_closed_form",-2*c*(3*psi-th*psi),"kN*m",5e-3),
            q("lateral_M_col_top",section_force_udl(rl,0,4.0)[2],"kN*m"),
            q("lateral_sway",rl['u'][3],"m"), q("lateral_sway_closed_form",sway,"m",1e-2),
            q("combined_R_Ax",rc['R'][0],"kN"), q("combined_R_Ay",rc['R'][1],"kN")]

# ---------------------------------------------------------------- 12
def c12():
    al=np.arctan(2/6.0); ca,sa=np.cos(al),np.sin(al)
    w,H=10.0,15.0
    nodes=[(0,0),(0,4),(6,6),(12,4),(12,0)]
    els=[dict(i=0,j=1,E=E,A=A,I=I),dict(i=1,j=2,E=E,A=A,I=I),
         dict(i=2,j=3,E=E,A=A,I=I),dict(i=3,j=4,E=E,A=A,I=I)]
    wt=-w*ca**2; wa1=-w*ca*sa; wa2=+w*ca*sa
    sup={0:[1,1,0],4:[1,1,0]}
    rg=frame_solve(nodes,els,sup,None,[],[(1,wt,wa1),(2,wt,wa2)],[])
    rl=frame_solve(nodes,els,sup,None,[(1,H,0,0)],[],[])
    rc=frame_solve(nodes,els,sup,None,[(1,H,0,0)],[(1,wt,wa1),(2,wt,wa2)],[])
    f=lambda r,k: r['ends'][k]['f']
    return [q("gravity_M_rafter_at_B",-f(rg,1)[2],"kN*m"), q("gravity_M_ridge",f(rg,1)[5],"kN*m"),
            q("gravity_R_Ax",rg['R'][0],"kN"), q("gravity_R_Ay",rg['R'][1],"kN"),
            q("gravity_ux_B",rg['u'][3],"m"), q("gravity_uy_ridge",rg['u'][7],"m"),
            q("lateral_M_col_top",-f(rl,0)[5],"kN*m"), q("lateral_ux_B",rl['u'][3],"m"),
            q("combined_R_Ax",rc['R'][0],"kN"), q("combined_R_Ay",rc['R'][1],"kN"),
            q("combined_R_Ex",rc['R'][12],"kN"), q("combined_R_Ey",rc['R'][13],"kN"),
            q("combined_M_rafter_CD_at_D",f(rc,2)[5],"kN*m")]

# ---------------------------------------------------------------- 13/14
def c13():
    import arch as AR
    P=100.0; H=P*AR.L/(4*AR.h)
    d=AR.defl_crown(P,H)
    return [q("H",H,"kN"), q("V_A",50.0,"kN"), q("V_E",50.0,"kN"),
            q("M_at_x_2.5",AR.fields(P,H,2.5)[0],"kN*m"),
            q("M_at_x_5",AR.fields(P,H,5.0)[0],"kN*m"),
            q("M_at_crown",AR.fields(P,H,10.0-1e-9)[0],"kN*m"),
            q("N_at_springing",AR.fields(P,H,1e-9)[1],"kN"),
            q("N_at_crown",AR.fields(P,H,10.0-1e-9)[1],"kN"),
            q("delta_crown",-d,"m",1e-4)]
def c14():
    import arch as AR
    P=100.0; H=AR.two_hinged_H(P); d=AR.defl_crown(P,H)
    return [q("H",H,"kN"), q("V_A",50.0,"kN"),
            q("M_at_x_2.5",AR.fields(P,H,2.5)[0],"kN*m"),
            q("M_at_x_5",AR.fields(P,H,5.0)[0],"kN*m"),
            q("M_at_crown",AR.fields(P,H,10.0-1e-9)[0],"kN*m"),
            q("N_at_springing",AR.fields(P,H,1e-9)[1],"kN"),
            q("N_at_crown",AR.fields(P,H,10.0-1e-9)[1],"kN"),
            q("delta_crown",-d,"m",1e-4)]

# ---------------------------------------------------------------- 15
def c15():
    L1,L2,w=6.0,9.0,10.0
    xs=[0,1.5,3.0,4.5,6.0,7.5,9.0,10.5,12.0,13.5,15.0]
    sup={0:[1,1,0],4:[0,1,0],10:[0,1,0]}
    r=beam_model(xs,sup,[],[(k,-w,0) for k in range(10)])
    MB=-(w*L1**3+w*L2**3)/(8*(L1+L2))
    RA=w*L1/2+MB/L1; RC=w*L2/2+MB/L2
    r2=beam_model(xs,sup,[],[(k,-w,0) if xs[k]>=L1-1e-9 else (k,0,0) for k in range(10)])
    MB2=-w*L2**3/(8*(L1+L2))
    return [q("R_A",RA,"kN"), q("R_B",w*(L1+L2)-RA-RC,"kN"), q("R_C",RC,"kN"),
            q("M_at_B",MB,"kN*m"), q("M_at_x_3",RA*3-w*9/2,"kN*m"),
            q("M_at_x_9",RC*(L2-3)-w*(L2-3)**2/2,"kN*m"),
            q("case2_M_at_B",MB2,"kN*m"), q("case2_R_A",MB2/L1,"kN"),
            q("case2_R_B",w*L2-(MB2/L1)-(w*L2/2+MB2/L2),"kN"),
            q("case2_R_C",w*L2/2+MB2/L2,"kN"),
            q("stiff_R_B",r['R'][3*4+1],"kN"), q("stiff_R_B_case2",r2['R'][3*4+1],"kN")]
# ---------------------------------------------------------------- 16
def c16():
    h,L=3.5,6.0
    nodes=[(0,0),(0,h),(L,h),(L,0),(0,2*h),(L,2*h)]
    els=[dict(i=0,j=1,E=E,A=A,I=I),dict(i=1,j=2,E=E,A=A,I=I),dict(i=2,j=3,E=E,A=A,I=I),
         dict(i=1,j=4,E=E,A=A,I=I),dict(i=4,j=5,E=E,A=A,I=I),dict(i=5,j=2,E=E,A=A,I=I)]
    sup={0:[1,1,1],3:[1,1,1]}
    r=frame_solve(nodes,els,sup,None,[(1,20.0,0,0),(4,15.0,0,0)],[(1,-12.0,0),(4,-12.0,0)],[])
    f=lambda k: r['ends'][k]['f']
    return [q("R_Ax",r['R'][0],"kN"), q("R_Ay",r['R'][1],"kN"), q("R_Az",r['R'][2],"kN*m"),
            q("R_Dx",r['R'][9],"kN"), q("R_Dy",r['R'][10],"kN"), q("R_Dz",r['R'][11],"kN*m"),
            q("drift_1st",r['u'][3],"m"), q("drift_2nd",r['u'][12]-r['u'][3],"m"),
            q("M_colAB_base",-f(0)[2],"kN*m"), q("M_colAB_top",f(0)[5],"kN*m"),
            q("M_beamBC_left",-f(1)[2],"kN*m"), q("M_beamBC_right",f(1)[5],"kN*m"),
            q("M_colDC_base",-f(2)[2],"kN*m"), q("M_beamEF_right",f(4)[5],"kN*m")]
# ---------------------------------------------------------------- 17
def c17():
    L=6.0
    out=[q("IL_RA_at_z3",0.5,"-"), q("IL_RB_at_z3",0.5,"-"),
         q("IL_M3_at_z3",1.5,"m"), q("IL_M3_at_z1.5",0.75,"m"),
         q("IL_V2_at_z0",1.0,"-"), q("IL_V2_at_z6",-1.0,"-"),
         q("M_max_moving_P100",150.0,"kN*m")]
    dz=0.3
    xs2=list(np.round(np.arange(0,12.0001,dz),4))
    nodes=[(x,0.0) for x in xs2]
    els=[dict(i=k,j=k+1,E=E,A=A,I=I) for k in range(len(xs2)-1)]
    i6=int(round(6.0/dz))
    sup={0:[1,1,0],i6:[0,1,0],len(xs2)-1:[0,1,0]}
    r=frame_solve(nodes,els,sup,None,[(i6,0,-1.0,0)],[],[])
    out.append(q("IL_MB_at_z6",section_force_udl(r,i6-1,dz)[2],"m"))
    out.append(q("IL_RB_at_z6",r['R'][3*i6+1],"-"))
    return out
# ---------------------------------------------------------------- 18
def c18():
    L=6.0
    def quad(f,a=0.0,b=None):
        b=L if b is None else b
        gp,gw=np.polynomial.legendre.leggauss(8); tot=0.0; n=2000
        ed=np.linspace(a,b,n+1)
        for k in range(n):
            xm=(ed[k]+ed[k+1])/2; hw=(ed[k+1]-ed[k])/2
            tot+=hw*np.sum(gw*np.array([f(t) for t in xm+hw*gp]))
        return tot
    def RB(M0):
        return quad(lambda x: M0(x)*(-(L-x)))/quad(lambda x: (L-x)**2)
    P,a=20.0,4.0; w=10.0; a1,b1=2.0,4.0; M0m,aM=40.0,4.0
    M0p=lambda x: -P*(a-x) if x<a else 0.0
    M0u=lambda x: -w*(L-x)**2/2
    M0t=lambda x: -(w/L)*((L**3-x**3)/3 - x*(L**2-x**2)/2)
    def M0pa(x):
        if x>=b1: return 0.0
        if x<=a1: return -(w/2)*((b1-x)**2-(a1-x)**2)
        return -(w/2)*(b1-x)**2
    M0M=lambda x: M0m if x<aM else 0.0
    return [q("point_R_B",RB(M0p),"kN"), q("point_M_A",-P*a+RB(M0p)*L,"kN*m"),
            q("udl_R_B",RB(M0u),"kN"), q("udl_M_A",-w*L**2/2+RB(M0u)*L,"kN*m"),
            q("tri_R_B",RB(M0t),"kN"), q("tri_M_A",-w*L**2/3+RB(M0t)*L,"kN*m"),
            q("partial_R_B",RB(M0pa),"kN"), q("partial_M_A",-w*(b1**2-a1**2)/2+RB(M0pa)*L,"kN*m"),
            q("moment_R_B",RB(M0M),"kN"), q("moment_M_A",M0m+RB(M0M)*L,"kN*m")]
