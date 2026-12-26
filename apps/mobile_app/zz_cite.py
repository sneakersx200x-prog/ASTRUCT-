p = 'lib/stair_detailing.dart'
s = open(p).read()


def rep(old, new, count=1):
    global s
    n = s.count(old)
    assert n == count, (old[:60], n)
    s = s.replace(old, new)


# ---- 4-3-3 does not exist: the cracking limit states are 4-3-2 (p.4-66 on)
rep(
    "    // cl. 4-3-3 (printed 4-66 to 4-70): w_k = beta s_rm eps_sm, with s_rm from",
    "    // cl. 4-3-2 (printed 4-66 to 4-70): w_k = beta s_rm eps_sm, with s_rm from",
)
rep(
    "      '4-3-3 (printed 4-66 to 4-70): Eq [4-83] w_k, Eq [4-84] s_rm, '",
    "      '4-3-2 (printed 4-66 to 4-70): Eq [4-83] w_k, Eq [4-84] s_rm, '",
)

# ---- the seismic definitions: printed 6-78 carries 6-8-1-1, not 6-1-1-8-6
rep(
    "        // 6-78 (PDF 269), 6-1-1-8-6: a beam, a column, a frame, a shear wall. A",
    "        // 6-78 (PDF 269), 6-8-1-1: a beam, a column, a frame, a shear wall. A",
)
rep(
    "        'SEISMIC: the stair is not checked for seismic action. ECP 6-1-1-8-6 on '",
    "        'SEISMIC: the stair is not checked for seismic action. ECP 6-8-1-1 on '",
)
rep(
    "        // 6-78 (PDF 269), 6-1-1-8-6: a beam, a column, a frame, a shear wall. A",
    "        // 6-78 (PDF 269), 6-8-1-1: a beam, a column, a frame, a shear wall. A",
)
rep(
    "        'SEISMIC: the stair is not checked for seismic action. ECP 6-1-1-8-6 on '",
    "        'SEISMIC: the stair is not checked for seismic action. ECP 6-8-1-1 on '",
)

# ---- the shear row: the critical section is 4-2-2-1-1 on 4-17, the concrete's
#      capacity is 4-2-2-1-3 on 4-19. Both read at their printed pages.
rep(
    """        source:
            '4-2-3-2 on printed 4-25: a slab resists shear in its concrete '
            'alone, Eq [4-29] on printed 4-19; the critical section is d/2 from '
            'the face, fig (4-6) on printed 4-20. No clause covers an inclined '
            'member: the four assumptions in the line are this app\\'s, not the '
            'code\\'s',""",
    """        source:
            '4-2-2-1-3 on printed 4-19 (PDF 99): a section is designed for '
            'shear on its concrete alone while q_u does not exceed '
            'q_cu = 0.16 sqrt(f_cu/gamma_c), Eq [4-29]. 4-2-2-1-1 on printed '
            '4-17 (PDF 97): the critical section is d/2 from the face of the '
            'support. No clause covers an inclined member: the four assumptions '
            'in the line are this app\\'s, not the code\\'s',""",
)

open(p, 'w').write(s)
print('ok')
