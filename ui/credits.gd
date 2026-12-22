extends RefCounted
## Générique. Les sources des autres modules viennent de THIRD_PARTY.md, embarqué dans l'application.
const LINES := [
	["titre", "ALTITUDE"], ["", ""],
	["poste", "Un jeu dirigé par"], ["nom", "Julien"],
	["poste", "Avec"], ["nom", "Noé Vasseur, Maya Vasseur, Samir Daoud"], ["nom", "Inès Karam, Anton Leduc, Marc Hélion"], ["nom", "Le commissaire Ferrand, le docteur Ribes, Vidal"], ["nom", "et René, gardien de nuit"],
	["poste", "Typographies"], ["nom", "Jost, par Owen Earl"], ["nom", "Barlow, par Jeremy Tribby"], ["petit", "Licence SIL Open Font 1.1"],
	["poste", "Icônes"], ["nom", "Tabler Icons, par Paweł Kuna"], ["petit", "Licence MIT. Pictogrammes des pouvoirs dessinés pour le jeu."],
	["poste", "Moteur"], ["nom", "Godot Engine"], ["petit", "Licence MIT. © Juan Linietsky, Ariel Manzur et les contributeurs de Godot."],
]

static func all() -> Array:
	var l := LINES.duplicate()
	var p := "res://THIRD_PARTY.md"
	if FileAccess.file_exists(p):
		l.append(["poste", "Ressources tierces"])
		var links := RegEx.create_from_string("\\[([^\\]]+)\\]\\([^)]*\\)")
		for raw in FileAccess.get_file_as_string(p).split("\n"):
			var t := links.sub(raw, "$1", true).replace("**", "").replace("`", "").strip_edges()
			if t.begins_with("|---") or t == "" or t.begins_with("|-"): continue
			if t.begins_with("#"): l.append(["nom", t.lstrip("# ")])
			else: l.append(["petit", t.trim_prefix("- ").trim_prefix("|").trim_suffix("|").replace("|", " · ")])
	l.append(["poste", "Licence du moteur"])
	for t in Engine.get_license_text().split("\n"):
		if t.strip_edges() != "": l.append(["petit", t.strip_edges()])
	l.append_array([["", ""], ["poste", "Et la ville de"], ["nom", "Port Azur"], ["", ""], ["", ""], ["petit", "Merci d'avoir joué."]])
	return l
