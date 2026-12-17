# 🎄 A digital twin of Czech Christmas Eve

**▶ Interactive page: https://oncacz.github.io/czech-christmas/**

A Christmas card from an engineer: a 1D thermal model of the Czech Christmas Eve, written in **Modelica**, exported as an **FMU** and simulated from **Julia**, with an AI agent in the loop.

The requirement was simple:

> *The carp must survive, the mulled wine must not boil off, and grandma must not get cold.*

Two controllers compete for one evening (24 December, 08:00 to midnight):

- 🧔 **Uncle Pepa**: a bang-bang thermostat. He fasts all day to see the golden piglet, so his control loop only samples every 60 minutes, and he falls asleep at 20:00.
- 🤖 **Agentic MPC**: feed-forward with a 20-minute preview of known disturbances, plus PI control. It knows when Ježíšek will open the window.

## Czech Christmas in one minute

In Czechia, presents don't come from Santa on the 25th.

| Tradition | What it is | In the model |
|---|---|---|
| **Štědrý den** (*SHTYED-ree den*) | 24 December, the main day of Czech Christmas | Simulation horizon 08:00–24:00 |
| **Ježíšek** (*YEH-zhee-shek*) | "Little Jesus" brings the presents after dinner. A bell rings, the children run to the tree, and he leaves through the window | Window open 17:00–17:15, +450 W/K |
| **Kapr** (carp) | Bought alive a few days before, kept in the bathtub, fried for dinner with potato salad. Some families release one back into the river | 120 l bathtub, carp comfortable up to 14 °C |
| **Zlaté prasátko** (golden piglet) | Fast all day and you'll see a golden piglet on the wall in the evening | Uncle Pepa's slow control loop |
| **Cukroví** | A dozen kinds of small Christmas cookies baked weeks ahead | Agent forecast: vanilla crescents run out at 21:37 |
| **Svařák** | Mulled wine | 3 l pot, 65–75 °C, ethanol boils off above 70 °C |
| **Šupina** | A carp scale under the plate, then in the wallet, for money all year | Not modelled. Financial KPIs out of scope |

## The pipeline

```
CzechChristmas.mo  ──omc──▶  CzechChristmasEve.fmu  ──FMIImport.jl──▶  results.json  ──▶  index.html
   (Modelica)              (FMI 2.0 co-simulation,        (Julia: 2 scenarios        (interactive
                            CVODE inside)                  + temperature sweep)       Christmas card)
```

| File | What it is |
|---|---|
| `index.html` | The interactive page, self-contained. It replays the results computed by the FMU |
| `CzechChristmas.mo` | Modelica package: living room, mulled wine pot, bathtub with the carp, both controllers (`useAgent` parameter). 33 equations, events for refills and tub flushes |
| `build.mos` | OpenModelica script that compiles the model into the FMU |
| `CzechChristmasEve.fmu` | FMI 2.0 co-simulation FMU, built with OpenModelica 1.27 for **Linux x86_64** |
| `run_fmu.jl` | Julia co-simulation master: runs both controllers, sweeps the outdoor temperature from −15 to +10 °C, writes `results.json` |

## Run it yourself

**1. Build the FMU** (OpenModelica, any OS):

```bash
omc build.mos
```

**2. Simulate it from Julia:**

```julia
using Pkg; Pkg.add(["FMIImport", "JSON"])
include("run_fmu.jl")
```

The included FMU only contains a Linux binary. On Windows or macOS, rebuild it with `omc build.mos` first.

You can also open `CzechChristmas.mo` in any Modelica tool (OpenModelica, Dymola, Modelon Impact) and simulate `CzechChristmas.ChristmasEve` directly.

## Results

| Metric | Uncle Pepa | Agentic MPC |
|---|---:|---:|
| Grandma happy (17–24 h) | 33 % | **99 %** |
| Mulled wine at 65–75 °C | 15 % | **95 %** |
| Alcohol boiled off | 8.9 shots | **0.1 shots** |
| Max. bathtub temperature | 17.4 °C | **13.2 °C** |
| Electricity | 18.4 kWh | **15.3 kWh** |
| Water for cooling the carp | **300 l** | 726 l |

The agent saved the carp, the wine and grandma, at a cost of about €4 of tap water.

## Disclaimer

Lumped-parameter physics, 30 s communication step, deliberately simplified. The joke is fully validated. No carp was harmed during the simulation.

---

**Veselé Vánoce a PF 2027!** (*VEH-seh-leh VAH-no-tseh*: Merry Christmas and a happy new year)

Ondřej Pavlica · Agentic 1D Thermal Management Modeling
