library(tidyverse)
library(janitor)
archivo <- 'datos/consumo_enosa.csv'
if (!file.exists(archivo)) stop('Descarga el CSV oficial indicado en datos/FUENTE.txt y guardalo como datos/consumo_enosa.csv')
# Detecta separador; modificar locale si el archivo usa coma decimal.
datos <- read_delim(archivo, delim=NULL, col_types=cols(.default=col_character()), show_col_types=FALSE) |> clean_names()
print(names(datos)); glimpse(datos)
# Ajustar estos nombres si no coinciden con el CSV oficial.
columnas <- c(departamento='departamento', provincia='provincia', distrito='distrito', consumo='consumo')
if (!all(columnas %in% names(datos))) stop('Ajusta el vector columnas de 01_importacion.R segun los encabezados impresos.')
datos <- datos |> select(all_of(columnas))
