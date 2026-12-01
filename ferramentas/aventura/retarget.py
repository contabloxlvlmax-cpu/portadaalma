# Soulgate Aventura — passa animações da "Universal Animation Library" 1 e 2 (Quaternius, CC0)
# para o esqueleto dos nossos heróis (nomes do Mixamo, 25 ossos, pose de descanso em "A").
#
# Uso: python3 -I ferramentas/aventura/retarget.py res_modelo.glb saida_anims.glb
#   ex.: python3 -I ferramentas/aventura/retarget.py modelos/guardiao.glb aventura/modelos/anim/g.glb
#
# Como funciona: para cada osso, a rotação no mundo da animação de origem é aplicada ao osso do herói
# depois de "alinhar" as duas poses de descanso (a do kit é em T, a nossa em A): assim, quando a
# origem aponta o braço para baixo, o nosso herói também aponta para baixo.
# O quadril copia a posição (sem o deslocamento do osso "root": as animações ficam no lugar).

import bpy, sys, os, math
from mathutils import Matrix, Quaternion, Vector

KITS = os.environ.get("SOULGATE_KITS", "/home/claude/dl")
UAL1 = os.path.join(KITS, "x_universal_animation_librarystandard", "Animation Library[Standard]", "Godot",
                    "AnimationLibrary_Godot_Standard.glb")
UAL2 = os.path.join(KITS, "x_universal_animation_library_2standard", "Universal Animation Library 2 [Standard]",
                    "Unreal-Godot", "UAL2_Standard.glb")

# osso do herói -> osso na UAL1 / UAL2
MAPA1 = {"Hips": "DEF-hips", "Spine": "DEF-spine.001", "Spine1": "DEF-spine.002", "Spine2": "DEF-spine.003",
         "Neck": "DEF-neck", "Head": "DEF-head"}
MAPA2 = {"Hips": "pelvis", "Spine": "spine_01", "Spine1": "spine_02", "Spine2": "spine_03",
         "Neck": "neck_01", "Head": "Head"}
for lado, l1, l2 in (("Left", "L", "l"), ("Right", "R", "r")):
    MAPA1.update({lado + "Shoulder": "DEF-shoulder." + l1, lado + "Arm": "DEF-upper_arm." + l1,
                  lado + "ForeArm": "DEF-forearm." + l1, lado + "Hand": "DEF-hand." + l1,
                  lado + "UpLeg": "DEF-thigh." + l1, lado + "Leg": "DEF-shin." + l1,
                  lado + "Foot": "DEF-foot." + l1, lado + "ToeBase": "DEF-toe." + l1})
    MAPA2.update({lado + "Shoulder": "clavicle_" + l2, lado + "Arm": "upperarm_" + l2,
                  lado + "ForeArm": "lowerarm_" + l2, lado + "Hand": "hand_" + l2,
                  lado + "UpLeg": "thigh_" + l2, lado + "Leg": "calf_" + l2,
                  lado + "Foot": "foot_" + l2, lado + "ToeBase": "ball_" + l2})

# KayKit "Character Animations 1.1" (Kay Lousberg, CC0) — Rig_Medium: menos ossos (sem pescoço e clavícula)
KAYKIT = os.environ.get("SOULGATE_KAYKIT", os.path.join(KITS, "kaykit"))
MAPA3 = {"Hips": "hips", "Spine": "spine", "Spine1": "chest", "Head": "head"}
for lado, l3 in (("Left", "l"), ("Right", "r")):
    MAPA3.update({lado + "Arm": "upperarm." + l3, lado + "ForeArm": "lowerarm." + l3, lado + "Hand": "wrist." + l3,
                  lado + "UpLeg": "upperleg." + l3, lado + "Leg": "lowerleg." + l3,
                  lado + "Foot": "foot." + l3, lado + "ToeBase": "toes." + l3})
ARQ_KAYKIT = {"km": "Rig_Medium_CombatMelee.glb", "kr": "Rig_Medium_CombatRanged.glb", "kg": "Rig_Medium_General.glb",
              "ka": "Rig_Medium_MovementAdvanced.glb", "kb": "Rig_Medium_MovementBasic.glb",
              "ks": "Rig_Medium_Special.glb", "ki": "Rig_Medium_Simulation.glb"}

# para onde cada osso "aponta" (o filho usado para medir a direção)
FILHO = {"Hips": "Spine", "Spine": "Spine1", "Spine1": "Spine2", "Spine2": "Neck", "Neck": "Head"}
for lado in ("Left", "Right"):
    FILHO.update({lado + "Shoulder": lado + "Arm", lado + "Arm": lado + "ForeArm", lado + "ForeArm": lado + "Hand",
                  lado + "UpLeg": lado + "Leg", lado + "Leg": lado + "Foot", lado + "Foot": lado + "ToeBase"})

# (origem, nome da animação na origem, nome novo, repete?)
LISTA = [
    (1, "Idle_Loop", "av_parado", True),
    (1, "Jog_Fwd_Loop", "av_trote", True),
    (1, "Sprint_Loop", "av_correr", True),
    (1, "Walk_Loop", "av_andar", True),
    (1, "Jump_Start", "av_pulo_ini", False),
    (1, "Jump_Loop", "av_pulo_ar", True),
    (1, "Jump_Land", "av_pulo_fim", False),
    (1, "Roll", "av_rolar", False),
    (1, "Crouch_Fwd_Loop", "av_agachado_andar", True),
    (1, "Crouch_Idle_Loop", "av_agachado", True),
    (1, "Sword_Attack", "av_espada", False),
    (1, "Interact", "av_interagir", False),
    (1, "Push_Loop", "av_empurrar", True),
    (1, "Hit_Chest", "av_dor", False),
    (2, "ClimbUp_1m_RM", "av_escalar", False),
    (2, "NinjaJump_Start", "av_salto_ini", False),
    (2, "NinjaJump_Idle_Loop", "av_salto_ar", True),
    (2, "NinjaJump_Land", "av_salto_fim", False),
    (2, "Sword_Regular_A", "av_golpe_a", False),
    (2, "Sword_Regular_B", "av_golpe_b", False),
    (2, "Sword_Regular_C", "av_golpe_c", False),
    (2, "Sword_Block", "av_defender", True),
    (2, "Slide_Loop", "av_deslizar", True),
    # escudo, aparar e luta (etapa 47)
    (2, "Idle_Shield_Loop", "av_escudo", True),
    (2, "Shield_OneShot", "av_aparar", False),
    (2, "Idle_Shield_Break", "av_guarda_quebrada", False),
    (2, "Hit_Knockback", "av_derrubado", False),
    (2, "LayToIdle", "av_levantar", False),
    (2, "Sword_Dash_RM", "av_estocada", False),
    (1, "Death01", "av_morrer", False),
    (1, "Hit_Head", "av_dor2", False),
]


# animações do CHEFE (o cavaleiro do salão): golpes de espadão, uivo, poder, mortais (o giro do corpo é no jogo)
LISTA_CHEFE = [
    ("km", "Melee_2H_Idle", "ch_parado", True),
    ("kb", "Walking_B", "ch_andar", True),
    ("kb", "Running_A", "ch_correr", True),
    ("ka", "Running_Strafe_Left", "ch_lado_e", True),
    ("ka", "Running_Strafe_Right", "ch_lado_d", True),
    ("ka", "Dodge_Backward", "ch_recuar", False),
    ("ka", "Dodge_Forward", "ch_avancar", False),
    ("km", "Melee_2H_Attack_Chop", "ch_golpe_cima", False),
    ("km", "Melee_2H_Attack_Slice", "ch_corte_largo", False),
    ("km", "Melee_2H_Attack_Spin", "ch_giro", False),
    ("km", "Melee_2H_Attack_Spinning", "ch_giro_continuo", True),
    ("km", "Melee_2H_Attack_Stab", "ch_estocada", False),
    ("km", "Melee_1H_Attack_Jump_Chop", "ch_salto_golpe", False),
    ("km", "Melee_1H_Attack_Slice_Diagonal", "ch_corte_diag", False),
    ("km", "Melee_1H_Attack_Slice_Horizontal", "ch_corte_horiz", False),
    ("km", "Melee_1H_Attack_Stab", "ch_estocada_leve", False),
    ("km", "Melee_1H_Attack_Chop", "ch_corte_baixo", False),
    ("ks", "Skeletons_Taunt", "ch_uivo", False),
    ("kr", "Ranged_Magic_Spellcasting_Long", "ch_canalizar", True),
    ("kr", "Ranged_Magic_Summon", "ch_explodir", False),
    ("kg", "Throw", "ch_lama", False),
    ("kg", "Hit_A", "ch_dor", False),
    ("kg", "Hit_B", "ch_dor2", False),
    ("kg", "Death_A", "ch_morrer", False),
    ("kb", "Jump_Full_Long", "ch_pulo", False),
    ("ki", "Lie_StandUp", "ch_levantar_kk", False),
    (1, "Fixing_Kneeling", "ch_ajoelhar", True),
    (2, "Idle_Shield_Break", "av_guarda_quebrada", False),
    (2, "Hit_Knockback", "av_derrubado", False),
    (2, "LayToIdle", "av_levantar", False),
]
if os.environ.get("SOULGATE_LISTA") == "chefe":
    LISTA = LISTA_CHEFE


def importar(caminho):
    antes = set(bpy.data.objects)
    acoes_antes = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=caminho)
    novos = [o for o in bpy.data.objects if o not in antes]
    arm = [o for o in novos if o.type == 'ARMATURE'][0]
    acoes = {a.name: a for a in bpy.data.actions if a not in acoes_antes}
    return arm, novos, acoes


def rot_entre(a, b):
    a = a.normalized()
    b = b.normalized()
    return a.rotation_difference(b).to_matrix()


def cabeca_mundo(arm, nome):
    return arm.matrix_world @ arm.data.bones[nome].head_local


def main():
    modelo, saida = sys.argv[-2], sys.argv[-1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    alvo, objs_alvo, acoes_alvo = importar(modelo)
    # apaga as malhas do herói: o arquivo de saída só leva o esqueleto e as animações
    for o in objs_alvo:
        if o.type == 'MESH':
            bpy.data.objects.remove(o)
    for a in list(acoes_alvo.values()):
        bpy.data.actions.remove(a)
    fontes = {}
    usadas = set(x[0] for x in LISTA)
    origens = [(1, UAL1, MAPA1), (2, UAL2, MAPA2)] + [(k, os.path.join(KAYKIT, a), MAPA3) for k, a in ARQ_KAYKIT.items()]
    for k, cam, mapa in origens:
        if k not in usadas:
            continue
        arm, objs, acoes = importar(cam)
        for o in objs:
            if o.type == 'MESH':
                bpy.data.objects.remove(o)
        fontes[k] = (arm, acoes, mapa)

    mw_a = alvo.matrix_world
    ossos = [b.name for b in alvo.data.bones]
    rest_a = {n: (mw_a @ alvo.data.bones[n].matrix_local).to_3x3().normalized() for n in ossos}
    pais = {n: (alvo.data.bones[n].parent.name if alvo.data.bones[n].parent else None) for n in ossos}
    altura_a = cabeca_mundo(alvo, "Hips").z

    for pb in alvo.pose.bones:
        pb.rotation_mode = 'QUATERNION'
    if alvo.animation_data is None:
        alvo.animation_data_create()

    feitas = []
    for k, nome_src, nome_novo, repete in LISTA:
        arm, acoes, mapa = fontes[k]
        if nome_src not in acoes:
            print("FALTA", nome_src)
            continue
        mw_s = arm.matrix_world
        root = "root" if "root" in arm.data.bones else None
        # alinhamento das poses de descanso, osso a osso
        rest_s = {}
        alinhar = {}
        for n, ns in mapa.items():
            if n not in rest_a or ns not in arm.data.bones:
                continue
            rest_s[n] = (mw_s @ arm.data.bones[ns].matrix_local).to_3x3().normalized()
            fi = FILHO.get(n)
            while fi is not None and fi not in mapa:
                fi = FILHO.get(fi)
            if fi is not None:
                d_a = cabeca_mundo(alvo, fi) - cabeca_mundo(alvo, n)
                d_s = cabeca_mundo(arm, mapa[fi]) - cabeca_mundo(arm, ns)
                alinhar[n] = rot_entre(d_a, d_s)
            elif n.endswith("Hand"):
                alinhar[n] = alinhar.get(n.replace("Hand", "ForeArm"), Matrix.Identity(3))
            else:
                alinhar[n] = Matrix.Identity(3)
        altura_s = cabeca_mundo(arm, mapa["Hips"]).z
        esc = altura_a / altura_s
        hips_rest_s = (mw_s @ arm.data.bones[mapa["Hips"]].head_local)
        hips_rest_a = cabeca_mundo(alvo, "Hips")

        acao = acoes[nome_src]
        arm.animation_data.action = acao
        if hasattr(acao, "slots") and len(acao.slots) > 0:
            arm.animation_data.action_slot = acao.slots[0]
        f0, f1 = int(acao.frame_range[0]), int(acao.frame_range[1])
        nova = bpy.data.actions.new(nome_novo)
        nova.use_fake_user = True
        alvo.animation_data.action = nova
        if hasattr(nova, "slots"):
            if len(nova.slots) == 0:
                nova.slots.new(id_type='OBJECT', name=alvo.name)
            alvo.animation_data.action_slot = nova.slots[0]
        for f in range(f0, f1 + 1):
            bpy.context.scene.frame_set(f)
            desejada = {}
            for n in ossos:
                if n in rest_s:
                    rs = (mw_s @ arm.pose.bones[mapa[n]].matrix).to_3x3().normalized()
                    desejada[n] = rs @ rest_s[n].inverted() @ alinhar[n] @ rest_a[n]
            # ossos sem par (pontas): seguem o pai como no descanso
            for n in ossos:
                if n not in desejada:
                    p = pais[n]
                    if p and p in desejada:
                        desejada[n] = desejada[p] @ rest_a[p].inverted() @ rest_a[n]
                    else:
                        desejada[n] = rest_a[n]
            for n in ossos:
                pb = alvo.pose.bones[n]
                p = pais[n]
                if p:
                    base = (rest_a[p].inverted() @ rest_a[n]).inverted() @ desejada[p].inverted() @ desejada[n]
                else:
                    base = rest_a[n].inverted() @ desejada[n]
                pb.rotation_quaternion = base.to_quaternion()
                pb.keyframe_insert("rotation_quaternion", frame=f - f0)
            # posição do quadril (no espaço do osso "root" da origem: sem andar para frente)
            hp = mw_s @ arm.pose.bones[mapa["Hips"]].head
            if root:
                rm = mw_s @ arm.pose.bones[root].matrix
                rr = mw_s @ arm.data.bones[root].matrix_local
                hp = rr @ (rm.inverted() @ hp)
            delta = (hp - hips_rest_s) * esc
            pb = alvo.pose.bones["Hips"]
            pb.location = rest_a["Hips"].inverted() @ delta
            pb.keyframe_insert("location", frame=f - f0)
        feitas.append(nome_novo)
        print("ANIM %-18s <- %-22s %3d quadros" % (nome_novo, nome_src, f1 - f0 + 1))
        # zera a pose para a próxima
        for pb in alvo.pose.bones:
            pb.rotation_quaternion = Quaternion()
            pb.location = Vector()

    # remove as origens e exporta só o esqueleto do herói com as animações novas
    for k in fontes:
        arm = fontes[k][0]
        for a in list(fontes[k][1].values()):
            bpy.data.actions.remove(a)
        bpy.data.objects.remove(arm)
    alvo.animation_data.action = None
    for tr in list(alvo.animation_data.nla_tracks):
        alvo.animation_data.nla_tracks.remove(tr)
    # cada ação no seu próprio trilho NLA para o exportador levar todas
    for nome in feitas:
        tr = alvo.animation_data.nla_tracks.new()
        tr.name = nome
        st = tr.strips.new(nome, 0, bpy.data.actions[nome])
        if hasattr(st, "action_slot") and len(bpy.data.actions[nome].slots) > 0:
            st.action_slot = bpy.data.actions[nome].slots[0]
    os.makedirs(os.path.dirname(os.path.abspath(saida)), exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    alvo.select_set(True)
    bpy.ops.export_scene.gltf(filepath=saida, export_format='GLB', use_selection=True, export_animations=True,
                              export_animation_mode='NLA_TRACKS', export_force_sampling=True,
                              export_def_bones=False, export_skins=True)
    print("SAIDA", saida, len(feitas), "animações")


main()
