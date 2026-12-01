
# 01. Librerías ----

# install.packages("tidyverse")

library(tidyverse)


# 02. Importación de datos ----

datos <- read_csv(
  "datos/consumo_enosa.csv",
  col_names = FALSE,
  col_types = cols(.default = col_character())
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


# 03. Selección y limpieza de datos ----

energia <- datos |>
  select(
    periodo,
    departamento,
    provincia,
    distrito,
    tarifa,
    consumo
  ) |>
  mutate(
    consumo = as.numeric(consumo),
    departamento = str_to_upper(str_squish(departamento)),
    provincia = str_to_upper(str_squish(provincia)),
    periodo = str_trim(periodo)
  ) |>
  filter(
    is.finite(consumo),
    consumo >= 0
  )

View(energia)

glimpse(energia)

summary(energia$consumo)


# 04. Selección del periodo ----

unique(energia$periodo)

periodo_elegido <- sort(
  unique(na.omit(energia$periodo[energia$periodo != ""]))
)[1]

energia_mes <- energia |>
  filter(periodo == periodo_elegido)

View(energia_mes)


# 05. Primer histograma ----

ggplot(energia_mes, aes(x = consumo)) +
  geom_histogram()


# 06. Modificar el número de intervalos ----

ggplot(energia_mes, aes(x = consumo)) +
  geom_histogram(bins = 40)


# 07. Modificar colores ----

ggplot(energia_mes, aes(x = consumo)) +
  geom_histogram(
    bins = 40,
    fill = "steelblue",
    color = "white"
  )


# 08. Incorporar títulos y etiquetas ----

ggplot(energia_mes, aes(x = consumo)) +
  geom_histogram(
    bins = 40,
    fill = "steelblue",
    color = "white"
  ) +
  labs(
    title = "Distribución del consumo eléctrico",
    subtitle = periodo_elegido,
    x = "Consumo eléctrico (kWh)",
    y = "Frecuencia"
  )


# 09. Modificar el tema del gráfico ----

ggplot(energia_mes, aes(x = consumo)) +
  geom_histogram(
    bins = 40,
    fill = "steelblue",
    color = "white"
  ) +
  labs(
    title = "Distribución del consumo eléctrico",
    subtitle = periodo_elegido,
    x = "Consumo eléctrico (kWh)",
    y = "Frecuencia"
  ) +
  theme_minimal()


# 10. Calcular estadísticos descriptivos ----

media <- mean(energia_mes$consumo)

mediana <- median(energia_mes$consumo)

desviacion <- sd(energia_mes$consumo)

media
mediana
desviacion


# 11. Agregar la media al histograma ----

ggplot(energia_mes, aes(x = consumo)) +
  geom_histogram(
    bins = 40,
    fill = "gray80",
    color = "white"
  ) +
  geom_vline(
    xintercept = media,
    color = "red",
    linewidth = 1
  ) +
  theme_minimal()


# 12. Agregar la mediana ----

ggplot(energia_mes, aes(x = consumo)) +
  geom_histogram(
    bins = 40,
    fill = "gray80",
    color = "white"
  ) +
  geom_vline(
    xintercept = media,
    color = "red",
    linewidth = 1
  ) +
  geom_vline(
    xintercept = mediana,
    color = "blue",
    linewidth = 1
  ) +
  theme_minimal()


# 13. Generar automáticamente una leyenda ----

ggplot(energia_mes, aes(x = consumo)) +
  geom_histogram(
    bins = 40,
    fill = "gray80",
    color = "white"
  ) +
  geom_vline(
    aes(xintercept = media, color = "Media"),
    linewidth = 1
  ) +
  geom_vline(
    aes(xintercept = mediana, color = "Mediana"),
    linewidth = 1
  ) +
  theme_minimal()


# 14. Personalizar los colores de la leyenda ----

ggplot(energia_mes, aes(x = consumo)) +
  geom_histogram(
    bins = 40,
    fill = "gray80",
    color = "white"
  ) +
  geom_vline(
    aes(xintercept = media, color = "Media"),
    linewidth = 1
  ) +
  geom_vline(
    aes(xintercept = mediana, color = "Mediana"),
    linewidth = 1
  ) +
  scale_color_manual(
    values = c(
      "Media" = "#D55E00",
      "Mediana" = "#0072B2"
    )
  ) +
  labs(
    color = "Estadísticos",
    x = "Consumo eléctrico (kWh)",
    y = "Frecuencia"
  ) +
  theme_minimal()


# 15. Crear una tabla de estadísticos ----

estadisticos <- tibble(
  indicador = c("Media", "Mediana"),
  valor = c(media, mediana)
)

View(estadisticos)


# 16. Utilizar diferentes fuentes de datos ----

ggplot(energia_mes, aes(x = consumo)) +
  geom_histogram(
    bins = 40,
    fill = "gray80",
    color = "white"
  ) +
  geom_vline(
    data = estadisticos,
    aes(
      xintercept = valor,
      color = indicador,
      linetype = indicador
    ),
    linewidth = 1
  ) +
  scale_color_manual(
    values = c(
      "Media" = "#D55E00",
      "Mediana" = "#0072B2"
    )
  ) +
  scale_linetype_manual(
    values = c(
      "Media" = "solid",
      "Mediana" = "dashed"
    )
  ) +
  labs(
    title = "Distribución del consumo eléctrico",
    subtitle = "Comparación entre media y mediana",
    x = "Consumo eléctrico (kWh)",
    y = "Frecuencia",
    color = NULL,
    linetype = NULL
  ) +
  theme_minimal() +
  theme(
    legend.position = "bottom"
  )


# 17. Explorar consumos de menor magnitud ----

limite <- quantile(energia_mes$consumo, 0.95)

ggplot(energia_mes, aes(x = consumo)) +
  geom_histogram(
    bins = 100,
    fill = "steelblue",
    color = "white"
  ) +
  coord_cartesian(xlim = c(0, limite)) +
  labs(
    title = "Distribución del consumo eléctrico",
    subtitle = "Vista ampliada hasta el percentil 95",
    x = "Consumo (kWh)",
    y = "Frecuencia"
  ) +
  theme_minimal()


# 18. Transformación logarítmica ----

ggplot(energia_mes, aes(x = consumo)) +
  geom_histogram(
    bins = 40,
    fill = "steelblue",
    color = "white"
  ) +
  scale_x_continuous(
    transform = "log1p"
  ) +
  labs(
    title = "Distribución del consumo eléctrico",
    subtitle = "Transformación logarítmica log(1 + x)",
    x = "Consumo eléctrico (kWh)",
    y = "Frecuencia"
  ) +
  theme_minimal()


# 19. Comparación entre departamentos ----

ggplot(
  energia_mes |> filter(!is.na(departamento)),
  aes(x = consumo, fill = departamento)
) +
  geom_histogram(
    bins = 40,
    alpha = 0.5,
    position = "identity"
  ) +
  theme_minimal()


# 20. Histogramas separados mediante facetas ----

ggplot(
  energia_mes |> filter(!is.na(departamento)),
  aes(x = consumo, fill = departamento)
) +
  geom_histogram(
    bins = 40,
    color = "white"
  ) +
  facet_wrap(
    ~ departamento,
    scales = "free_y"
  ) +
  labs(
    title = "Distribución del consumo por departamento",
    x = "Consumo eléctrico (kWh)",
    y = "Frecuencia"
  ) +
  theme_minimal() +
  theme(
    legend.position = "none"
  )


# 21. Agrupación de datos por departamento ----

resumen <- energia_mes |>
  filter(!is.na(departamento), departamento != "") |>
  group_by(departamento) |>
  summarise(
    registros = n(),
    consumo_total = sum(consumo),
    consumo_promedio = mean(consumo),
    consumo_mediano = median(consumo),
    .groups = "drop"
  )

View(resumen)


# 22. Gráfico de barras ----

ggplot(
  resumen,
  aes(x = departamento, y = consumo_total)
) +
  geom_col(fill = "steelblue") +
  labs(
    title = "Consumo total por departamento",
    x = "Departamento",
    y = "Consumo total registrado (kWh)"
  ) +
  theme_minimal()


# 23. Ordenar las barras ----

ggplot(
  resumen,
  aes(
    x = reorder(departamento, consumo_total),
    y = consumo_total,
    fill = departamento
  )
) +
  geom_col() +
  coord_flip() +
  scale_y_continuous(
    labels = scales::label_number()
  ) +
  labs(
    title = "Consumo total por departamento",
    x = NULL,
    y = "Consumo total registrado (kWh)"
  ) +
  theme_minimal() +
  theme(
    legend.position = "none"
  )


# 24. Diagramas de caja ----

ggplot(
  energia_mes |> filter(!is.na(departamento)),
  aes(
    x = departamento,
    y = consumo,
    fill = departamento
  )
) +
  geom_boxplot(
    outlier.alpha = 0.2
  ) +
  labs(
    title = "Variabilidad del consumo eléctrico",
    x = "Departamento",
    y = "Consumo eléctrico (kWh)"
  ) +
  theme_minimal() +
  theme(
    legend.position = "none"
  )


# 25. Comparación entre provincias ----

ggplot(
  energia_mes |> filter(!is.na(provincia)),
  aes(
    x = reorder(provincia, consumo, FUN = median),
    y = consumo,
    fill = departamento
  )
) +
  geom_boxplot(outlier.alpha = 0.2) +
  coord_flip() +
  labs(
    title = "Consumo eléctrico por provincia",
    x = "Provincia",
    y = "Consumo eléctrico (kWh)",
    fill = "Departamento"
  ) +
  theme_minimal()


# 26. Gráfico de densidad ----

ggplot(
  energia_mes |> filter(!is.na(departamento)),
  aes(
    x = consumo,
    fill = departamento,
    color = departamento
  )
) +
  geom_density(alpha = 0.3) +
  labs(
    title = "Densidad del consumo eléctrico",
    x = "Consumo eléctrico (kWh)",
    y = "Densidad"
  ) +
  theme_minimal()
