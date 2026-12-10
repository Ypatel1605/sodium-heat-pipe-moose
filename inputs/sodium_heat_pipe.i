# Geometry
r_vapor = 7.0e-3 #vapor core radius
t_wick = 1.0e-3	#Wick Tickness
t_wall = 1.0e-3 #Wall thickness
r_outer = ${fparse r_vapor + t_wick + t_wall}
L_evap = 0.30
L_adia = 0.20
L_cond = 0.50

[Mesh]
    coord_type = RZ

    [pipe]
        type = CartesianMeshGenerator
        dim = 2
        dx = '${r_vapor} ${t_wick} ${t_wall}'  # Column widths: Vapour, Wick, Wall
        ix = '8 4 4'                            # Elements per Column
        dy = '${L_evap} ${L_adia} ${L_cond}'    # Row Heights: Evap, Adiabatic, cond
        iy = '60 40 100'                        # Elements per Row
        subdomain_id = '0 1 2
                        0 1 2
                        0 1 2'                  # One row per section, one ID per Column
    []
    [name_blocks]
        type = RenameBlockGenerator
        input = pipe
        old_block = '0 1 2'
        new_block = 'vapour_core wick wall'
    []
    [evaporator_surface]
        type = ParsedGenerateSideset
        input = name_blocks
        combinatorial_geometry = 'x > ${fparse r_outer - 1e-6} & y< ${L_evap}'
        new_sideset_name = evaporator_outer
        include_only_external_sides = true
    []
    [condenser_surface]
        type = ParsedGenerateSideset
        input = evaporator_surface
        combinatorial_geometry = 'x > ${fparse r_outer - 1e-6} & y > ${fparse L_evap + L_adia}'
        new_sideset_name = condenser_outer
        include_only_external_sides = true
    []
[]

[Variables]
    [T]
    []
[]

[Executioner]
    type = Steady
[]