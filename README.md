# Modelling a Sodium Heat Pipe in MOOSE

A heat pipe is a sealed, passive thermal device that moves heat from one end (the evaporator) to the other (the condenser) by evaporating and condensing a working fluid. This repository models a 1 m sodium heat pipe of the type used in heat-pipe-cooled micro- and space reactors, using the open-source [MOOSE](https://mooseframework.inl.gov) framework and its `heat_transfer` module.

![Heat pipe timelapse](results/heat_pipe_timelapse.gif)

*20 s transient after a 1.5 kW power ramp. 3D cut-away, radius stretched 15x for visibility. Evaporator at the bottom.*

## Model

- **Geometry:** 2D axisymmetric (r-z). Vapor core 0-7 mm, sodium-saturated screen wick 7-8 mm, SS316 wall 8-9 mm. Evaporator 0.3 m, adiabatic section 0.2 m, condenser 0.5 m. 3,200 elements.
- **Physics:** transient heat conduction, rho c_p dT/dt = div(k grad T), in all three regions.
- **Vapor core:** represented by an effective thermal conductivity from laminar vapor flow plus Clausius-Clapeyron,
  k_eff = r_v^2 rho_v^2 h_fg^2 / (8 mu_v T), with temperature-dependent sodium properties (Fink & Leibowitz, ANL/RE-95/2). About 1.6x10^6 W/m-K at 900 K.
- **Wall:** SS316 with k(T) = 9.248 + 0.01571 T.
- **Boundary conditions:** evaporator heat flux ramped 0 to 1.5 kW over 1 s; condenser convection, h = 1000 W/m^2-K to a 900 K sink; all other surfaces insulated.
- **Initial condition:** 900 K throughout.
- **Solver:** backward Euler, dt = 0.1 s, Newton with an automatic-differentiation Jacobian and a direct LU solve.

## Results

| | t = 10 s | t = 20 s |
|---|---|---|
| Evaporator wall | 937.1 K | 951.9 K |
| Condenser wall | 927.8 K | 941.9 K |
| Vapor core spread (max - min) | 1.35 K | 1.09 K |

The vapor core stays within about 1 K along its full 1 m length, the characteristic near-isothermal behaviour of a heat pipe. Almost all of the temperature drop sits across the 1 mm wall and wick.

## Verification

- **Steady state, energy balance:** all 1.5 kW must leave by convection at the condenser, so T_cond = T_sink + Q/(hA) = 953.05 K. MOOSE matches to 10^-9 K.
- **Steady state, thermal-resistance network:** wall + wick + vapor + wick + wall resistances give T_evap = 967.66 K, against 967.62 K from MOOSE (with k_vapor = 10^6 W/m-K).
- **Transient time constant:** heat capacity C = 332 J/K and condenser conductance hA = 28.3 W/K give tau = 11.7 s. The condenser wall reaches about 79 % of its steady-state rise by 20 s, consistent with that estimate.

## Running it

Requires MOOSE with the `heat_transfer` module ([conda install](https://mooseframework.inl.gov/getting_started/installation/moose_conda_binary.html)) and, for the timelapse, ParaView with `ffmpeg`.

```bash
conda activate moose
moose-opt -i inputs/sodium_heat_pipe.i          # writes inputs/sodium_heat_pipe_out.e and .csv

conda activate paraview
pvpython --force-offscreen-rendering scripts/make_timelapse.py --save   # frames + GIF
```

## Limitations

This is an effective-conductivity model. Vapor flow, liquid return and capillary pumping are not resolved, so the capillary, entrainment and boiling limits are not predicted, and start-up from frozen sodium is out of scope. INL's NCRC-licensed code Sockeye resolves these with 1D vapor-flow and two-phase models.

## Repository layout

```
inputs/sodium_heat_pipe.i     MOOSE input file
scripts/make_timelapse.py     ParaView (pvpython) script: 3D cut-away view and GIF
results/                      timelapse GIF
```

Yug Patel, Ph.D. student in Nuclear Engineering, Texas A&M University
