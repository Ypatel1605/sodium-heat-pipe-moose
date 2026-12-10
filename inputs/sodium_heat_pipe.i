# Geometry
r_vapor = 7.0e-3 #vapor core radius
t_wick = 1.0e-3	#Wick Tickness
t_wall = 1.0e-3 #Wall thickness
r_outer = ${fparse r_vapor + t_wick + t_wall}
L_evap = 0.30
L_adia = 0.20
L_cond = 0.50

# Operating Conditions
Q_design = 1500 #Evaporator power [W]
T_sink = 900     # Condeser coolant temperature [K]
h_cond = 1000   # Condenser Heat transfer coefficient [W/(m^2 K)]
q_evap = ${fparse Q_design / (2 * pi * r_outer * L_evap)}   # [W/m^2]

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
        initial_condition = 900 # Starting guess
    []
[]

[Kernels]
    [conduction]                # -div(k grad T) = 0
        type = ADHeatConduction
        variable = T
    []
[]

[BCs]
    [heat_in]
        type = ADNeumannBC      # fixed heat flux into the domain
        variable = T
        boundary = evaporator_outer
        value = ${q_evap}
    []
    [heat_out]
        type = ADConvectiveHeatFluxBC      # q'' = h (T - T_sink)
        variable = T
        boundary = condenser_outer
        heat_transfer_coefficient = ${h_cond}
        T_infinity = ${T_sink}
    []
[]

[Materials]
    [wall]
        type = ADGenericConstantMaterial
        block = wall
        prop_names = 'thermal_conductivity'
        prop_values = '24'
    []
    [wick]
        type = ADGenericConstantMaterial
        block = wick
        prop_names = 'thermal_conductivity'
        prop_values = '44.6'
    []
    [vapor]                       # placeholder; becomes temperature-dependent in step 5
        type = ADGenericConstantMaterial
        block = vapour_core
        prop_names = 'thermal_conductivity'
        prop_values = '1e6'
    []
[]

[Postprocessors]
    [T_evap_wall]
        type = SideAverageValue
        variable = T
        boundary = evaporator_outer
    []
    [T_cond_wall]
        type = SideAverageValue
        variable = T
        boundary = condenser_outer
    []
[]

[Executioner]
    type = Steady
    solve_type = NEWTON
    petsc_options_iname = '-pc_type'
    petsc_options_value = 'lu'
    nl_abs_tol = 1e-5
[]

[Outputs]
    exodus = true
[]