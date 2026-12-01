
# ============================================================
# ENERGÍA SOLAR Y EÓLICA EN AMAZONAS
# Análisis geoespacial con sf y ggplot2
# ============================================================


# 01. Librerías ----

# install.packages(c(
#   "tidyverse",
#   "sf",
#   "geodata",
#   "nasapower"
# ))

library(tidyverse)
library(sf)
library(geodata)
library(nasapower)


# 02. Obtener los límites geográficos del Perú ----

peru <- gadm(
  country = "PER",
  level = 2,
  path = tempdir()
)

peru <- st_as_sf(peru)

peru <- st_transform(peru, 4326)

names(peru)

View(st_drop_geometry(peru))


# 03. Primer mapa del Perú ----

ggplot(peru) +
  geom_sf()


# 04. Seleccionar el departamento de Amazonas ----

amazonas <- peru |>
  filter(NAME_1 == "Amazonas")

View(st_drop_geometry(amazonas))


# 05. Visualizar Amazonas ----

ggplot(amazonas) +
  geom_sf(
    fill = "gray90",
    color = "gray30"
  ) +
  theme_minimal()


# 06. Diferenciar las provincias ----

ggplot(amazonas) +
  geom_sf(
    aes(fill = NAME_2),
    color = "white"
  ) +
  labs(
    title = "Departamento de Amazonas",
    fill = "Provincia"
  ) +
  theme_minimal()


# 07. Incorporar etiquetas ----

ggplot(amazonas) +
  geom_sf(
    fill = "gray90",
    color = "gray40"
  ) +
  geom_sf_text(
    aes(label = NAME_2),
    size = 3
  ) +
  labs(
    title = "Provincias de Amazonas",
    x = "Longitud",
    y = "Latitud"
  ) +
  theme_minimal()


# 08. Crear una cuadrícula espacial ----

# Proyección UTM zona 18 Sur.
# Permite trabajar con distancias en metros.

amazonas_utm <- st_transform(amazonas, 32718)

cuadricula <- st_make_grid(
  amazonas_utm,
  cellsize = 50000,
  square = TRUE
)

cuadricula <- st_sf(
  id = seq_along(cuadricula),
  geometry = cuadricula
)

ggplot() +
  geom_sf(data = amazonas_utm) +
  geom_sf(
    data = cuadricula,
    fill = NA,
    color = "steelblue"
  ) +
  theme_minimal()


# 09. Recortar la cuadrícula ----

limite <- st_union(amazonas_utm)

cuadricula <- st_intersection(
  cuadricula,
  limite
)

cuadricula$id <- seq_len(nrow(cuadricula))

ggplot() +
  geom_sf(
    data = cuadricula,
    fill = "lightblue",
    color = "white"
  ) +
  geom_sf(
    data = amazonas_utm,
    fill = NA,
    color = "gray30"
  ) +
  theme_minimal()


# 10. Obtener puntos representativos ----

# Se genera un punto dentro de cada celda.

puntos <- st_point_on_surface(cuadricula)

puntos <- st_transform(puntos, 4326)

ggplot() +
  geom_sf(
    data = amazonas,
    fill = "gray90"
  ) +
  geom_sf(
    data = puntos,
    color = "red",
    size = 2
  ) +
  labs(
    title = "Puntos de muestreo climático"
  ) +
  theme_minimal()


# 11. Extraer las coordenadas ----

coordenadas <- st_coordinates(puntos)

df <- tibble(
  id = puntos$id,
  longitud = coordenadas[, 1],
  latitud = coordenadas[, 2]
)

View(df)

head(df)

nrow(df)


# 12. Consultar NASA POWER para un punto ----

# Radiación solar:
# ALLSKY_SFC_SW_DWN (kWh/m²/día)
#
# Velocidad del viento a 50 metros:
# WS50M (m/s)

clima <- get_power(
  community = "RE",
  lonlat = c(
    df$longitud[1],
    df$latitud[1]
  ),
  pars = c(
    "ALLSKY_SFC_SW_DWN",
    "WS50M"
  ),
  temporal_api = "climatology"
)

View(clima)

names(clima)


# 13. Seleccionar los promedios anuales ----

clima_anual <- clima |>
  select(PARAMETER, ANN) |>
  pivot_wider(
    names_from = PARAMETER,
    values_from = ANN
  ) |>
  rename(
    radiacion_solar = ALLSKY_SFC_SW_DWN,
    velocidad_viento = WS50M
  )

View(clima_anual)


# 14. Consultar todos los puntos ----

# Se repite la consulta para cada punto geográfico.
# Este bloque requiere conexión a Internet.

resultados <- list()

for (i in seq_len(nrow(df))) {

  clima <- get_power(
    community = "RE",
    lonlat = c(
      df$longitud[i],
      df$latitud[i]
    ),
    pars = c(
      "ALLSKY_SFC_SW_DWN",
      "WS50M"
    ),
    temporal_api = "climatology"
  )

  resultados[[i]] <- clima |>
    select(PARAMETER, ANN) |>
    pivot_wider(
      names_from = PARAMETER,
      values_from = ANN
    ) |>
    rename(
      radiacion_solar = ALLSKY_SFC_SW_DWN,
      velocidad_viento = WS50M
    ) |>
    mutate(id = df$id[i])

  print(
    paste("Punto procesado:", i, "de", nrow(df))
  )

  Sys.sleep(1)
}

energia <- bind_rows(resultados)

View(energia)


# 15. Integrar coordenadas y datos climáticos ----

df_energia <- df |>
  left_join(
    energia,
    by = "id"
  ) |>
  mutate(
    radiacion_solar = if_else(
      radiacion_solar < 0,
      NA_real_,
      radiacion_solar
    ),
    velocidad_viento = if_else(
      velocidad_viento < 0,
      NA_real_,
      velocidad_viento
    )
  )

View(df_energia)

summary(df_energia)


# 16. Convertir los datos en un objeto sf ----

energia_sf <- st_as_sf(
  df_energia,
  coords = c("longitud", "latitud"),
  crs = 4326,
  remove = FALSE
)

energia_sf

class(energia_sf)


# ============================================================
# PARTE I. ENERGÍA SOLAR
# ============================================================


# 17. Distribución de la radiación solar ----

ggplot(df_energia, aes(x = radiacion_solar)) +
  geom_histogram(
    bins = 10,
    fill = "orange",
    color = "white"
  ) +
  labs(
    title = "Distribución de la radiación solar",
    x = "Radiación solar (kWh/m²/día)",
    y = "Frecuencia"
  ) +
  theme_minimal()


# 18. Mapa de radiación solar ----

ggplot() +
  geom_sf(
    data = amazonas,
    fill = "gray90"
  ) +
  geom_sf(
    data = energia_sf,
    aes(color = radiacion_solar),
    size = 5
  ) +
  scale_color_viridis_c(
    option = "inferno"
  ) +
  labs(
    title = "Recurso solar en Amazonas",
    color = "kWh/m²/día"
  ) +
  theme_minimal()


# 19. Integrar datos con la cuadrícula ----

mapa_energia <- cuadricula |>
  left_join(
    df_energia,
    by = "id"
  ) |>
  st_transform(4326)

View(st_drop_geometry(mapa_energia))


# 20. Mapa coroplético de radiación solar ----

ggplot() +
  geom_sf(
    data = mapa_energia,
    aes(fill = radiacion_solar),
    color = "white"
  ) +
  geom_sf(
    data = amazonas,
    fill = NA,
    color = "gray30",
    linewidth = 0.4
  ) +
  scale_fill_viridis_c(
    option = "inferno"
  ) +
  labs(
    title = "Distribución espacial de la radiación solar",
    subtitle = "Promedio climatológico de NASA POWER",
    fill = "kWh/m²/día",
    x = "Longitud",
    y = "Latitud"
  ) +
  theme_minimal()


# 21. Estimar la energía solar fotovoltaica ----

# Supuestos del ejercicio:
# Sistema fotovoltaico de 5 kWp.
# Performance ratio: 0.80.
#
# E = Potencia instalada x HSP x PR
#
# HSP: horas solares pico equivalentes.

potencia_solar <- 5

PR <- 0.80

mapa_energia <- mapa_energia |>
  mutate(
    energia_solar_diaria =
      potencia_solar * radiacion_solar * PR,

    energia_solar_anual =
      energia_solar_diaria * 365
  )

View(st_drop_geometry(mapa_energia))


# 22. Mapa de producción fotovoltaica ----

ggplot() +
  geom_sf(
    data = mapa_energia,
    aes(fill = energia_solar_anual),
    color = "white"
  ) +
  geom_sf(
    data = amazonas,
    fill = NA,
    color = "gray30"
  ) +
  scale_fill_viridis_c(
    option = "plasma",
    labels = scales::label_number()
  ) +
  labs(
    title = "Producción fotovoltaica anual estimada",
    subtitle = "Sistema de 5 kWp | PR = 0.80",
    fill = "kWh/año"
  ) +
  theme_minimal()


# ============================================================
# PARTE II. ENERGÍA EÓLICA
# ============================================================


# 23. Distribución de la velocidad del viento ----

ggplot(df_energia, aes(x = velocidad_viento)) +
  geom_histogram(
    bins = 10,
    fill = "steelblue",
    color = "white"
  ) +
  labs(
    title = "Distribución de la velocidad del viento",
    subtitle = "Velocidad media a 50 metros de altura",
    x = "Velocidad del viento (m/s)",
    y = "Frecuencia"
  ) +
  theme_minimal()


# 24. Mapa de velocidad del viento ----

ggplot() +
  geom_sf(
    data = amazonas,
    fill = "gray90"
  ) +
  geom_sf(
    data = energia_sf,
    aes(color = velocidad_viento),
    size = 5
  ) +
  scale_color_viridis_c(
    option = "viridis"
  ) +
  labs(
    title = "Recurso eólico en Amazonas",
    color = "Viento (m/s)"
  ) +
  theme_minimal()


# 25. Mapa coroplético del recurso eólico ----

ggplot() +
  geom_sf(
    data = mapa_energia,
    aes(fill = velocidad_viento),
    color = "white"
  ) +
  geom_sf(
    data = amazonas,
    fill = NA,
    color = "gray30"
  ) +
  scale_fill_gradient(
    low = "lightblue",
    high = "darkblue"
  ) +
  labs(
    title = "Distribución espacial del recurso eólico",
    subtitle = "Velocidad media a 50 metros",
    fill = "m/s"
  ) +
  theme_minimal()


# 26. Calcular un indicador de potencia eólica ----

# P/A = 0.5 * rho * v³
#
# rho: densidad del aire (kg/m³)
# v: velocidad del viento (m/s)
#
# Se utiliza una densidad estándar como supuesto didáctico.
# El resultado NO es la potencia eólica media real,
# porque se utiliza la velocidad media anual.

rho <- 1.225

mapa_energia <- mapa_energia |>
  mutate(
    indicador_potencia_eolica =
      0.5 * rho * velocidad_viento^3
  )

View(st_drop_geometry(mapa_energia))


# 27. Mapa del indicador de potencia eólica ----

ggplot() +
  geom_sf(
    data = mapa_energia,
    aes(fill = indicador_potencia_eolica),
    color = "white"
  ) +
  geom_sf(
    data = amazonas,
    fill = NA,
    color = "gray30"
  ) +
  scale_fill_viridis_c(
    option = "viridis"
  ) +
  labs(
    title = "Indicador espacial de potencia eólica",
    subtitle = "Estimación a partir de la velocidad media",
    fill = "W/m²"
  ) +
  theme_minimal()


# ============================================================
# PARTE III. COMPARACIÓN SOLAR Y EÓLICA
# ============================================================


# 28. Relacionar radiación solar y viento ----

ggplot(
  df_energia,
  aes(
    x = radiacion_solar,
    y = velocidad_viento
  )
) +
  geom_point(
    color = "steelblue",
    size = 3
  ) +
  geom_smooth(
    method = "lm",
    formula = y ~ x,
    se = FALSE
  ) +
  labs(
    title = "Relación entre los recursos solar y eólico",
    x = "Radiación solar (kWh/m²/día)",
    y = "Velocidad del viento (m/s)"
  ) +
  theme_minimal()


# 29. Correlación espacial entre ambos recursos ----

cor(
  df_energia$radiacion_solar,
  df_energia$velocidad_viento,
  use = "complete.obs",
  method = "spearman"
)


# 30. Clasificar el recurso solar ----

mediana_solar <- median(
  mapa_energia$radiacion_solar,
  na.rm = TRUE
)

mapa_energia <- mapa_energia |>
  mutate(
    categoria_solar = case_when(
      radiacion_solar >= mediana_solar ~ "Alto",
      radiacion_solar < mediana_solar ~ "Bajo",
      TRUE ~ NA_character_
    )
  )


# 31. Clasificar el recurso eólico ----

mediana_eolica <- median(
  mapa_energia$velocidad_viento,
  na.rm = TRUE
)

mapa_energia <- mapa_energia |>
  mutate(
    categoria_eolica = case_when(
      velocidad_viento >= mediana_eolica ~ "Alto",
      velocidad_viento < mediana_eolica ~ "Bajo",
      TRUE ~ NA_character_
    )
  )


# 32. Identificar zonas con recursos combinados ----

mapa_energia <- mapa_energia |>
  mutate(
    potencial = case_when(

      categoria_solar == "Alto" &
      categoria_eolica == "Alto" ~ "Solar y eólico altos",

      categoria_solar == "Alto" &
      categoria_eolica == "Bajo" ~ "Predominio solar",

      categoria_solar == "Bajo" &
      categoria_eolica == "Alto" ~ "Predominio eólico",

      categoria_solar == "Bajo" &
      categoria_eolica == "Bajo" ~ "Ambos recursos bajos",

      TRUE ~ "Sin datos"
    )
  )

View(st_drop_geometry(mapa_energia))


# 33. Mapa combinado ----

ggplot() +
  geom_sf(
    data = mapa_energia,
    aes(fill = potencial),
    color = "white"
  ) +
  geom_sf(
    data = amazonas,
    fill = NA,
    color = "gray30"
  ) +
  scale_fill_manual(
    values = c(
      "Solar y eólico altos" = "#2E7D32",
      "Predominio solar" = "#F9A825",
      "Predominio eólico" = "#1565C0",
      "Ambos recursos bajos" = "#BDBDBD",
      "Sin datos" = "#EEEEEE"
    )
  ) +
  labs(
    title = "Recursos solar y eólico en Amazonas",
    subtitle = "Clasificación relativa mediante medianas",
    fill = "Recurso energético"
  ) +
  theme_minimal() +
  theme(
    legend.position = "bottom"
  )


# 34. Normalizar ambos recursos ----

# Se transforman los valores a una escala de 0 a 1.

mapa_energia <- mapa_energia |>
  mutate(
    solar_normalizado =
      scales::rescale(radiacion_solar),

    eolico_normalizado =
      scales::rescale(velocidad_viento)
  )


# 35. Crear un índice energético combinado ----

# Se asigna la misma importancia a ambos recursos.

mapa_energia <- mapa_energia |>
  mutate(
    indice_energetico =
      0.50 * solar_normalizado +
      0.50 * eolico_normalizado
  )


# 36. Mapa del índice energético ----

ggplot() +
  geom_sf(
    data = mapa_energia,
    aes(fill = indice_energetico),
    color = "white"
  ) +
  geom_sf(
    data = amazonas,
    fill = NA,
    color = "gray30"
  ) +
  geom_sf_text(
    data = amazonas,
    aes(label = NAME_2),
    size = 3
  ) +
  scale_fill_viridis_c(
    option = "viridis",
    limits = c(0, 1)
  ) +
  labs(
    title = "Índice combinado de recursos renovables",
    subtitle = "50% recurso solar y 50% recurso eólico",
    fill = "Índice energético",
    caption = "Fuente: NASA POWER | Límites: GADM"
  ) +
  theme_minimal()


# 37. Comparación de mapas mediante facetas ----

comparacion <- mapa_energia |>
  select(
    id,
    solar_normalizado,
    eolico_normalizado,
    indice_energetico
  ) |>
  pivot_longer(
    cols = c(
      solar_normalizado,
      eolico_normalizado,
      indice_energetico
    ),
    names_to = "recurso",
    values_to = "valor"
  ) |>
  mutate(
    recurso = recode(
      recurso,
      solar_normalizado = "Recurso solar",
      eolico_normalizado = "Recurso eólico",
      indice_energetico = "Índice combinado"
    )
  )

ggplot() +
  geom_sf(
    data = comparacion,
    aes(fill = valor),
    color = "white"
  ) +
  geom_sf(
    data = amazonas,
    fill = NA,
    color = "gray40",
    linewidth = 0.3
  ) +
  facet_wrap(~ recurso) +
  scale_fill_viridis_c(
    limits = c(0, 1)
  ) +
  labs(
    title = "Comparación espacial de recursos renovables",
    subtitle = "Departamento de Amazonas",
    fill = "Índice",
    caption = "Fuente: NASA POWER"
  ) +
  theme_minimal() +
  theme(
    legend.position = "bottom",
    axis.text = element_blank(),
    axis.ticks = element_blank()
  )


# 38. Identificar las cinco celdas mejor clasificadas ----

mejores_zonas <- mapa_energia |>
  st_drop_geometry() |>
  arrange(desc(indice_energetico)) |>
  select(
    id,
    longitud,
    latitud,
    radiacion_solar,
    velocidad_viento,
    energia_solar_anual,
    indice_energetico
  ) |>
  slice_head(n = 5)

View(mejores_zonas)


# 39. Visualizar las zonas seleccionadas ----

zonas_sf <- st_as_sf(
  mejores_zonas,
  coords = c("longitud", "latitud"),
  crs = 4326
)

ggplot() +
  geom_sf(
    data = mapa_energia,
    aes(fill = indice_energetico),
    color = "white"
  ) +
  geom_sf(
    data = amazonas,
    fill = NA,
    color = "gray40"
  ) +
  geom_sf(
    data = zonas_sf,
    color = "red",
    size = 4
  ) +
  geom_sf_text(
    data = zonas_sf,
    aes(label = id),
    nudge_y = 0.07,
    size = 3
  ) +
  scale_fill_viridis_c(
    limits = c(0, 1)
  ) +
  labs(
    title = "Zonas prioritarias para evaluación energética",
    subtitle = "Cinco puntos con mayor índice combinado",
    fill = "Índice energético"
  ) +
  theme_minimal()
