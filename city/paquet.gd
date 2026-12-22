extends RefCounted
## Paquet de maillages : surfaces déjà encodées pour la carte graphique, en un seul bloc zstd dans une ressource.
## Deux fois plus léger qu'un .res compressé, décodable dans un fil d'arrière-plan.
static func ecrire(d: Dictionary) -> Resource:
	var s := {}
	for k in d.m: s[k] = (d.m[k] as ArrayMesh).get("_surfaces")
	var b := var_to_bytes({"s": s, "o": d.o}); var r := Resource.new()
	r.set_meta("z", b.compress(FileAccess.COMPRESSION_ZSTD)); r.set_meta("n", b.size())
	return r
static func lire(r: Resource) -> Dictionary:
	var z: PackedByteArray = r.get_meta("z")
	var d: Dictionary = bytes_to_var(z.decompress(r.get_meta("n"), FileAccess.COMPRESSION_ZSTD)); var m := {}
	for k in d.s:
		var a := ArrayMesh.new(); a.set("_surfaces", d.s[k]); m[k] = a
	return {"m": m, "o": d.o}
static func fiche(r: Resource) -> Dictionary: return bytes_to_var((r.get_meta("z") as PackedByteArray).decompress(r.get_meta("n"), FileAccess.COMPRESSION_ZSTD))
