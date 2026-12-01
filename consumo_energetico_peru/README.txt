Abrir esta carpeta como proyecto/directorio de trabajo en Positron o RStudio.
Ejecutar 00_instalacion.R una vez; luego 01_importacion.R a 08_mapas_divergentes.R en orden y en la misma sesion R.
Descargar antes el CSV indicado en datos/FUENTE.txt. Revisar los nombres de columnas y formato decimal en 01_importacion.R y 02_procesamiento.R. Usar un solo mes. Los mapas GADM se descargan al ejecutar 04.
Los PNG se guardan en graficos/. El histograma se coloca debajo del mapa para evitar ocultar distritos.
Los scripts no se han probado con el CSV original. La union geografica por nombres requiere revisar distritos_no_unidos.csv.
Referencia metodologica: https://www.andrewheiss.com/blog/2025/02/19/ggplot-histogram-legend/
