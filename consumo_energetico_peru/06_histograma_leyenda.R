
# ============================================================
# POTENCIAL SOLAR DEL PERÚ
# Fuente: WorldClim 2.1
# ============================================================


# 01. Librerías ----

# install.packages(c(
#   "tidyverse", "sf", "geodata", "terra"
# ))

library(tidyverse)
library(sf)
library(geodata)
library(terra)


# 02. Descargar los límites departamentales ----

peru <- gadm(
  country = "PER",
  level = 1,
  path = tempdir()
) |>
  st_as_sf()

ggplot(peru) +
  geom_sf(
    fill = "gray90",
    color = "white"
  ) +
  theme_minimal()


# 03. Descargar datos de radiación solar ----

# srad: solar radiation
# Unidad original: kJ/m²/día
# Contiene 12 capas, una por cada mes.

radiacion <- worldclim_country(
  country = "PER",
  var = "srad",
  path = tempdir()
)

radiacion

names(radiacion)


# 04. Calcular la radiación media anual diaria ----

# Número de días de cada mes.

dias <- c(
  31, 28, 31, 30, 31, 30,
  31, 31, 30, 31, 30, 31
)

# Promedio ponderado por los días de cada mes.

radiacion_anual <- sum(radiacion * dias) / sum(dias)

# Convertir kJ/m²/día a kWh/m²/día.

radiacion_anual <- radiacion_anual / 3600

names(radiacion_anual) <- "radiacion_solar"


# 05. Recortar los datos al territorio peruano ----

radiacion_peru <- mask(
  radiacion_anual,
  vect(peru)
)

# Reducir la resolución para facilitar
# la visualización en RStudio.

radiacion_peru <- aggregate(
  radiacion_peru,
  fact = 5,
  fun = mean,
  na.rm = TRUE
)

radiacion_peru <- mask(
  radiacion_peru,
  vect(peru)
)


# 06. Convertir el ráster en un data frame ----

solar <- as.data.frame(
  radiacion_peru,
  xy = TRUE,
  na.rm = TRUE
)

View(solar)

head(solar)


# 07. Mapa de radiación solar del Perú ----

ggplot() +
  geom_raster(
    data = solar,
    aes(
      x = x,
      y = y,
      fill = radiacion_solar
    )
  ) +
  geom_sf(
    data = peru,
    fill = NA,
    color = "gray40",
    linewidth = 0.3
  ) +
  scale_fill_viridis_c(
    option = "inferno"
  ) +
  labs(
    title = "Recurso solar del Perú",
    subtitle = "Promedio climatológico 1970-2000",
    fill = "kWh/m²/día",
    x = "Longitud",
    y = "Latitud",
    caption = "Fuente: WorldClim 2.1"
  ) +
  theme_minimal()


# 08. Clasificar el recurso solar ----

# Intervalos didácticos de radiación solar.

solar <- solar |>
  mutate(
    potencial = cut(
      radiacion_solar,
      breaks = c(0, 3, 4, 5, 6, Inf),
      labels = c(
        "Muy bajo",
        "Bajo",
        "Moderado",
        "Alto",
        "Muy alto"
      ),
      include.lowest = TRUE
    )
  )


# 09. Mapa de potencial solar ----

ggplot() +
  geom_raster(
    data = solar,
    aes(
      x = x,
      y = y,
      fill = potencial
    )
  ) +
  geom_sf(
    data = peru,
    fill = NA,
    color = "gray40",
    linewidth = 0.3
  ) +
  scale_fill_manual(
    values = c(
      "Muy bajo" = "#FFFFB2",
      "Bajo" = "#FED976",
      "Moderado" = "#FEB24C",
      "Alto" = "#F03B20",
      "Muy alto" = "#BD0026"
    ),
    drop = FALSE
  ) +
  labs(
    title = "Potencial solar del Perú",
    subtitle = "Clasificación según radiación solar diaria",
    fill = "Recurso solar",
    caption = "Fuente: WorldClim 2.1"
  ) +
  theme_void() +
  theme(
    legend.position = "right",
    plot.title = element_text(
      face = "bold",
      size = 16
    )
  )


# 10. Estimar la producción fotovoltaica ----

# Sistema fotovoltaico de 5 kWp.
# Performance ratio de 0.80.

potencia <- 5
PR <- 0.80

solar <- solar |>
  mutate(
    energia_diaria = potencia * radiacion_solar * PR,
    energia_anual = energia_diaria * 365
  )

View(solar)


# 11. Mapa de producción fotovoltaica estimada ----

ggplot() +
  geom_raster(
    data = solar,
    aes(
      x = x,
      y = y,
      fill = energia_anual
    )
  ) +
  geom_sf(
    data = peru,
    fill = NA,
    color = "gray40",
    linewidth = 0.3
  ) +
  scale_fill_viridis_c(
    option = "inferno",
    labels = scales::label_number()
  ) +
  labs(
    title = "Producción fotovoltaica estimada",
    subtitle = "Sistema de 5 kWp y PR de 0.80",
    fill = "kWh/año",
    caption = "Estimación basada en WorldClim 2.1"
  ) +
  theme_void()


# 12. Comparar el recurso solar por departamento ----

# Extraer los valores del ráster para cada departamento.
# Promedio ponderado por la fracción de celda cubierta.

resumen <- terra::extract(
  radiacion_peru,
  vect(peru),
  fun = mean,
  exact = TRUE,
  na.rm = TRUE
)

peru_solar <- peru |>
  mutate(
    radiacion_promedio = resumen$radiacion_solar[
      match(row_number(), resumen$ID)
    ]
  )


# 13. Ranking de departamentos ----

ranking <- peru_solar |>
  st_drop_geometry() |>
  select(
    departamento = NAME_1,
    radiacion_promedio
  ) |>
  arrange(desc(radiacion_promedio))

View(ranking)

ggplot(
  ranking,
  aes(
    x = reorder(departamento, radiacion_promedio),
    y = radiacion_promedio,
    fill = radiacion_promedio
  )
) +
  geom_col() +
  coord_flip() +
  scale_fill_viridis_c(
    option = "inferno",
    guide = "none"
  ) +
  labs(
    title = "Recurso solar por departamento",
    x = NULL,
    y = "Radiación promedio (kWh/m²/día)",
    caption = "Fuente: WorldClim 2.1"
  ) +
  theme_minimal()


# 14. Mapa coroplético departamental ----

ggplot(peru_solar) +
  geom_sf(
    aes(fill = radiacion_promedio),
    color = "white",
    linewidth = 0.4
  ) +
  geom_sf_text(
    aes(label = NAME_1),
    size = 2
  ) +
  scale_fill_viridis_c(
    option = "inferno"
  ) +
  labs(
    title = "Potencial solar por departamento",
    fill = "kWh/m²/día",
    caption = "Fuente: WorldClim 2.1"
  ) +
  theme_void()
