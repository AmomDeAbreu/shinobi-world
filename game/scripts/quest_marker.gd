extends Node3D
## Marcador flutuante que gira e balança, visível à distância.

var color := Color(1, 0.8, 0.2)
var beam := false
var t := 0.0
var gem: MeshInstance3D


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gem = MeshInstance3D.new()
	var p := PrismMesh.new()
	p.size = Vector3(0.28, 0.32, 0.08)
	gem.mesh = p
	gem.rotation_degrees.x = 180
	gem.material_override = mat
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gem)
	if beam:
		var b := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.03
		c.bottom_radius = 0.03
		c.height = 1.6
		b.mesh = c
		b.position.y = 0.6
		var bm := mat.duplicate()
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.albedo_color = Color(color, 0.35)
		b.material_override = bm
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		gem.position.y = 1.5


func _process(delta: float) -> void:
	t += delta
	gem.rotation.y = t * 2.0
	gem.position.y = (1.5 if beam else 0.0) + sin(t * 3.0) * 0.06
