# Julia as co-simulation master: runs the Modelica-generated FMU for both controllers
using FMIImport, JSON

const fmu = loadFMU(joinpath(@__DIR__, "CzechChristmasEve.fmu"))
const OUT = ["Tr", "Ts", "Tv", "ms", "waterPepa", "waterFlow", "Eel", "lostEt",
             "stress", "tRoomOK", "tWineOK"]
const OUTI = ["refills", "flushes"]

function simulate(useAgent::Bool; Tout = -3.0, dt = 30.0, t0 = 8*3600.0, tend = 24*3600.0)
    c = fmi2Instantiate!(fmu; type = fmi2TypeCoSimulation)
    fmi2SetupExperiment(c, t0, tend)
    fmi2EnterInitializationMode(c)
    fmi2SetBoolean(c, ["useAgent"], [useAgent])
    fmi2SetReal(c, ["Tout"], [Tout])
    fmi2ExitInitializationMode(c)
    res = Dict(k => Float64[] for k in ["t"; OUT; OUTI])
    t = t0
    while true
        push!(res["t"], t / 3600)
        for (k, v) in zip(OUT, fmi2GetReal(c, OUT)); push!(res[k], v); end
        for (k, v) in zip(OUTI, fmi2GetInteger(c, OUTI)); push!(res[k], v); end
        t >= tend - 1e-6 && break
        fmi2DoStep(c, dt; currentCommunicationPoint = t)
        t += dt
    end
    fmi2Terminate(c); fmi2FreeInstance!(c)
    res
end

kpi(r) = Dict(
    "room"    => 100 * r["tRoomOK"][end] / (7 * 3600),
    "svarak"  => 100 * r["tWineOK"][end] / (8.5 * 3600),
    "panaky"  => r["lostEt"][end] / 12.6,           # 1 shot = 40 ml of 40 % = 12.6 g ethanol
    "tvmax"   => maximum(r["Tv"]),
    "stres"   => r["stress"][end],
    "water"   => r["waterPepa"][end] + r["waterFlow"][end],
    "kwh"     => r["Eel"][end] / 3.6e6,
    "trmin"   => minimum(r["Tr"][r["t"] .>= 17]),
    "trmax"   => maximum(r["Tr"][r["t"] .>= 17]),
    "refills" => r["refills"][end])

# events detected from the FMU outputs (refills and Pepa's tub flushes)
function events(r)
    ev = Any[]
    for i in 2:length(r["t"])
        r["refills"][i] > r["refills"][i-1] && push!(ev, [r["t"][i], "refill"])
        r["flushes"][i] > r["flushes"][i-1] && push!(ev, [r["t"][i], "flush"])
    end
    ev
end

pepa, agent = simulate(false), simulate(true)
round1(x) = round(x; digits = 2)
pack(r) = Dict("Tr" => round1.(r["Tr"]), "Ts" => [t >= 15 ? round1(v) : nothing for (t, v) in zip(r["t"], r["Ts"])],
               "Tv" => round1.(r["Tv"]), "k" => kpi(r), "ev" => events(r))

# Julia does what FMUs are for: a parameter sweep. How does grandma do in a colder or milder Christmas?
sweep = [(T, kpi(simulate(false; Tout = T))["room"], kpi(simulate(true; Tout = T))["room"]) for T in -15.0:2.5:10.0]

data = Dict("t" => round.(pepa["t"]; digits = 4), "pepa" => pack(pepa), "agent" => pack(agent),
            "sweep" => [Dict("Tout" => s[1], "pepa" => round1(s[2]), "agent" => round1(s[3])) for s in sweep])
open(joinpath(@__DIR__, "results.json"), "w") do io; JSON.print(io, data); end

for (n, r) in [("Pepa", pepa), ("Agent", agent)]
    println(n, ": ", Dict(k => round1(v) for (k, v) in kpi(r)))
end
println("sweep: ", sweep)
