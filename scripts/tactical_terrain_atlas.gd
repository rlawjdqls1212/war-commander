extends RefCounted

const MAPS := ["jsa", "kaesong_outskirts", "kaesong_city"]


static func texture(profile_id : String) -> Texture2D:
	if profile_id not in MAPS:
		return null
	var path := "res://assets/environment/%s_aerial.jpg" % profile_id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
