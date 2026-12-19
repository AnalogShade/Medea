extends SceneTree
func _initialize():
	var model = load("res://art/Rempart.glb").instantiate()
	root.add_child(model)
	model.print_tree()
	var animator = model.find_children("*","AnimationPlayer",true,false)[0]
	print(animator.get_animation_list())
	for clip in animator.get_animation_list():
		if "Local_" in clip:
			var a = animator.get_animation(clip)
			print(clip," ",a.length)
	var skeleton: Skeleton3D = model.find_children("*","Skeleton3D",true,false)[0]
	for i in skeleton.get_bone_count():
		var s := skeleton.get_bone_name(i)
		if s.ends_with("Hand") or s.ends_with("Head") or s.ends_with("Hips") or s.ends_with("Foot") or s.ends_with("ToeBase"):
			print(s," ",skeleton.get_bone_global_rest(i).origin)
	quit()
