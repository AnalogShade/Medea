extends Node3D

const ANGLE := -PI/2.0
const RANGE_M := {"Canopy":86.0, "Cedars":86.0, "Woodland Edges":29.0, "Shrub Layer":35.0,
	"Ground Cover":26.0, "Stair Planting":34.0, "Rooftop Growth":48.0}
var mats := {}
var plants := []
var sun := DirectionalLight3D.new()
var data: Dictionary
var leaf := Shader.new()
var environment := Environment.new()
var world := WorldEnvironment.new()

func tex(path: String) -> Texture2D:
	return load("res://art/"+path)

func prepare_materials():
	leaf.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D base : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D cut : filter_linear_mipmap;
uniform vec3 tint=vec3(1.0);
void fragment(){
	ALBEDO=texture(base,UV).rgb*tint;
	ALPHA=texture(cut,UV).r;
	ALPHA_SCISSOR_THRESHOLD=0.39;
	ROUGHNESS=0.82;
	BACKLIGHT=ALBEDO*0.24;
}
"""
	for id in data.materials:
		var info: Dictionary = data.materials[id]
		if info.has("alpha"):
			var mat := ShaderMaterial.new()
			mat.shader = leaf
			mat.set_shader_parameter("base",tex(info.diff))
			mat.set_shader_parameter("cut",tex(info.alpha))
			if info.label.begins_with("Fallen"):
				mat.set_shader_parameter("tint",Vector3(1.4,0.55,0.2))
			mats[id] = mat
		else:
			var mat := StandardMaterial3D.new()
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			mat.albedo_texture = tex(info.diff)
			if info.has("normal"):
				mat.normal_enabled = true
				mat.normal_texture = tex(info.normal)
				mat.normal_scale = 0.72
			if info.has("rough"):
				mat.roughness_texture = tex(info.rough)
			if info.label.begins_with("Rain"):
				mat.roughness = 0.32
				mat.albedo_color = Color("aaaeb1")
			if info.label.begins_with("10 |"):
				mat.albedo_color = Color("282525")
			if info.label.begins_with("03 |"):
				mat.albedo_color = Color("91f5ef")
			mats[id] = mat


func build():
	data = JSON.parse_string(FileAccess.get_file_as_string("res://art/source.json"))
	prepare_materials()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = tex("PBR/Daylight.hdr")
	environment.sky.sky_material = sky_mat
	environment.background_energy_multiplier = 0.45
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("deeaff")
	environment.ambient_light_energy = 0.32
	environment.ambient_light_sky_contribution = 0.0
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.ssao_enabled = true
	environment.ssao_radius = 1.2
	environment.ssao_intensity = 2.0
	environment.fog_enabled = true
	environment.fog_density = 0.0018
	environment.fog_sky_affect = 0.08
	world.environment = environment
	add_child(world)
	add_child(sun)
	sun.rotation_degrees = Vector3(-47,32,0)
	sun.light_energy = 1.32
	sun.light_color = Color("fff1dd")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70
	var library: Node = load("res://art/medea.glb").instantiate()
	var meshes := {}
	for n in library.find_children("*","MeshInstance3D",true,false):
		var mesh: Mesh = n.mesh
		for s in mesh.get_surface_count():
			var name_mat := mesh.surface_get_material(s).resource_name
			assert(mats.has(name_mat), "Matériau inconnu " + name_mat)
			mesh.surface_set_material(s,mats[name_mat])
		meshes[int(n.name.trim_prefix("Geo_"))] = mesh
	library.free()
	print("Maillages ",meshes.size()," / matériaux ",mats.size())
	assert(meshes.size()==134)
	var axis := Basis(Vector3.RIGHT,ANGLE)
	for row in data.instances:
		# Le socle et les travées sont chargés séparément par destructibles.gd.
		if row[1].begins_with("04 |"):continue
		var item := MeshInstance3D.new()
		item.mesh = meshes[int(row[0])]
		var t: Array = row[2]
		var b := Basis(Vector3(t[0],t[4],t[8]),Vector3(t[1],t[5],t[9]),Vector3(t[2],t[6],t[10]))
		item.transform = Transform3D(axis*b*axis.inverse(),axis*Vector3(t[3],t[7],t[11]))
		if not row[1].left(2).is_valid_int():
			if not clear_trail(item,row[1]):
				item.free()
				continue
			plants.append([item,row[1]])
		add_child(item)
	print("Végétaux ",plants.size())


	configure(true)

# La végétation est purement visuelle. Dégager les sorties des abris et
# garder les fougères sous le regard des joueurs sur les deux chemins.
func clear_trail(item:MeshInstance3D,group:String)->bool:
	var x:=absf(item.position.x)
	var z:=item.position.z
	var path:=(z>=1 and z<13 and x>12.5 and x<26) or (
		z>=13 and z<23 and x>8 and x<19.5) or (
		z>=23 and z<34 and (absf(x-10.5)<2.2 or absf(x-18.3)<2.8)) or (
		z>=34 and z<44 and x>7 and x<21.8)
	if not path:return true
	if group in ["Canopy","Cedars"]:
		return (x<10.5 and z>37) or (x>16 and z>11 and z<18.8)
	if group in ["Stair Planting","Shrub Layer","Woodland Edges"]:
		item.scale*=0.48
	return true

func configure(reduced:bool):
	sun.directional_shadow_max_distance = 70 if reduced else 100
	for pair in plants:
		var item: MeshInstance3D = pair[0]
		var group: String = pair[1]
		item.visibility_range_end = RANGE_M.get(group,0.0) if reduced else 0.0
		item.visibility_range_end_margin = 2.0 if item.visibility_range_end > 0 else 0.0
		item.lod_bias = 0.28 if reduced else 1.0
		var keep := group in ["Canopy","Cedars","Fan Palms","Climbing Plants"]
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if keep or not reduced else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
