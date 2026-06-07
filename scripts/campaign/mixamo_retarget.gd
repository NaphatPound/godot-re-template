class_name MixamoRetarget
extends RefCounted
## Helpers for reusing the provided Mixamo animation packs across the campaign characters.
##
## Every animation FBX in the packs stores its single clip as `mixamo_com`. The proven merge pattern
## (see player.gd `_merge_shoot_clip`) is: load the FBX as a PackedScene, instantiate it, find its
## AnimationPlayer, duplicate the clip, and add it to a target model's AnimationPlayer library under a
## friendly name. This class generalises that, and adds two fix-ups:
##   • remap_tracks() — zombie-001.fbx names its bones `mixamorig5_*` while the Scary Zombie clips were
##     authored against `mixamorig_*`, so the clip won't bind until we rewrite the bone segment of each
##     track path. (zombie-002 / player.fbx / mini-boss use `mixamorig_` and need no remap.)
##   • strip_hips_xz() — force a locomotion clip in-place by zeroing the hips' horizontal translation, so
##     a code-driven CharacterBody3D doesn't fight baked root motion (foot-slide).

const SOURCE_CLIP := "mixamo_com"


## Merge one clip from `fbx_path` into `into`'s library "" under `friendly`.
## `loop` sets LOOP_LINEAR (locomotion) vs LOOP_NONE (one-shots). If `bone_prefix` != "mixamorig_",
## the clip's bone tracks are remapped from `mixamorig_` to that prefix (for zombie-001's `mixamorig5_`).
## `strip_root` zeroes the hips' horizontal travel (every campaign clip is code-driven, so we keep them
## in place). Returns true on success.
static func merge_clip(into: AnimationPlayer, fbx_path: String, friendly: String,
		loop: bool = true, bone_prefix: String = "mixamorig_", strip_root: bool = false) -> bool:
	if into == null:
		return false
	var ps := load(fbx_path) as PackedScene
	if ps == null:
		push_error("MixamoRetarget: cannot load " + fbx_path)
		return false
	var inst := ps.instantiate()
	var src := _find_anim_player(inst)
	var ok := false
	if src != null:
		var clip_name := SOURCE_CLIP if src.has_animation(SOURCE_CLIP) else _first_anim(src)
		if clip_name != "":
			var clip: Animation = src.get_animation(clip_name).duplicate(true)
			clip.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
			if bone_prefix != "mixamorig_":
				remap_tracks(clip, "mixamorig_", bone_prefix)
			if strip_root:
				strip_hips_xz(clip, bone_prefix)
			var lib := into.get_animation_library("")
			if lib == null:
				lib = AnimationLibrary.new()
				into.add_animation_library("", lib)
			if lib.has_animation(friendly):
				lib.remove_animation(friendly)
			lib.add_animation(friendly, clip)
			ok = true
		else:
			push_error("MixamoRetarget: no clip in " + fbx_path)
	else:
		push_error("MixamoRetarget: no AnimationPlayer in " + fbx_path)
	inst.free()
	return ok


## Rewrite the bone-name segment of every track path from `from_prefix*` to `to_prefix*`.
## Track paths look like "<node path>:mixamorig_Hips"; only the part after the LAST ":" is touched, so
## non-bone tracks (blend shapes like "Body:blend_shapes/...") are left untouched.
static func remap_tracks(clip: Animation, from_prefix: String, to_prefix: String) -> void:
	for i in clip.get_track_count():
		var path := String(clip.track_get_path(i))
		var colon := path.rfind(":")
		if colon == -1:
			continue
		var node_part := path.substr(0, colon + 1)      # keep "<node>:"
		var bone_part := path.substr(colon + 1)         # e.g. "mixamorig_Hips"
		if bone_part.begins_with(from_prefix):
			bone_part = to_prefix + bone_part.substr(from_prefix.length())
			clip.track_set_path(i, NodePath(node_part + bone_part))


## Zero the X/Z of the hips position track keys (keep Y bob) so the clip animates in place. `bone_prefix`
## selects which hips bone ("mixamorig_Hips" by default). Safe no-op if the clip is already in-place.
static func strip_hips_xz(clip: Animation, bone_prefix: String = "mixamorig_") -> void:
	var hips := bone_prefix + "Hips"
	for t in clip.get_track_count():
		if clip.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if not String(clip.track_get_path(t)).ends_with(":" + hips):
			continue
		for k in clip.track_get_key_count(t):
			var pos: Vector3 = clip.track_get_key_value(t, k)
			pos.x = 0.0
			pos.z = 0.0
			clip.track_set_key_value(t, k, pos)


# --- internals ---
static func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var f := _find_anim_player(c)
		if f != null:
			return f
	return null


static func _first_anim(ap: AnimationPlayer) -> String:
	var list := ap.get_animation_list()
	return list[0] if list.size() > 0 else ""
