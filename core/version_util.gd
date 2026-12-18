class_name VersionUtil
extends RefCounted


static func parse(v: String) -> Array:
	var clean := v.strip_edges().trim_prefix("v").trim_prefix("V")
	var out: Array = []
	for part in clean.split("."):
		out.append(part.to_int())
	while out.size() < 3:
		out.append(0)
	return out


## remote, local'den yeniyse true
static func is_newer(remote: String, local: String) -> bool:
	var a := parse(remote)
	var b := parse(local)
	for i in 3:
		if a[i] != b[i]:
			return a[i] > b[i]
	return false
