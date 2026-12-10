# Geometry
r_vapor = 7.0e-3    #vapor core radius
t_wick = 1.0e-3	    #Wick Tickness
t_wall = 1.0e-3     #Wall thickness
r_outer = ${fparse r_vapor + t_wick + t_wall}
L_evap = 0.30
L_adia = 0.20
L_cond = 0.50

# Operating Conditions
Q_design = 1500     #Evaporator power [W]
T_sink = 900        # Condeser coolant temperature [K]
h_cond = 1000       # Condenser Heat transfer coefficient [W/(m^2 K)]
t_ramp = 1.0    # time to ramp ower to 0 to Q_design [s]
T_init = 900    # inital temperature [K]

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
        initial_condition = ${T_init} # Starting guess
    []
[]

[Kernels]
    [conduction]    # -div(k grad T) = 0
        type = ADHeatConduction
        variable = T
    []
    [storage]       # rho * cp * dT/dt
        type = ADHeatConductionTimeDerivative
        variable = T
    []
[]

[Functions]
    [power]     # Q(t): linear ramp, then constant [W]                     
        type = ParsedFunction
        expression = 'Q * min(t/tr,1)'
        symbol_names = 'Q tr'
        symbol_values = '${Q_design} ${t_ramp}'
    []
    [evaporator_heat_flux]     # q''(t) = Q(t) / A_evap [W/m^2]
        type = ParsedFunction
        expression = 'P / (2 * pi * r_outer * L_evap)'
        symbol_names = 'P r_outer L_evap'
        symbol_values = 'power ${r_outer} ${L_evap}'
    []
[]

[BCs]
    [heat_in]
        type = ADFunctionNeumannBC      # fixed heat flux into the domain
        variable = T
        function = evaporator_heat_flux
        boundary = evaporator_outer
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
    [wall_k]
        type = ADParsedMaterial
        block = wall
        property_name = thermal_conductivity
        coupled_variables = T
        expression = '9.248 + 0.01571 * T'
    []
    [wall_rho_cp]
        type = ADGenericConstantMaterial
        block = wall
        prop_names  = 'density specific_heat'
        prop_values = '7900 560'
    []
    [wick]
        type = ADGenericConstantMaterial
        block = wick
        prop_names  = 'thermal_conductivity density specific_heat'
        prop_values = '44.6 2929 696'
    []
    [vapor_k]
        type = ADParsedMaterial
        block = vapour_core
        property_name = thermal_conductivity
        coupled_variables = T
        constant_names = 'rv M Ru Tc'
        constant_expressions = '${r_vapor} 0.02299 8.314462 2503.7'
        expression = 'Tv   := min(max(T, 700), 1300);
                      Psat := 1e6 * exp(11.9463 - 12633.73 / Tv - 0.4672 * log(Tv));
                      rhov := Psat * M / (Ru * Tv);
                      th   := 1 - Tv / Tc;
                      hfg  := 1e3 * (393.37 * th + 4398.6 * th^0.29302);
                      mu   := 6.083e-9 * Tv + 1.2606e-5;
                      rv^2 * rhov^2 * hfg^2 / (8 * mu * Tv)'
    []
    [vapor_rho_cp]
        type = ADGenericConstantMaterial
        block = vapour_core
        prop_names  = 'density specific_heat'
        prop_values = '0.02 904'
    []
[]

[Postprocessors]
    [Q_in]
        type = FunctionValuePostprocessor
        function = power
    []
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
    [T_vapor_max]
        type = ElementExtremeValue
        variable = T
        block = vapour_core
        value_type = max
    []
    [T_vapor_min]
        type = ElementExtremeValue
        variable = T
        block = vapour_core
        value_type = min
    []
[]

[Executioner]
    type = Transient
    end_time = 20.0
    dt = 0.1
    solve_type = NEWTON
    petsc_options_iname = '-pc_type'
    petsc_options_value = 'lu'
    nl_rel_tol = 1e-8
    nl_abs_tol = 1e-5
    line_search = none
[]

[Outputs]
    exodus = true
    csv = true
[]