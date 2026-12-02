
# 01. Librerías ----

# install.packages(c(
#   "tidyverse", "sf", "geodata", "patchwork"
# ))

library(tidyverse)
library(sf)
library(geodata)
library(patchwork)


# 02. Importar datos ----

datos <- read.delim(
  "/home/fascue/Descargas/consumo_enosa.csv",
  header = FALSE,
  sep = ";",
  dec = ","
)

colnames(datos) <- c(
  "fecha_corte",
  "numero_servicio",
  "nombre_servicio",
  "direccion",
  "numero_identidad",
  "tipo_documento_identidad",
  "codigo_empresa",
  "nombre_empresa",
  "codigo_unidad_negocio",
  "nombre_unidad_negocio",
  "periodo",
  "tarifa",
  "departamento",
  "provincia",
  "distrito",
  "ubigeo",
  "tipo_documento_facturacion",
  "numero_documento_facturacion",
  "tipo_cartera",
  "fecha_vencimiento",
  "fecha_emision",
  "fecha_inicio_facturacion",
  "fecha_fin_facturacion",
  "importe",
  "consumo"
)

View(datos)

str(datos)


# 03. Preparar los datos ----

normalizar <- function(x) {
  x |>
    stringi::stri_trans_general("Latin-ASCII") |>
    str_squish() |>
    str_to_upper()
}

energia <- datos |>
  select(
    departamento,
    provincia,
    distrito,
    consumo
  ) |>
  mutate(
    across(
      c(departamento, provincia, distrito),
      normalizar
    ),
    consumo = as.numeric(consumo)
  )

View(energia)


# 04. Calcular el consumo promedio por distrito ----

consumo_distrital <- energia |>
  group_by(departamento, provincia, distrito) |>
  summarise(
    consumo_promedio = mean(consumo, na.rm = TRUE),
    .groups = "drop"
  )

View(consumo_distrital)


# 05. Descargar los límites distritales ----

peru <- gadm(
  country = "PER",
  level = 3,
  path = tempdir()
) |>
  st_as_sf()

peru <- peru |>
  select(
    departamento = NAME_1,
    provincia = NAME_2,
    distrito = NAME_3
  ) |>
  mutate(
    across(
      c(departamento, provincia, distrito),
      normalizar
    )
  )


# 06. Seleccionar el norte del Perú ----

norte <- peru |>
  filter(
    departamento %in% c(
      "TUMBES",
      "PIURA"
    )
  )

ggplot(norte) +
  geom_sf(
    fill = "gray90",
    color = "gray40",
    linewidth = 0.1
  ) +
  theme_void() +
  labs(
    title = "Distritos del norte del Perú"
  )


# 07. Integrar los datos de consumo con el mapa ----

mapa <- norte |>
  left_join(
    consumo_distrital,
    by = c(
      "departamento",
      "provincia",
      "distrito"
    )
  )

View(st_drop_geometry(mapa))

# Revisar si existen distritos con datos de consumo.

summary(mapa$consumo_promedio)

stopifnot(any(is.finite(mapa$consumo_promedio)))


# 08. Obtener los límites departamentales ----

departamentos <- norte |>
  st_make_valid() |>
  group_by(departamento) |>
  summarise(.groups = "drop")


# 09. Definir los intervalos y colores ----

# Se utilizarán nueve intervalos de igual amplitud.

intervalos <- seq(
  from = min(mapa$consumo_promedio, na.rm = TRUE),
  to = max(mapa$consumo_promedio, na.rm = TRUE),
  length.out = 10
)

# Evitar intervalos idénticos si todos los valores son iguales.

if (length(unique(intervalos)) == 1) {
  intervalos <- seq(
    intervalos[1] - 0.5,
    intervalos[1] + 0.5,
    length.out = 10
  )
}

colores <- RColorBrewer::brewer.pal(
  9,
  "YlGnBu"
)

intervalos

colores


# 10. Mapa coroplético con leyenda convencional ----

mapa_base <- ggplot() +
  geom_sf(
    data = mapa,
    aes(fill = consumo_promedio),
    color = NA
  ) +
  geom_sf(
    data = departamentos,
    fill = NA,
    color = "white",
    linewidth = 0.4
  ) +
  scale_fill_stepsn(
    colours = colores,
    breaks = intervalos,
    limits = range(intervalos),
    na.value = "gray90"
  ) +
  guides(
    fill = guide_colorsteps(
      title.position = "top",
      barwidth = 15,
      barheight = 0.5
    )
  ) +
  labs(
    title = "Consumo eléctrico del norte del Perú",
    subtitle = "Consumo promedio por distrito",
    fill = "Consumo (kWh)",
    caption = "Fuente: ENOSA | Límites: GADM"
  ) +
  theme_void() +
  theme(
    legend.position = "bottom",
    plot.title = element_text(
      size = 16,
      face = "bold"
    )
  )

mapa_base


# 11. Construir el histograma como leyenda ----

# Cada observación representa un distrito.

histograma <- ggplot(
  st_drop_geometry(mapa),
  aes(x = consumo_promedio)
) +
  geom_histogram(
    aes(fill = after_stat(x)),
    breaks = intervalos,
    color = "white",
    linewidth = 0.3,
    na.rm = TRUE
  ) +
  scale_fill_stepsn(
    colours = colores,
    breaks = intervalos,
    limits = range(intervalos),
    guide = "none"
  ) +
  scale_x_continuous(
    breaks = intervalos[c(1, 4, 7, 10)],
    labels = scales::label_number(accuracy = 0.1),
    expand = expansion(mult = 0)
  ) +
  scale_y_continuous(
    expand = expansion(mult = c(0, 0.1))
  ) +
  labs(
    x = "Consumo promedio (kWh)",
    y = "Distritos"
  ) +
  theme_minimal(base_size = 9) +
  theme(
    panel.grid = element_blank(),
    axis.line = element_line(
      color = "gray40",
      linewidth = 0.3
    ),
    plot.background = element_rect(
      fill = "white",
      color = NA
    )
  )

histograma


# 12. Mapa final con histograma como leyenda ----

mapa_final <- (
  mapa_base +
    theme(legend.position = "none")
) +
  inset_element(
    histograma,
    left = 0.58,
    bottom = 0.02,
    right = 0.99,
    top = 0.30
  )

mapa_final

