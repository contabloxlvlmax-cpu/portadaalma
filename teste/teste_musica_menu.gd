extends SceneTree
# A música do menu toca, repete e abaixa quando aperta Jogar.
var f := 0
var t := 0.0
func _initialize() -> void:
	change_scene_to_file("res://aventura/inicio.tscn")
func _process(d: float) -> bool:
	f += 1
	t += d
	var c := current_scene
	if c == null or not ("musica" in c) or c.musica == null:
		return t > 60.0
	if f == 120:
		var m: AudioStreamPlayer = c.musica
		var st = m.stream
		printerr("MUSICA tocando: ", m.playing, " | repete: ", st.loop if st is AudioStreamOggVorbis else false, " | duração ", snappedf(st.get_length(), 0.1), " s | volume ", snappedf(m.volume_db, 0.1), " dB")
		var ok: bool = m.playing and st is AudioStreamOggVorbis and st.loop
		printerr("TESTE MUSICA MENU ", "OK" if ok else "FALHOU")
		return true
	return false
