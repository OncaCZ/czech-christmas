within ;
package CzechChristmas "Digital twin of Czech Christmas Eve (Štědrý den): living room, mulled wine pot, bathtub with the carp"

  function guests "Number of people in the flat"
    input Real h "time of day [h]";
    output Real n;
  algorithm
    n := if h < 14 then 3 elseif h < 17 then 4 else 10;
  end guests;

  function internalGains "People, frying, candles [W]"
    input Real h;
    output Real Q;
  algorithm
    Q := 100*guests(h) + (if h >= 16.5 and h < 17.5 then 1500 else 0) + (if h >= 17 then 300 else 0);
  end internalGains;

  function roomUA "Envelope UA incl. Ježíšek's open window 17:00-17:15 [W/K]"
    input Real h;
    output Real UA;
  algorithm
    UA := 120 + (if h >= 17 and h < 17.25 then 450 else 0);
  end roomUA;

  function heatDemandPreview "Agent's 20-min preview of the room heat demand [W]"
    input Real t "[s]";
    input Real Tset;
    input Real Tout;
    output Real Q;
  protected
    Real hh;
  algorithm
    Q := 0;
    for k in 0:4 loop
      hh := (t + 300*k)/3600;
      Q := Q + roomUA(hh)*(Tset - Tout) - internalGains(hh);
    end for;
    Q := Q/5;
  end heatDemandPreview;

  model ChristmasEve "24 Dec, 08:00-24:00. useAgent=false: uncle Pepa, true: agentic MPC"
    parameter Boolean useAgent = true "true = agentic MPC, false = uncle Pepa";
    parameter Real Tout = -3 "outdoor [degC]";
    parameter Real COP = 3.0 "heat pump COP";
    parameter Real Croom = 6e6 "flat thermal capacity [J/K]";
    parameter Real cpWine = 3900;
    parameter Real UApot = 4;
    parameter Real mTub = 120 "bathtub water [kg]";
    parameter Real Tin = 9 "tap water [degC]";
    parameter Real kEvap = 1.2e-5 "ethanol boil-off coefficient";
    parameter Real tStart = 8*3600;

    // states
    Real Tr(start = 20, fixed = true) "living room [degC]";
    Real Ts(start = 8, fixed = true) "mulled wine [degC]";
    Real ms(start = 3, fixed = true) "wine in pot [kg]";
    Real et(start = 3000*0.12*0.789*0.95, fixed = true) "ethanol in pot [g]";
    Real Tv(start = 10, fixed = true) "bathtub with carp [degC]";
    Real Ir(start = 0, fixed = true) "agent room integrator";
    Real Is(start = 0, fixed = true) "agent pot integrator";
    // KPIs
    Real Eel(start = 0, fixed = true) "electricity [J]";
    Real lostEt(start = 0, fixed = true) "boiled-off ethanol [g]";
    Real stress(start = 0, fixed = true) "carp stress [K.h]";
    Real waterFlow(start = 0, fixed = true) "agent cooling water [kg]";
    Real tRoomOK(start = 0, fixed = true) "s in grandma comfort after 17:00";
    Real tWineOK(start = 0, fixed = true) "s in 65-75 degC after 15:30";
    Real waterPepa "Pepa flush water [kg]";
    discrete Integer flushes(start = 0, fixed = true);
    discrete Real heatPepa(start = 0, fixed = true);
    discrete Real platePepa(start = 0, fixed = true);
    discrete Real lastR(start = -1e9, fixed = true);
    discrete Real lastS(start = -1e9, fixed = true);
    discrete Integer refills(start = 0, fixed = true);

    Real h = time/3600 "time of day [h]";
    Boolean wineOn = h >= 15;
    Boolean shower = h >= 15 and h < 15 + 20/60;
    Real Ta = if shower then 32 else 21 "bathroom air";
    Real UAv = if shower then 60 else 25;
    Real heat "heat pump heat to room [W]";
    Real plate "hot plate [W]";
    Real mCold "agent cold water into tub [kg/s]";
    Real evap "ethanol boil-off [g/s]";
    Real TsetR = if h >= 16.75 and h < 17 then 22.6 else 22;
    Real eR = TsetR - Tr;
    Real eS = 70 - Ts;
    Real TsetV = if h >= 14.5 and h < 15.5 then 11.5 else 13.2;
  equation
    // ---------- agentic MPC (preview feed-forward + PI) ----------
    der(Ir) = if (Ir > 3e6 and eR > 0) or (Ir < -3e6 and eR < 0) then 0 else eR;
    der(Is) = if not wineOn or (Is > 2e5 and eS > 0) or (Is < -2e5 and eS < 0) then 0 else eS;
    heat = if useAgent then max(0, min(6000, heatDemandPreview(time, 22, Tout) + 4000*eR + 0.4*Ir)) else heatPepa;
    plate = if not wineOn then 0 elseif useAgent then max(0, min(1500, UApot*(70 - Tr) + ms*cpWine*eS/240 + 0.02*Is)) else platePepa;
    mCold = if useAgent then max(0, min(0.13, UAv*(Ta - TsetV)/(4186*(TsetV - Tin)) + 0.05*(Tv - TsetV))) else 0;

    // ---------- physics ----------
    Croom*der(Tr) = heat + internalGains(h) + (if wineOn then UApot*(Ts - Tr) else 0) - roomUA(h)*(Tr - Tout);
    evap = if wineOn and et > 0 then kEvap*max(0, Ts - 70)^2*(et/(ms*1000))/0.095 else 0;
    der(et) = -evap - (if wineOn and h >= 16 then guests(h)*0.15/3600*et/ms else 0);
    der(lostEt) = evap;
    der(Ts) = if not wineOn or (Ts >= 98 and plate > UApot*(Ts - Tr)) then 0 else (plate - UApot*(Ts - Tr))/(ms*cpWine);
    der(ms) = if wineOn and h >= 16 then -guests(h)*0.15/3600 else 0;
    mTub*4186*der(Tv) = UAv*(Ta - Tv) + mCold*4186*(Tin - Tv);

    // ---------- KPIs ----------
    der(Eel) = heat/COP + plate;
    der(stress) = max(0, Tv - 14)/3600;
    der(waterFlow) = mCold;
    der(tRoomOK) = if h >= 17 and Tr >= 21.5 and Tr <= 22.5 then 1 else 0;
    der(tWineOK) = if h >= 15.5 and Ts >= 65 and Ts <= 75 then 1 else 0;

  algorithm
    // ---------- uncle Pepa: thermostat, fasting all day for the golden piglet ----------
    when sample(tStart, 300) then
      // living room: checks every 60 min while fasting, 30 min after dinner, asleep 20:00-21:30
      if not (h >= 20 and h < 21.5) and time - lastR >= (if h < 17 then 3600 else 1800) - 1 then
        lastR := time;
        heatPepa := if Tr < 21 then 6000 elseif Tr > 23 then 0 else pre(heatPepa);
      end if;
      // mulled wine: max until it bubbles, then off
      if wineOn and time - lastS >= (if h < 17 then 2700 else 1200) - 1 then
        lastS := time;
        platePepa := if Ts > 85 then 0 elseif Ts < 60 then 1500 else pre(platePepa);
      end if;
    end when;
    when sample(tStart, 7200) then
      if not useAgent and not (h >= 17 and h < 19.5) and Tv > 14 then
        flushes := pre(flushes) + 1;
      end if;
    end when;

  equation
    // Pepa flushes 50 l of the tub with 9 degC tap water
    when change(flushes) then
      reinit(Tv, (70*Tv + 50*Tin)/120);
    end when;
    waterPepa = 50*flushes;
    // ---------- refill when the pot runs dry ----------
    when ms < 1 then
      reinit(Ts, (ms*Ts + 2*8)/(ms + 2));
      reinit(et, et + 2000*0.12*0.789);
      reinit(ms, ms + 2);
      reinit(Is, 0);
      refills = pre(refills) + 1;
    end when;
    annotation(experiment(StartTime = 28800, StopTime = 86400, Interval = 30));
  end ChristmasEve;

end CzechChristmas;
