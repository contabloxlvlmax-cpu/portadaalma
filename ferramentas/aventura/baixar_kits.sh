#!/bin/bash
# Baixa os kits CC0 da Quaternius usados no Soulgate Aventura (não ficam no git, são grandes).
# Coloca em $SOULGATE_KITS (padrão /home/claude/dl), cada um na sua pasta x_<nome>.
set -e
DEST=${SOULGATE_KITS:-/home/claude/dl}
mkdir -p "$DEST"; cd "$DEST"
for f in medieval_village_megakitstandard stylized_nature_megakitstandard fantasy_props_megakitstandard \
         universal_animation_librarystandard universal_animation_library_2standard; do
  [ -f $f.zip ] || curl -sSL -o $f.zip https://opengameart.org/sites/default/files/$f.zip
  mkdir -p x_$f && unzip -q -o $f.zip -d x_$f
done
# o kit de enfeites procura as texturas na mesma pasta dos .gltf
cd x_fantasy_props_megakitstandard/Exports/glTF && for t in ../../Textures/*.png; do ln -sf "$t" .; done
echo "kits prontos em $DEST"
