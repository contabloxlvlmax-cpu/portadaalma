#!/data/data/com.termux/files/usr/bin/bash
# SOULGATE OFFLINE (Soulgate Aventura) — atualiza o jogo no celular (Termux).
# Alias:  atualizar='bash ~/sgo/ferramentas/atualizar_termux.sh'
# 1) baixa a versão nova do GitHub em ~/sgo   2) copia para Documents/soulgate-aventura (a pasta que o Godot abre)
# 3) apaga do celular o que saiu do jogo   4) confere arquivo por arquivo.
# O Soulgate Online é outro repositório (soulgate-godot) e tem o seu próprio comando: atualizar-online.
SGO="$HOME/sgo"
DEST="$HOME/storage/shared/Documents/soulgate-aventura"

if [ "$1" != "--ja-baixado" ]; then
	echo "== Baixando o Soulgate Offline do GitHub..."
	cd "$SGO" || { echo "ERRO: não achei a pasta ~/sgo"; exit 1; }
	ANTES=$(md5sum "$SGO/ferramentas/atualizar_termux.sh" 2>/dev/null | cut -c1-32)
	git fetch -q --depth 1 origin main || { echo "ERRO: não consegui baixar. Confere a internet e roda de novo."; exit 1; }
	git reset -q --hard origin/main || { echo "ERRO no git reset"; exit 1; }
	DEPOIS=$(md5sum "$SGO/ferramentas/atualizar_termux.sh" | cut -c1-32)
	# se este próprio arquivo mudou, roda a versão nova
	if [ "$ANTES" != "$DEPOIS" ]; then
		exec bash "$SGO/ferramentas/atualizar_termux.sh" --ja-baixado "$@"
	fi
fi
cd "$SGO" || exit 1
echo "   versão: $(git log -1 --format='%h %s' | cut -c1-70)"

LIVRE=$(df -m "$HOME/storage/shared" 2>/dev/null | awk 'NR==2{print $4}')
echo "== Espaço livre no celular: ${LIVRE:-?} MB"
if [ -n "$LIVRE" ] && [ "$LIVRE" -lt 600 ]; then
	echo "ATENÇÃO: pouco espaço! Libere pelo menos 1 GB (fotos/vídeos) e rode de novo."
fi

LISTA="$HOME/.lista_sgo.txt"
git -c core.quotepath=off ls-files | grep -v '^export_presets.cfg$' > "$LISTA"

echo "== Copiando para a pasta do Godot (pode levar 1 minuto)..."
mkdir -p "$DEST"
: > "$HOME/erros_atualizar.txt"
tr '\n' '\0' < "$LISTA" | tar --null -T - -cf - \
	| tar -xf - -C "$DEST" --no-same-owner --no-same-permissions -m 2>> "$HOME/erros_atualizar.txt"
# faz o Godot procurar os arquivos novos ao abrir
rm -f "$DEST"/.godot/editor/filesystem_cache* 2>/dev/null

# apaga do celular os arquivos que saíram do jogo (nunca .godot, .import, .uid, export_presets)
PASTAS=()
for p in aventura modelos scripts ui sons data teste ferramentas; do
	[ -d "$DEST/$p" ] && PASTAS+=("$DEST/$p")
done
if [ ${#PASTAS[@]} -gt 0 ]; then
	find "${PASTAS[@]}" -type f | sed "s|^$DEST/||" | grep -vE '\.(import|uid)$' | sort > "$HOME/.no_cel.txt"
	sort "$LISTA" > "$HOME/.no_git.txt"
	N=0
	while IFS= read -r rel; do
		rm -f "$DEST/$rel"; N=$((N + 1))
	done < <(comm -23 "$HOME/.no_cel.txt" "$HOME/.no_git.txt")
	[ $N -gt 0 ] && echo "   apagados $N arquivos velhos"
	find "${PASTAS[@]}" -mindepth 1 -type d -empty -delete 2>/dev/null
fi

echo "== Conferindo..."
FALTA=0
while IFS= read -r f; do
	if [ ! -f "$DEST/$f" ] || [ "$(stat -c %s "$SGO/$f")" != "$(stat -c %s "$DEST/$f")" ]; then
		FALTA=$((FALTA + 1))
		[ $FALTA -le 5 ] && echo "   faltou: $f"
	fi
done < "$LISTA"

if [ $FALTA -eq 0 ]; then
	echo ""
	echo "PRONTO! Soulgate Offline atualizado."
	echo "No Godot, abra o projeto SOULGATE AVENTURA (pasta Documents/soulgate-aventura),"
	echo "espere a barra de importar terminar e aperte Play."
else
	echo ""
	echo "DEU PROBLEMA: $FALTA arquivos não foram copiados."
	echo "Mande um print desta tela para o Claude. Erros:"
	head -5 "$HOME/erros_atualizar.txt"
fi
