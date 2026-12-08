import pandas as pd
import pypsa

def construir_red_peru(factor_solar, demanda,
                       potencia_pv=5.0, capacidad_bat=10.0,
                       soc_inicial=4.0, factor_clima=1.0):
    n = pypsa.Network()
    n.set_snapshots(pd.date_range("2026-06-01", periods=24, freq="h"))
    n.add("Bus", "Peru_Nodo")

    # Demanda horaria (entrada)
    n.add("Load", "demanda", bus="Peru_Nodo", p_set=demanda)

    # Generación solar variable (entrada * parámetro)
    perfil_sol = [f * factor_clima for f in factor_solar]
    n.add("Generator", "solar", bus="Peru_Nodo",
          p_nom=potencia_pv, p_max_pu=perfil_sol,
          marginal_cost=0.0)

    # Generador ficticio para contabilizar déficit (ENS)
    n.add("Generator", "deficit", bus="Peru_Nodo",
          p_nom=max(demanda) * 2, marginal_cost=1000.0)
    return n