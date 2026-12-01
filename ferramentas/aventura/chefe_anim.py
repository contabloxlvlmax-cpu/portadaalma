# Soulgate Aventura — ANIMAÇÕES DO CHEFE Vorhal feitas à mão (poses-chave), no esqueleto de 25 ossos do herói.
# Cada pose diz: quadril (posição/giro), tronco (curvar/girar), cabeça, onde fica a PEGA da espada,
# para onde a LÂMINA aponta, se segura com duas mãos (ou onde fica a mão esquerda) e onde ficam os PÉS.
# Braços e pernas são resolvidos por IK de 2 ossos (arco mínimo, sem torcer). As poses são ligadas por
# curvas Catmull-Rom, com "peso": preparação lenta, golpe rápido, acompanhamento, volta.
# Coordenadas das poses: V(x, cima, frente) — x positivo = lado ESQUERDO do personagem.
#
# Uso: python3 -I ferramentas/aventura/chefe_anim.py   (gera aventura/modelos/anim/chefe.glb)
#      env SO=ch_parado,ch_golpe_cima  -> gera só essas (para testar)

import bpy, math, os
from mathutils import Vector, Matrix, Quaternion

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ENTRADA = os.path.join(RAIZ, "modelos", "herois", "n.glb")
SAIDA = os.environ.get("SAIDA", os.path.join(RAIZ, "aventura", "modelos", "anim", "chefe.glb"))
FPS = 30


def V(x, cima, frente):
    return Vector((x, -frente, cima))


def nrm(v):
    v = Vector(v)
    return v.normalized() if v.length > 1e-9 else v


def arco(a, b):
    """rotação mínima que leva a direção a até b"""
    a, b = nrm(a), nrm(b)
    return a.rotation_difference(b).to_matrix()


def rot_mundo(e):
    ex, ey, ez = (math.radians(x) for x in e)
    return Matrix.Rotation(ez, 3, 'Z') @ Matrix.Rotation(ex, 3, 'X') @ Matrix.Rotation(ey, 3, 'Y')


# ---------------------------------------------------------------- esqueleto
class Esq:
    def __init__(self, arm):
        self.arm = arm
        self.R = {b.name: b.matrix_local.to_3x3() for b in arm.data.bones}
        self.H = {b.name: b.matrix_local.translation.copy() for b in arm.data.bones}
        self.pai = {b.name: (b.parent.name if b.parent else None) for b in arm.data.bones}
        self.ordem = [b.name for b in arm.data.bones]          # pais antes dos filhos
        self.off_d = (self.H["RightHand"] + Vector((-0.04, -0.01, -0.02))) - self.H["RightHand"]
        self.off_e = Vector((0.04, -0.01, -0.02))

    def comprimento(self, a, b):
        return (self.H[b] - self.H[a]).length


def ik2(S, W, L1, L2, polo):
    d = W - S
    dist = max(min(d.length, (L1 + L2) * 0.999), abs(L1 - L2) + 1e-3)
    dirv = nrm(d)
    a = (L1 * L1 - L2 * L2 + dist * dist) / (2 * dist)
    h = math.sqrt(max(L1 * L1 - a * a, 0.0))
    p = nrm(polo - dirv * polo.dot(dirv))
    E = S + dirv * a + p * h
    return E, S + dirv * dist


def resolver(es, pose):
    """pose -> (rotações no espaço do esqueleto D[osso], posição do quadril)"""
    D, Hp = {}, {}

    def herdar(n):
        p = es.pai[n]
        return D[p] @ es.R[p].inverted() @ es.R[n]

    def pos_filho(n):
        p = es.pai[n]
        return Hp[p] + (D[p] @ es.R[p].inverted()) @ (es.H[n] - es.H[p])

    for n in es.ordem:
        p = es.pai[n]
        if p is None:
            D[n] = rot_mundo(pose["giro"]) @ es.R[n]
            Hp[n] = es.H[n] + Vector(pose["quadril"])
            continue
        Hp[n] = pos_filho(n)
        base = herdar(n)
        if n in ("Spine", "Spine1", "Spine2"):
            parte = {"Spine": 0.3, "Spine1": 0.35, "Spine2": 0.35}[n]
            D[n] = rot_mundo([x * parte for x in pose["tronco"]]) @ base
        elif n in ("Neck", "Head"):
            parte = 0.4 if n == "Neck" else 0.6
            D[n] = rot_mundo([x * parte for x in pose["cabeca"]]) @ base
        elif n in ("LeftShoulder", "RightShoulder"):
            s = "ombro_e" if n.startswith("Left") else "ombro_d"
            D[n] = rot_mundo(pose.get(s, (0, 0, 0))) @ base
        else:
            D[n] = base
        # braços
        for lado, s in (("Left", "e"), ("Right", "d")):
            if n == lado + "Arm":
                alvo, Rm = mao(es, pose, lado, Hp)
                polo = Vector(pose["cot_" + s])
                L1, L2 = es.comprimento(lado + "Arm", lado + "ForeArm"), es.comprimento(lado + "ForeArm", lado + "Hand")
                E, W = ik2(Hp[n], alvo, L1, L2, polo)
                v0 = (D[es.pai[n]] @ es.R[es.pai[n]].inverted()) @ (es.H[lado + "ForeArm"] - es.H[n])
                D[n] = arco(v0, E - Hp[n]) @ base
                pose["_ik_" + lado] = (E, W, Rm)
            if n == lado + "ForeArm":
                E, W, Rm = pose["_ik_" + lado]
                v0 = (D[es.pai[n]] @ es.R[es.pai[n]].inverted()) @ (es.H[lado + "Hand"] - es.H[n])
                D[n] = arco(v0, W - Hp[n]) @ base
            if n == lado + "Hand":
                E, W, Rm = pose["_ik_" + lado]
                if Rm is not None:
                    D[n] = Rm
        # pernas
        for lado, s in (("Left", "e"), ("Right", "d")):
            if n == lado + "UpLeg":
                pe = pose["pe_" + s]
                alvo = V(pe[0], pe[1], pe[2])
                frente = rot_mundo((0, 0, pe[3])) @ Vector((0, -1, 0))
                polo = nrm(frente + Vector(((0.25 if s == "e" else -0.25), 0, 0)))
                L1, L2 = es.comprimento(lado + "UpLeg", lado + "Leg"), es.comprimento(lado + "Leg", lado + "Foot")
                E, W = ik2(Hp[n], alvo, L1, L2, polo)
                v0 = (D[es.pai[n]] @ es.R[es.pai[n]].inverted()) @ (es.H[lado + "Leg"] - es.H[n])
                D[n] = arco(v0, E - Hp[n]) @ base
                pose["_pe_" + lado] = (E, W)
            if n == lado + "Leg":
                E, W = pose["_pe_" + lado]
                v0 = (D[es.pai[n]] @ es.R[es.pai[n]].inverted()) @ (es.H[lado + "Foot"] - es.H[n])
                D[n] = arco(v0, W - Hp[n]) @ base
            if n == lado + "Foot":
                pe = pose["pe_" + s]
                D[n] = rot_mundo((pe[4] if len(pe) > 4 else 0.0, 0, pe[3])) @ es.R[n]
    return D, Hp


def orient_espada(es, lado, lamina, fio):
    """rotação da mão para a lâmina apontar para 'lamina' com o fio na direção 'fio'"""
    b = nrm(lamina)
    w = nrm(Vector(fio) - b * Vector(fio).dot(b))
    if w.length < 1e-6:
        w = nrm(Vector((0, 0, 1)) - b * b.z)
    b0, w0 = Vector((0, -1, 0)), Vector((0, 0, 1))
    Bd = Matrix((b, w, b.cross(w))).transposed()
    B0 = Matrix((b0, w0, b0.cross(w0))).transposed()
    return Bd @ B0.transposed() @ es.R[lado + "Hand"]


def mao(es, pose, lado, Hp):
    """(posição alvo da cabeça do osso da mão, rotação da mão ou None)"""
    if lado == "Right":
        Rm = orient_espada(es, "Right", pose["lamina"], pose["fio"])
        off = es.R["RightHand"].inverted() @ es.off_d
        return Vector(pose["pega"]) - Rm @ off, Rm
    if pose.get("duas_maos", 0.0) > 0.5:
        Rm = orient_espada(es, "Left", pose["lamina"], pose["fio"])
        pega_e = Vector(pose["pega"]) - nrm(pose["lamina"]) * 0.16
        off = es.R["LeftHand"].inverted() @ es.off_e
        alvo = pega_e - Rm @ off
        livre = Vector(pose["mao_e"])
        k = pose["duas_maos"]
        return livre.lerp(alvo, k), Rm
    return Vector(pose["mao_e"]), None


# ---------------------------------------------------------------- curvas
CAMPOS_VET = ["quadril", "giro", "tronco", "cabeca", "pega", "lamina", "fio", "mao_e", "pe_e", "pe_d", "cot_e", "cot_d",
              "ombro_e", "ombro_d"]
CAMPOS_NUM = ["duas_maos"]
PADRAO = {"quadril": (0, 0, 0), "giro": (0, 0, 0), "tronco": (0, 0, 0), "cabeca": (0, 0, 0), "fio": (0, 0, 1),
          "cot_e": (0.7, 0.6, -0.3), "cot_d": (-0.7, 0.6, -0.3), "ombro_e": (0, 0, 0), "ombro_d": (0, 0, 0),
          "duas_maos": 0.0}


def completar(chaves):
    """cada pose herda o que não disse da anterior; converte V(...) em vetores"""
    atual = dict(PADRAO)
    saida = []
    for t, p in chaves:
        atual = dict(atual)
        atual.update(p)
        saida.append((t, atual))
    return saida


def catmull(ts, vs, u, laco):
    n = len(ts)
    if laco:
        u = u % 1.0
        ts = [ts[-2] - 1.0] + ts + [ts[1] + 1.0]
        vs = [vs[-2]] + vs + [vs[1]]
    else:
        u = min(max(u, ts[0]), ts[-1])
        ts = [ts[0] - 1e-3] + ts + [ts[-1] + 1e-3]
        vs = [vs[0]] + vs + [vs[-1]]
    for i in range(1, len(ts) - 2):
        if ts[i] <= u <= ts[i + 1]:
            t = (u - ts[i]) / max(ts[i + 1] - ts[i], 1e-9)
            p0, p1, p2, p3 = vs[i - 1], vs[i], vs[i + 1], vs[i + 2]
            m1 = (p2 - p0) * 0.5 * 0.75
            m2 = (p3 - p1) * 0.5 * 0.75
            t2, t3 = t * t, t * t * t
            return (2 * t3 - 3 * t2 + 1) * p1 + (t3 - 2 * t2 + t) * m1 + (-2 * t3 + 3 * t2) * p2 + (t3 - t2) * m2
    return vs[-2]


def amostrar(chaves, u, laco):
    ts = [t for t, _ in chaves]
    pose = {}
    for c in CAMPOS_VET:
        vs = [Vector(p[c]) for _, p in chaves]
        pose[c] = catmull(ts, vs, u, laco)
    for c in CAMPOS_NUM:
        vs = [Vector((float(p[c]), 0, 0)) for _, p in chaves]
        pose[c] = max(0.0, min(1.0, catmull(ts, vs, u, laco).x))
    for c in ("lamina", "fio"):
        pose[c] = nrm(pose[c])
    return pose


# ---------------------------------------------------------------- poses prontas
def guarda(**mais):
    """guarda pesada: pé esquerdo à frente, espada com as duas mãos à frente do peito, ponta para cima"""
    p = {"quadril": V(0, -0.07, 0.0), "giro": (0, 0, -14), "tronco": (6, 0, 10), "cabeca": (0, 0, 6),
         "pega": V(-0.06, 1.1, 0.3), "lamina": V(0.22, 0.75, 0.62), "fio": V(0.0, 0.3, -1.0),
         "duas_maos": 1.0, "mao_e": V(0.1, 1.05, 0.28),
         "pe_e": (0.22, 0.12, 0.17, 12, 0), "pe_d": (-0.25, 0.12, -0.2, -24, 0)}
    p.update(mais)
    return p


def pes(e, d):
    return {"pe_e": e, "pe_d": d}


A = {}   # nome -> (duração em segundos, laço?, chaves[(fração, pose)])


def anim(nome, dur, laco, chaves):
    A[nome] = (dur, laco, chaves)


# PARADO: respira, a espada sobe e desce um pouco
anim("ch_parado", 2.4, True, [
    (0.0, guarda()),
    (0.5, guarda(quadril=V(0, -0.085, 0.0), tronco=(9, 0, 10), pega=V(-0.06, 1.08, 0.3), cabeca=(3, 0, 6))),
    (1.0, guarda()),
])

# ANDAR (para frente, em guarda): passos pesados
def passo_frente(u, comp=0.34, alt=0.1):
    return u


anim("ch_andar", 1.2, True, [
    (0.0, guarda(quadril=V(0, -0.06, 0.0), pe_e=(0.22, 0.12, 0.2, 10, 0), pe_d=(-0.25, 0.12, -0.16, -20, 0))),
    (0.25, guarda(quadril=V(0, -0.03, 0.0), pe_e=(0.22, 0.12, 0.0, 10, 0), pe_d=(-0.25, 0.22, 0.04, -20, -10))),
    (0.5, guarda(quadril=V(0, -0.07, 0.0), pe_e=(0.22, 0.12, -0.18, 10, 0), pe_d=(-0.25, 0.12, 0.2, -20, 0), giro=(0, 0, -8))),
    (0.75, guarda(quadril=V(0, -0.03, 0.0), pe_e=(0.22, 0.22, 0.04, 10, -10), pe_d=(-0.25, 0.12, 0.0, -20, 0), giro=(0, 0, -14))),
    (1.0, guarda(quadril=V(0, -0.06, 0.0), pe_e=(0.22, 0.12, 0.2, 10, 0), pe_d=(-0.25, 0.12, -0.16, -20, 0))),
])

# CORRER: inclinado para frente, espada baixa arrastando atrás pela direita (uma mão), braço esquerdo balança
def corre(fase):
    s = math.sin(fase * math.tau)
    return {"quadril": V(0, -0.1 + 0.05 * abs(math.cos(fase * math.tau)), 0.05), "giro": (0, 0, 8 * s), "tronco": (22, 0, -8 * s),
            "cabeca": (-12, 0, 6 * s), "duas_maos": 0.0,
            "pega": V(-0.36, 0.95, -0.12 + 0.06 * s), "lamina": V(-0.25, -0.35, -0.9), "fio": V(0, -1, 0),
            "mao_e": V(0.3, 1.05, 0.22 * s + 0.05), "cot_e": (0.6, 0.8, 0.0),
            "pe_e": (0.2, 0.12 + 0.2 * max(0, -s), 0.32 * s, 0, -15 * max(0, -s)),
            "pe_d": (-0.2, 0.12 + 0.2 * max(0, s), -0.32 * s, 0, -15 * max(0, s))}


anim("ch_correr", 0.72, True, [(k / 8, corre(k / 8)) for k in range(9)])

# ANDAR DE LADO (rodeando o herói), em guarda
def lado(u, sinal):
    s = math.sin(u * math.tau)
    c = math.cos(u * math.tau)
    return guarda(quadril=V(0.04 * s * sinal, -0.07 + 0.02 * abs(c), 0),
                  pe_e=(0.22 + 0.12 * sinal * max(0, s), 0.12 + 0.12 * max(0, s), 0.17, 12, 0),
                  pe_d=(-0.25 + 0.12 * sinal * max(0, -s), 0.12 + 0.12 * max(0, -s), -0.2, -24, 0))


anim("ch_lado_e", 1.0, True, [(k / 8, lado(k / 8, 1)) for k in range(9)])
anim("ch_lado_d", 1.0, True, [(k / 8, lado(k / 8, -1)) for k in range(9)])

# CORTE DIAGONAL (leve, uma mão): espada sobe por cima do ombro direito e desce cruzando até embaixo à esquerda
anim("ch_corte_diag", 1.0, False, [
    (0.0, guarda()),
    (0.3, guarda(duas_maos=0.0, giro=(0, 0, -38), tronco=(-6, 0, -18), cabeca=(0, 0, 20), quadril=V(0, -0.05, -0.04),
                 pega=V(-0.3, 1.5, -0.02), lamina=V(-0.2, 0.55, -0.8), fio=V(0, 1, 0.3), mao_e=V(0.32, 1.25, 0.22))),
    (0.36, {"giro": (0, 0, -20), "tronco": (8, 0, 0), "pega": V(-0.15, 1.45, 0.32), "lamina": V(0.1, 0.4, 0.92), "fio": V(0.5, -0.6, 0.2)}),
    (0.44, {"giro": (0, 0, 22), "tronco": (22, 0, 26), "quadril": V(0, -0.12, 0.1), "pega": V(0.12, 0.92, 0.42),
            "lamina": V(0.75, -0.45, 0.5), "fio": V(0.4, -0.2, -0.6), "mao_e": V(0.36, 1.0, -0.05),
            "pe_e": (0.22, 0.12, 0.32, 12, 0)}),
    (0.6, {"giro": (0, 0, 30), "tronco": (26, 0, 30), "pega": V(0.2, 0.78, 0.3), "lamina": V(0.8, -0.55, 0.1)}),
    (1.0, guarda()),
])

# CORTE HORIZONTAL DE VOLTA (leve): de baixo à esquerda sobe varrendo para a direita
anim("ch_corte_horiz", 0.95, False, [
    (0.0, guarda()),
    (0.12, guarda(duas_maos=0.0, giro=(0, 0, 30), tronco=(14, 0, 26), pega=V(0.22, 0.92, 0.3), lamina=V(0.8, 0.0, 0.3),
                  fio=V(-0.3, 0, 1), mao_e=V(0.36, 1.05, -0.02))),
    (0.2, {"giro": (0, 0, -5), "tronco": (6, 0, 0), "pega": V(-0.05, 1.12, 0.46), "lamina": V(0.05, 0.12, 1.0), "fio": V(-1, 0.1, 0)}),
    (0.28, {"giro": (0, 0, -40), "tronco": (-2, 0, -24), "pega": V(-0.36, 1.32, 0.2), "lamina": V(-0.85, 0.35, 0.3), "fio": V(-0.2, 0.3, -1)}),
    (0.5, {"giro": (0, 0, -44), "tronco": (-4, 0, -26), "pega": V(-0.36, 1.38, 0.08), "lamina": V(-0.85, 0.5, -0.1)}),
    (1.0, guarda()),
])

# CORTE DE CIMA (médio, uma mão + passo)
anim("ch_corte_baixo", 1.0, False, [
    (0.0, guarda()),
    (0.38, guarda(duas_maos=0.0, giro=(0, 0, -20), tronco=(-14, 0, -8), cabeca=(8, 0, 10), quadril=V(0, -0.03, -0.05),
                  pega=V(-0.18, 1.62, -0.02), lamina=V(-0.05, 0.35, -0.95), fio=V(0, 1, 0), mao_e=V(0.3, 1.3, 0.25))),
    (0.46, {"tronco": (-4, 0, -4), "pega": V(-0.1, 1.65, 0.3), "lamina": V(0.0, 1.0, 0.1), "fio": V(0, 0, 1)}),
    (0.54, {"giro": (0, 0, -6), "tronco": (30, 0, 2), "quadril": V(0, -0.16, 0.1), "pega": V(-0.06, 0.95, 0.46),
            "lamina": V(0.0, -0.55, 0.85), "fio": V(0, -0.85, -0.5), "mao_e": V(0.34, 1.0, 0.05), "pe_e": (0.22, 0.12, 0.36, 12, 0)}),
    (0.7, {"tronco": (32, 0, 2), "pega": V(-0.06, 0.82, 0.42), "lamina": V(0.0, -0.75, 0.65)}),
    (1.0, guarda()),
])

# ESTOCADA LEVE: puxa a espada para o quadril direito e enfia para frente com um passo
anim("ch_estocada_leve", 0.9, False, [
    (0.0, guarda()),
    (0.17, guarda(duas_maos=0.0, giro=(0, 0, -34), tronco=(4, 0, -16), quadril=V(0, -0.1, -0.06),
                  pega=V(-0.3, 1.02, -0.12), lamina=V(0.0, 0.08, 1.0), fio=V(0, 1, 0), mao_e=V(0.25, 1.15, 0.32),
                  pe_d=(-0.25, 0.12, -0.26, -24, 0))),
    (0.25, {"giro": (0, 0, 10), "tronco": (16, 0, 12), "quadril": V(0, -0.15, 0.16), "pega": V(-0.08, 1.12, 0.58),
            "lamina": V(0.02, 0.04, 1.0), "mao_e": V(0.38, 1.1, -0.1), "pe_e": (0.22, 0.12, 0.46, 12, 0)}),
    (0.42, {"tronco": (16, 0, 12), "pega": V(-0.08, 1.1, 0.56)}),
    (1.0, guarda()),
])

# GOLPE DE CIMA (PESADO, duas mãos): ergue bem alto atrás da cabeça, segura (aviso!), desce esmagando o chão
anim("ch_golpe_cima", 1.45, False, [
    (0.0, guarda()),
    (0.22, guarda(giro=(0, 0, -6), tronco=(-20, 0, -4), cabeca=(-14, 0, 4), quadril=V(0, -0.02, -0.06),
                  pega=V(0.0, 1.78, -0.06), lamina=V(-0.05, 0.25, -0.97), fio=V(0, 1, 0))),
    (0.38, {"tronco": (-24, 0, -4), "pega": V(0.0, 1.82, -0.1), "lamina": V(-0.05, 0.05, -1.0)}),        # segura lá em cima
    (0.44, {"tronco": (0, 0, 0), "pega": V(0.0, 1.78, 0.3), "lamina": V(0, 1.0, 0.15), "fio": V(0, 0, 1)}),
    (0.5, {"giro": (0, 0, -4), "tronco": (44, 0, 0), "cabeca": (10, 0, 0), "quadril": V(0, -0.3, 0.18),
           "pega": V(0.0, 0.72, 0.6), "lamina": V(0.0, -0.75, 0.66), "fio": V(0, -0.65, -0.75),
           "pe_e": (0.24, 0.12, 0.46, 12, 0), "pe_d": (-0.27, 0.12, -0.24, -24, 0)}),
    (0.72, {"tronco": (46, 0, 0), "quadril": V(0, -0.32, 0.18), "pega": V(0.0, 0.66, 0.6), "lamina": V(0.0, -0.8, 0.6)}),
    (1.0, guarda()),
])

# CORTE LARGO (PESADO): varre da direita de trás até a esquerda, girando o corpo inteiro, com passo
anim("ch_corte_largo", 1.3, False, [
    (0.0, guarda()),
    (0.26, guarda(duas_maos=0.0, giro=(0, 0, -62), tronco=(4, 0, -30), cabeca=(0, 0, 50), quadril=V(0, -0.12, -0.05),
                  pega=V(-0.42, 1.2, -0.18), lamina=V(-0.3, 0.2, -0.93), fio=V(-1, 0, 0), mao_e=V(0.22, 1.15, 0.34),
                  pe_d=(-0.3, 0.12, -0.25, -40, 0))),
    (0.31, {"giro": (0, 0, -28), "tronco": (10, 0, -10), "pega": V(-0.38, 1.18, 0.3), "lamina": V(-0.95, 0.05, 0.25), "fio": V(0, 0, -1)}),
    (0.36, {"giro": (0, 0, 12), "tronco": (14, 0, 12), "pega": V(-0.02, 1.14, 0.5), "lamina": V(0.05, 0.0, 1.0), "fio": V(1, 0, 0),
            "pe_e": (0.24, 0.12, 0.38, 20, 0)}),
    (0.42, {"giro": (0, 0, 52), "tronco": (16, 0, 34), "pega": V(0.34, 1.12, 0.22), "lamina": V(0.95, 0.0, 0.25), "fio": V(0, 0, 1),
            "mao_e": V(0.32, 1.25, -0.15)}),
    (0.6, {"giro": (0, 0, 62), "tronco": (16, 0, 38), "pega": V(0.3, 1.05, 0.05), "lamina": V(0.7, -0.15, -0.7)}),
    (1.0, guarda()),
])

# GIRO: braço estendido com a espada na horizontal (o corpo inteiro gira no jogo)
anim("ch_giro", 1.4, False, [
    (0.0, guarda()),
    (0.22, guarda(duas_maos=0.0, giro=(0, 0, -50), tronco=(10, 0, -24), quadril=V(0, -0.14, 0), pega=V(-0.42, 1.12, -0.05),
                  lamina=V(-0.6, -0.05, -0.8), fio=V(0, 1, 0), mao_e=V(0.4, 1.2, 0.1), pe_e=(0.3, 0.12, 0.1, 0, 0), pe_d=(-0.3, 0.12, -0.1, 0, 0))),
    (0.28, {"giro": (0, 0, -10), "tronco": (14, 0, -6), "pega": V(-0.45, 1.18, 0.18), "lamina": V(-1.0, 0.05, 0.15), "fio": V(0, 0, 1),
            "mao_e": V(0.45, 1.2, -0.05)}),
    (0.58, {"giro": (0, 0, -10), "tronco": (14, 0, -6), "pega": V(-0.45, 1.16, 0.2), "lamina": V(-1.0, 0.0, 0.2)}),
    (0.68, {"giro": (0, 0, 10), "tronco": (18, 0, 10), "pega": V(-0.1, 1.0, 0.4), "lamina": V(0.2, -0.4, 0.9)}),
    (1.0, guarda()),
])

# ESTOCADA DESLIZANTE: agacha com a espada puxada atrás e avança num bote longo
anim("ch_estocada", 1.5, False, [
    (0.0, guarda()),
    (0.15, guarda(giro=(0, 0, -30), tronco=(18, 0, -16), cabeca=(-18, 0, 16), quadril=V(0, -0.22, -0.1),
                  pega=V(-0.22, 0.95, -0.12), lamina=V(0.05, 0.12, 1.0), fio=V(0, 1, 0),
                  pe_e=(0.24, 0.12, 0.26, 10, 0), pe_d=(-0.27, 0.12, -0.3, -24, 0))),
    (0.21, {"giro": (0, 0, 0), "tronco": (30, 0, 0), "cabeca": (-24, 0, 0), "quadril": V(0, -0.3, 0.2), "pega": V(-0.04, 1.0, 0.62),
            "lamina": V(0.0, 0.02, 1.0), "pe_e": (0.24, 0.12, 0.52, 10, 0), "pe_d": (-0.27, 0.12, -0.42, -24, 10)}),
    (0.38, {"tronco": (30, 0, 0), "pega": V(-0.04, 1.0, 0.62)}),
    (1.0, guarda()),
])

# SALTO COM GOLPE: agacha, pula alto com a espada sobre a cabeça e cai esmagando
anim("ch_salto_golpe", 1.6, False, [
    (0.0, guarda()),
    (0.14, guarda(tronco=(26, 0, 0), cabeca=(-20, 0, 0), quadril=V(0, -0.3, 0.0), pega=V(-0.1, 0.9, 0.25), lamina=V(-0.2, 0.3, -0.9),
                  pe_e=(0.24, 0.12, 0.15, 10, 0), pe_d=(-0.27, 0.12, -0.15, -20, 0))),
    (0.24, {"tronco": (-20, 0, 0), "cabeca": (-6, 0, 0), "quadril": V(0, 0.9, 0.0), "pega": V(0.0, 1.85, -0.06), "lamina": V(0, 0.2, -0.98),
            "pe_e": (0.22, 0.8, 0.0, 10, 30), "pe_d": (-0.25, 0.75, -0.2, -20, 30)}),
    (0.42, {"tronco": (-26, 0, 0), "quadril": V(0, 1.1, 0.0), "pega": V(0.0, 2.08, -0.12), "lamina": V(0, 0.0, -1.0),
            "pe_e": (0.22, 0.95, 0.15, 10, 20), "pe_d": (-0.25, 0.85, -0.12, -20, 30)}),
    (0.52, {"tronco": (10, 0, 0), "quadril": V(0, 0.45, 0.1), "pega": V(0.0, 1.6, 0.42), "lamina": V(0, 0.75, 0.66), "fio": V(0, 0, 1),
            "pe_e": (0.24, 0.3, 0.3, 10, 0), "pe_d": (-0.27, 0.28, -0.2, -20, 0)}),
    (0.57, {"tronco": (48, 0, 0), "cabeca": (8, 0, 0), "quadril": V(0, -0.38, 0.15), "pega": V(0.0, 0.62, 0.6),
            "lamina": V(0, -0.8, 0.6), "fio": V(0, -0.6, -0.8), "pe_e": (0.26, 0.12, 0.38, 10, 0), "pe_d": (-0.28, 0.12, -0.3, -20, 0)}),
    (0.8, {"tronco": (48, 0, 0), "quadril": V(0, -0.38, 0.15), "pega": V(0.0, 0.58, 0.6)}),
    (1.0, guarda()),
])

# PULO (base do MORTAL): agacha, encolhe no ar com a espada junto, desce cortando
anim("ch_pulo", 1.6, False, [
    (0.0, guarda()),
    (0.12, guarda(tronco=(30, 0, 0), quadril=V(0, -0.32, 0.0), pega=V(-0.12, 0.95, 0.2), lamina=V(-0.1, 0.5, -0.86),
                  pe_e=(0.24, 0.12, 0.15, 10, 0), pe_d=(-0.27, 0.12, -0.15, -20, 0))),
    (0.2, {"tronco": (40, 0, 0), "cabeca": (20, 0, 0), "quadril": V(0, 0.2, 0.0), "pega": V(-0.05, 1.25, 0.25), "lamina": V(0, 0.9, 0.3),
           "pe_e": (0.2, 0.62, 0.32, 10, -20), "pe_d": (-0.22, 0.6, 0.25, -20, -20)}),
    (0.62, {"tronco": (44, 0, 0), "quadril": V(0, 0.2, 0.0), "pega": V(-0.05, 1.3, 0.22), "lamina": V(0, 0.95, 0.2),
            "pe_e": (0.2, 0.64, 0.32, 10, -20), "pe_d": (-0.22, 0.6, 0.26, -20, -20)}),
    (0.68, {"tronco": (-12, 0, 0), "cabeca": (-6, 0, 0), "quadril": V(0, 0.05, 0.0), "pega": V(0.0, 1.8, -0.02), "lamina": V(0, 0.4, -0.9),
            "pe_e": (0.24, 0.25, 0.2, 10, 0), "pe_d": (-0.27, 0.25, -0.2, -20, 0)}),
    (0.74, {"tronco": (46, 0, 0), "cabeca": (8, 0, 0), "quadril": V(0, -0.34, 0.12), "pega": V(0.0, 0.66, 0.58),
            "lamina": V(0, -0.78, 0.62), "fio": V(0, -0.6, -0.8), "pe_e": (0.26, 0.12, 0.36, 10, 0), "pe_d": (-0.28, 0.12, -0.28, -20, 0)}),
    (0.86, {"tronco": (44, 0, 0), "quadril": V(0, -0.32, 0.12), "pega": V(0.0, 0.64, 0.58)}),
    (1.0, guarda()),
])

# RECUO: pula para trás encolhido (mortal para trás no jogo), cortando de baixo para cima no começo
anim("ch_recuar", 0.85, False, [
    (0.0, guarda()),
    (0.08, guarda(duas_maos=0.0, tronco=(24, 0, 10), quadril=V(0, -0.2, 0.05), pega=V(0.1, 0.85, 0.4), lamina=V(0.3, -0.7, 0.6),
                  fio=V(0, 1, 0), mao_e=V(0.35, 1.1, 0.1))),
    (0.25, {"tronco": (-10, 0, -10), "quadril": V(0, 0.1, -0.05), "pega": V(-0.15, 1.55, 0.25), "lamina": V(-0.2, 0.9, 0.35),
            "pe_e": (0.2, 0.45, 0.2, 10, -20), "pe_d": (-0.22, 0.45, 0.1, -20, -20)}),
    (0.5, {"tronco": (30, 0, 0), "quadril": V(0, 0.15, 0.0), "pega": V(-0.15, 1.2, 0.3), "lamina": V(-0.1, 0.8, 0.5),
           "pe_e": (0.2, 0.55, 0.3, 10, -20), "pe_d": (-0.22, 0.55, 0.25, -20, -20)}),
    (0.75, {"tronco": (18, 0, 0), "quadril": V(0, -0.15, 0.0), "pe_e": (0.24, 0.12, 0.18, 10, 0), "pe_d": (-0.27, 0.12, -0.18, -20, 0)}),
    (1.0, guarda()),
])

# BRASAS: a mão esquerda pega brasas do chão e joga para frente
anim("ch_lama", 1.0, False, [
    (0.0, guarda()),
    (0.3, guarda(duas_maos=0.0, giro=(0, 0, 30), tronco=(34, 0, 20), quadril=V(0, -0.2, 0), pega=V(-0.35, 0.95, 0.0),
                 lamina=V(-0.3, -0.3, 0.9), fio=V(0, 1, 0), mao_e=V(0.42, 0.55, 0.15), cot_e=(0.6, 0.6, -0.4))),
    (0.45, {"giro": (0, 0, -20), "tronco": (8, 0, -16), "quadril": V(0, -0.1, 0.06), "mao_e": V(0.15, 1.35, 0.5)}),
    (0.6, {"giro": (0, 0, -24), "tronco": (10, 0, -18), "mao_e": V(0.05, 1.25, 0.5)}),
    (1.0, guarda()),
])

# UIVO: peito para fora, braços abertos, cabeça para trás e depois para frente (grita)
anim("ch_uivo", 1.8, False, [
    (0.0, guarda()),
    (0.2, guarda(duas_maos=0.0, tronco=(24, 0, 0), cabeca=(20, 0, 0), quadril=V(0, -0.14, 0), pega=V(-0.38, 0.95, 0.1),
                 lamina=V(-0.4, -0.75, 0.5), mao_e=V(0.34, 1.0, 0.15))),
    (0.28, {"tronco": (-22, 0, 0), "cabeca": (-34, 0, 0), "quadril": V(0, -0.04, 0), "pega": V(-0.45, 1.25, 0.05),
            "lamina": V(-0.6, -0.5, 0.6), "mao_e": V(0.5, 1.4, 0.05), "cot_e": (0.5, 0.3, -0.8),
            "pe_e": (0.3, 0.12, 0.17, 20, 0), "pe_d": (-0.32, 0.12, -0.2, -30, 0)}),
    (0.7, {"tronco": (-18, 0, 0), "cabeca": (-24, 0, 0), "pega": V(-0.46, 1.27, 0.05), "mao_e": V(0.52, 1.42, 0.05)}),
    (0.8, {"tronco": (16, 0, 0), "cabeca": (12, 0, 0), "quadril": V(0, -0.12, 0.04)}),
    (1.0, guarda()),
])

# AJOELHAR (poder / esperando no salão): ajoelha, espada fincada na frente, mãos no pomo, cabeça baixa
ajoelhado = {"giro": (0, 0, 0), "tronco": (14, 0, 0), "cabeca": (26, 0, 0), "quadril": V(0, -0.42, -0.02),
             "duas_maos": 1.0, "pega": V(0.0, 1.0, 0.36), "lamina": V(0, -1.0, 0.06), "fio": V(1, 0, 0),
             "mao_e": V(0.1, 1.0, 0.35),
             "pe_e": (0.22, 0.12, 0.32, 10, 0), "pe_d": (-0.22, 0.14, -0.38, -10, 60)}
anim("ch_ajoelhar", 5.2, False, [
    (0.0, guarda()),
    (0.12, dict(ajoelhado, quadril=V(0, -0.36, 0.0))),
    (0.2, ajoelhado),
    (0.45, dict(ajoelhado, tronco=(18, 0, 0))),
    (0.7, ajoelhado),
    (0.82, dict(ajoelhado, cabeca=(-10, 0, 0))),
    (0.92, guarda(quadril=V(0, -0.12, 0))),
    (1.0, guarda()),
])

# EXPLODIR: do ajoelhado, levanta jogando os braços para cima e para fora
anim("ch_explodir", 2.0, False, [
    (0.0, ajoelhado),
    (0.5, dict(ajoelhado, tronco=(30, 0, 0), cabeca=(30, 0, 0))),
    (0.6, {"duas_maos": 0.0, "tronco": (-26, 0, 0), "cabeca": (-30, 0, 0), "quadril": V(0, -0.05, 0), "pega": V(-0.5, 1.4, 0.0),
           "lamina": V(-0.5, 0.7, 0.5), "fio": V(0, 0, 1), "mao_e": V(0.55, 1.5, 0.0), "cot_e": (0.5, 0.2, -0.8),
           "pe_e": (0.3, 0.12, 0.15, 20, 0), "pe_d": (-0.32, 0.12, -0.2, -30, 0)}),
    (0.8, {"tronco": (-20, 0, 0)}),
    (1.0, guarda()),
])

# DOR (cambaleia para trás)
anim("ch_dor", 0.6, False, [
    (0.0, guarda()),
    (0.25, guarda(tronco=(-18, 0, 10), cabeca=(-20, 0, 8), quadril=V(0, -0.06, -0.12), pega=V(-0.1, 1.2, 0.2))),
    (1.0, guarda()),
])
anim("ch_dor2", 0.75, False, [
    (0.0, guarda()),
    (0.3, guarda(duas_maos=0.0, tronco=(-24, 0, -16), cabeca=(-26, 0, -10), quadril=V(0, -0.1, -0.16), pega=V(-0.4, 1.1, 0.05),
                 lamina=V(-0.6, -0.4, 0.7), mao_e=V(0.4, 1.25, 0.05), pe_d=(-0.27, 0.12, -0.34, -24, 0))),
    (1.0, guarda()),
])

# APARADO (guarda quebrada): os braços voam para cima, cambaleia para trás e fica aberto
anim("av_guarda_quebrada", 1.4, False, [
    (0.0, guarda()),
    (0.12, guarda(duas_maos=0.0, tronco=(-26, 0, 8), cabeca=(-30, 0, 0), quadril=V(0, -0.04, -0.14), pega=V(-0.3, 1.75, -0.1),
                  lamina=V(-0.4, 0.6, -0.7), mao_e=V(0.42, 1.5, -0.05), cot_e=(0.6, 0.2, -0.7), pe_d=(-0.27, 0.12, -0.38, -24, 0))),
    (0.45, {"tronco": (14, 0, 6), "cabeca": (20, 0, 0), "quadril": V(0, -0.2, -0.1), "pega": V(-0.35, 0.95, 0.15),
            "lamina": V(-0.4, -0.8, 0.4), "mao_e": V(0.35, 0.95, 0.1)}),
    (0.8, {"tronco": (18, 0, 6), "cabeca": (26, 0, 0)}),
    (1.0, guarda()),
])

# DERRUBADO (contra-ataque): cai de costas no chão
anim("av_derrubado", 1.1, False, [
    (0.0, guarda(duas_maos=0.0, mao_e=V(0.35, 1.2, 0.1))),
    (0.25, {"tronco": (-30, 0, 0), "quadril": V(0, -0.3, -0.25), "pega": V(-0.4, 1.1, -0.1)}),
    (0.5, {"giro": (-70, 0, 0), "tronco": (-10, 0, 0), "cabeca": (10, 0, 0), "quadril": V(0, -0.72, -0.55), "pega": V(-0.45, 0.35, -0.6),
           "lamina": V(-0.4, -0.2, 0.9), "mao_e": V(0.45, 0.3, -0.6), "pe_e": (0.24, 0.15, 0.4, 10, -30), "pe_d": (-0.27, 0.2, 0.3, -20, -30)}),
    (1.0, {"giro": (-78, 0, 0), "quadril": V(0, -0.74, -0.6)}),
])
anim("av_levantar", 1.2, False, [
    (0.0, {**guarda(duas_maos=0.0, mao_e=V(0.45, 0.3, -0.6)), "giro": (-78, 0, 0), "tronco": (-10, 0, 0), "cabeca": (10, 0, 0),
           "quadril": V(0, -0.74, -0.6), "pega": V(-0.45, 0.35, -0.6), "lamina": V(-0.4, -0.2, 0.9),
           "pe_e": (0.24, 0.15, 0.4, 10, -30), "pe_d": (-0.27, 0.2, 0.3, -20, -30)}),
    (0.35, {"giro": (-20, 0, 0), "tronco": (30, 0, 0), "quadril": V(0, -0.5, -0.15), "mao_e": V(0.35, 0.4, 0.2),
            "pe_e": (0.24, 0.12, 0.3, 10, 0), "pe_d": (-0.27, 0.12, -0.2, -20, 40)}),
    (0.7, guarda(quadril=V(0, -0.2, 0))),
    (1.0, guarda()),
])

# MORRER: cai de joelhos, espada fincada, e tomba para frente
anim("ch_morrer", 2.2, False, [
    (0.0, guarda()),
    (0.15, guarda(tronco=(-20, 0, 0), cabeca=(-30, 0, 0), quadril=V(0, -0.1, -0.1))),
    (0.4, ajoelhado),
    (0.65, dict(ajoelhado, tronco=(30, 0, 0), cabeca=(40, 0, 0), quadril=V(0, -0.46, 0.02))),
    (1.0, dict(ajoelhado, tronco=(42, 0, 6), cabeca=(46, 0, 0), quadril=V(0, -0.5, 0.06), pega=V(0.0, 0.9, 0.42))),
])


# ---------------------------------------------------------------- bake
def main():
    so = os.environ.get("SO", "")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=ENTRADA)
    arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
    for o in list(bpy.data.objects):
        if o.type == 'MESH':
            bpy.data.objects.remove(o)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    if arm.animation_data is None:
        arm.animation_data_create()
    for tr in list(arm.animation_data.nla_tracks):
        arm.animation_data.nla_tracks.remove(tr)
    # um triângulo minúsculo preso ao esqueleto (sem malha o Godot não cria o Skeleton3D)
    me = bpy.data.meshes.new("ancora")
    me.from_pydata([(0, 0, 0.9), (0.001, 0, 0.9), (0, 0.001, 0.9)], [], [(0, 1, 2)])
    anc = bpy.data.objects.new("ancora", me)
    bpy.context.scene.collection.objects.link(anc)
    anc.vertex_groups.new(name="Hips").add([0, 1, 2], 1.0, 'REPLACE')
    anc.parent = arm
    anc.modifiers.new("Armature", 'ARMATURE').object = arm
    es = Esq(arm)
    for pb in arm.pose.bones:
        pb.rotation_mode = 'QUATERNION'
    feitas = []
    for nome, (dur, laco, chaves) in A.items():
        if so and nome not in so.split(","):
            continue
        ch = completar(chaves)
        acao = bpy.data.actions.new(nome)
        acao.use_fake_user = True
        arm.animation_data.action = acao
        if hasattr(acao, "slots"):
            if len(acao.slots) == 0:
                acao.slots.new(id_type='OBJECT', name=arm.name)
            arm.animation_data.action_slot = acao.slots[0]
        n_q = max(2, int(round(dur * FPS)))
        for f in range(n_q + 1):
            u = f / n_q
            pose = amostrar(ch, u, laco)
            D, Hp = resolver(es, pose)
            for n in es.ordem:
                pb = arm.pose.bones[n]
                p = es.pai[n]
                if p:
                    base = (es.R[p].inverted() @ es.R[n]).inverted() @ D[p].inverted() @ D[n]
                else:
                    base = es.R[n].inverted() @ D[n]
                pb.rotation_quaternion = base.to_quaternion()
                pb.keyframe_insert("rotation_quaternion", frame=f)
            pb = arm.pose.bones["Hips"]
            pb.location = es.R["Hips"].inverted() @ (Hp["Hips"] - es.H["Hips"])
            pb.keyframe_insert("location", frame=f)
        feitas.append(nome)
        print("ANIM %-20s %.2f s %3d quadros" % (nome, dur, n_q + 1))
    arm.animation_data.action = None
    for nome in feitas:
        tr = arm.animation_data.nla_tracks.new()
        tr.name = nome
        st = tr.strips.new(nome, 0, bpy.data.actions[nome])
        if hasattr(st, "action_slot") and len(bpy.data.actions[nome].slots) > 0:
            st.action_slot = bpy.data.actions[nome].slots[0]
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    for o in arm.children_recursive:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(filepath=SAIDA, export_format='GLB', use_selection=True, export_animations=True,
                              export_animation_mode='NLA_TRACKS', export_force_sampling=True,
                              export_def_bones=False, export_skins=True)
    print("SAIDA", SAIDA, len(feitas), "animações")


main()
