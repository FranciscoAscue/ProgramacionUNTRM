
# 01. Librerías ----

# install.packages(c(
#   "tidyverse", "sf", "geodata", "leaflet"
# ))

library(tidyverse)
library(sf)
library(geodata)
library(leaflet)


# 02. Importar datos ----

datos <- read.delim(
  "datos/consumo_enosa.csv",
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


# 03. Preparar y agrupar los datos ----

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
    )
  )

consumo_distrital <- energia |>
  group_by(departamento, provincia, distrito) |>
  summarise(
    registros = sum(!is.na(consumo)),
    consumo_promedio = if (all(is.na(consumo))) {
      NA_real_
    } else {
      mean(consumo, na.rm = TRUE)
    },
    consumo_total = if (all(is.na(consumo))) {
      NA_real_
    } else {
      sum(consumo, na.rm = TRUE)
    },
    .groups = "drop"
  )

View(consumo_distrital)


# 04. Descargar los límites distritales ----

peru <- gadm(
  country = "PER",
  level = 3,
  path = tempdir()
) |>
  st_as_sf() |>
  st_make_valid() |>
  st_transform(4326) |>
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


# 05. Seleccionar el norte e integrar los datos ----

mapa <- peru |>
  filter(
    departamento %in% c(
      "TUMBES",
      "PIURA",
      "LAMBAYEQUE",
      "CAJAMARCA",
      "AMAZONAS",
      "LA LIBERTAD",
      "SAN MARTIN"
    )
  ) |>
  left_join(
    consumo_distrital,
    by = c(
      "departamento",
      "provincia",
      "distrito"
    )
  )

View(st_drop_geometry(mapa))


# 06. Primer mapa interactivo ----

leaflet(mapa) |>
  addTiles() |>
  addPolygons(
    fillColor = "steelblue",
    fillOpacity = 0.5,
    color = "white",
    weight = 1,
    label = ~distrito
  )


# 07. Crear paletas de colores ----

paleta_promedio <- colorBin(
  palette = "YlGnBu",
  domain = mapa$consumo_promedio,
  bins = 7,
  na.color = "gray80"
)

paleta_total <- colorBin(
  palette = "YlOrRd",
  domain = mapa$consumo_total,
  bins = 7,
  na.color = "gray80"
)


# 08. Mapa coroplético ----

leaflet(mapa) |>
  addTiles() |>
  addPolygons(
    fillColor = ~paleta_promedio(consumo_promedio),
    fillOpacity = 0.8,
    color = "white",
    weight = 0.5,
    label = ~distrito
  ) |>
  addLegend(
    pal = paleta_promedio,
    values = ~consumo_promedio,
    title = "Consumo promedio (kWh)",
    position = "bottomright",
    na.label = "Sin datos"
  )


# 09. Preparar información para los popups ----

mapa <- mapa |>
  mutate(
    informacion = paste0(
      "<b>Distrito:</b> ", distrito,
      "<br><b>Provincia:</b> ", provincia,
      "<br><b>Departamento:</b> ", departamento,
      "<br><b>Registros:</b> ", registros,
      "<br><b>Consumo promedio:</b> ",
      round(consumo_promedio, 2), " kWh",
      "<br><b>Consumo total:</b> ",
      round(consumo_total, 2), " kWh"
    ),
    informacion = if_else(
      is.na(consumo_promedio),
      paste0("<b>", distrito, "</b><br>Sin datos"),
      informacion
    )
  )


# 10. Mapa interactivo final ----

leaflet(mapa) |>
  
  addTiles(group = "OpenStreetMap") |>
  
  addPolygons(
    fillColor = ~paleta_promedio(consumo_promedio),
    fillOpacity = 0.8,
    color = "white",
    weight = 0.5,
    popup = ~informacion,
    label = ~distrito,
    group = "Consumo promedio",
    highlightOptions = highlightOptions(
      weight = 2,
      color = "black",
      bringToFront = TRUE
    )
  ) |>
  
  addPolygons(
    fillColor = ~paleta_total(consumo_total),
    fillOpacity = 0.8,
    color = "white",
    weight = 0.5,
    popup = ~informacion,
    label = ~distrito,
    group = "Consumo total",
    highlightOptions = highlightOptions(
      weight = 2,
      color = "black",
      bringToFront = TRUE
    )
  ) |>
  
  addLegend(
    pal = paleta_promedio,
    values = ~consumo_promedio,
    title = "Consumo promedio (kWh)",
    group = "Consumo promedio",
    position = "bottomright",
    na.label = "Sin datos"
  ) |>
  
  addLegend(
    pal = paleta_total,
    values = ~consumo_total,
    title = "Consumo total (kWh)",
    group = "Consumo total",
    position = "bottomright",
    na.label = "Sin datos"
  ) |>
  
  addLayersControl(
    overlayGroups = c(
      "Consumo promedio",
      "Consumo total"
    ),
    options = layersControlOptions(
      collapsed = FALSE
    )
  ) |>
  
  hideGroup("Consumo total") |>
  
  addScaleBar(
    position = "bottomleft"
  )
