class_name Mapa
extends Node3D
## Raiz de todos los mapas. La geometria se genera con generar_mapa_gris.gd.

@onready var _region: NavigationRegion3D = $Navegacion


func _enter_tree() -> void:
	# La malla usa celdas de 0,2 m para que radio 0,4 y altura 1,2 sean exactos.
	# El mapa de navegacion debe usar lo mismo antes de que entre la region.
	var malla: NavigationMesh = ($Navegacion as NavigationRegion3D).navigation_mesh
	var rid: RID = get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(rid, malla.cell_size)
	NavigationServer3D.map_set_cell_height(rid, malla.cell_height)


## Mapa de navegacion en el que estan la malla y los enlaces.
func mapa_navegacion() -> RID:
	return _region.get_navigation_map()
