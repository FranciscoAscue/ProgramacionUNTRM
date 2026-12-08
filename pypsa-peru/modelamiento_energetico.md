# Práctica: introducción a la simulación de energía solar en Perú con PyPSA

**Entorno:** Google Colab · **Lenguaje:** Python

## 1. Introducción y objetivo

PyPSA (*Python for Power System Analysis*) permite construir y optimizar sistemas eléctricos considerando generación, demanda y costos. En esta práctica utilizaremos datos climáticos de WorldClim 2.1 para visualizar el recurso solar del Perú y estimar la producción fotovoltaica de una central hipotética de 100 MW en cada departamento.

PyPSA-Earth utiliza PyPSA como motor de optimización y automatiza la construcción de modelos energéticos nacionales mediante datos meteorológicos, infraestructura eléctrica y demanda. En esta introducción utilizaremos únicamente PyPSA como motor energético; PyPSA-Earth queda para una práctica avanzada. Rasterio y GeoPandas se emplean para el procesamiento espacial.

El flujo será: datos geográficos y climáticos → mapas de irradiación → perfiles mensuales por departamento → construcción del modelo PyPSA → optimización → análisis de despacho, emisiones y mapa de producción.

## 2. Instalación en Google Colab

Ejecuta cada bloque de código en una celda independiente, siguiendo el orden de la práctica.

```python
!pip install -q pypsa highspy geopandas rasterio rasterstats

```

* `!pip install -q`: instala las librerías en el entorno virtual de Colab. La opción `-q` (*quiet*) oculta los mensajes largos de descarga. `highspy` es el optimizador matemático (*solver*) que resolverá el problema de PyPSA.

## 3. Preparación de los archivos

Se utilizarán dos archivos en el directorio de trabajo (`/content`):

* `PER_wc2.1_30s_srad.tif`: radiación solar mensual de Perú (12 bandas en kJ/m²/día, resolución ~1 km, promedios climatológicos 1970–2000 de WorldClim 2.1).
* `peru.geojson`: límites departamentales del Perú.

Puedes descargar el mapa directamente en Colab ejecutando esta celda:

```bash
!wget -q -O peru.geojson https://raw.githubusercontent.com/juaneladio/peru-geojson/master/peru_departamental_simple.geojson

```

Luego sube el archivo `.tif` (o ambos si no usaste `wget`) desde tu computadora:

```python
from google.colab import files
files.upload()

```

## 4. Importar librerías y cargar los datos en memoria

Abrimos el archivo climático una sola vez para guardar las 12 bandas mensuales y sus metadatos espaciales en variables, cerrando el archivo al instante.

```python
import pypsa
import pandas as pd
import numpy as np
import geopandas as gpd
import matplotlib.pyplot as plt
import rasterio
from rasterio.plot import show
from rasterstats import zonal_stats

# Cargar límites departamentales (vector)
peru = gpd.read_file('peru.geojson')
print('Columnas del mapa:', list(peru.columns))

```

* `gpd.read_file()`: lee el archivo GeoJSON como una tabla geográfica (`GeoDataFrame`) que contiene los polígonos y nombres de cada región.

En la siguiente celda cargamos el archivo ráster y extraemos sus datos a una variable en memoria:

```python
ruta_solar = 'PER_wc2.1_30s_srad.tif'
src = rasterio.open(ruta_solar)

# Leemos las 12 bandas y convertimos de kJ/m²/día a kWh/m²/día
datos_solar = src.read(masked=True).astype(float) / 3600
transformacion = src.transform
crs_solar = src.crs
src.close()

print('Dimensiones (meses, filas, columnas):', datos_solar.shape)
print('Sistema de coordenadas:', crs_solar)

```

* `src.read(masked=True)`: lee las 12 bandas de golpe en una matriz 3D e ignora automáticamente los píxeles sin datos (como el océano).
* `transformacion = src.transform`: guarda la matriz afín que conecta las filas/columnas de píxeles con coordenadas reales de latitud y longitud.
* `src.close()`: cierra el archivo en disco; de aquí en adelante trabajaremos directamente con las variables en memoria.

## 5. Mapa de radiación solar de enero

En Python los índices empiezan en `0`, por lo que `datos_solar[0]` corresponde a enero.

```python
enero = datos_solar[0]

fig, ax = plt.subplots(figsize=(8, 10))
show(enero, transform=transformacion, ax=ax, cmap='YlOrRd')
peru.to_crs(crs_solar).boundary.plot(ax=ax, color='gray', linewidth=0.5)

fig.colorbar(ax.images[0], ax=ax, label='Irradiación solar (kWh/m²/día)', shrink=0.6)
ax.set_title('Radiación solar del Perú - Enero')
ax.set_axis_off()
plt.show()

```

* `show(enero, transform=transformacion, ...)`: dibuja la matriz de píxeles ubicándola en su posición geográfica real sin tener que reabrir el `.tif`.
* `peru.to_crs(crs_solar).boundary.plot()`: alinea el sistema de coordenadas del mapa vectorial con el del ráster y dibuja los contornos departamentales.

## 6. Mapa de radiación solar promedio anual

Calculamos el promedio anual ponderado por los días de cada mes directamente sobre la matriz `datos_solar`. El año 2025 se usa únicamente como calendario de 365 días.

```python
meses = pd.date_range('2025-01-01', periods=12, freq='MS')
dias = meses.days_in_month.to_numpy()

# Promedio ponderado a lo largo del eje 0 (los 12 meses)
promedio = np.ma.average(datos_solar, axis=0, weights=dias)

```

* `pd.date_range(..., freq='MS')`: crea 12 fechas al inicio de cada mes (*Month Start*) para extraer cuántos días tiene cada mes con `.days_in_month`.
* `np.ma.average(..., axis=0, weights=dias)`: calcula el promedio ponderado por mes respetando automáticamente los píxeles enmascarados del mar.

Ahora graficamos el promedio anual guardado en la variable `promedio`:

```python
fig, ax = plt.subplots(figsize=(8, 10))
show(promedio, transform=transformacion, ax=ax, cmap='inferno')
peru.to_crs(crs_solar).boundary.plot(ax=ax, color='white', linewidth=0.4)

fig.colorbar(ax.images[0], ax=ax, label='Irradiación solar (kWh/m²/día)', shrink=0.6)
ax.set_title('Potencial solar promedio del Perú')
ax.set_axis_off()
plt.show()

```

## 7. Extraer la radiación mensual por departamento

Estandarizamos el nombre de la columna departamental y agrupamos los polígonos fragmentados (como islas o provincias separadas) en una sola geometría por región.

```python
columna = next(c for c in ['NOMDEP', 'NOMBDEP', 'NAME_1', 'departamento'] if c in peru.columns)
peru = peru.rename(columns={columna: 'departamento'})
peru = peru.dissolve(by='departamento').reset_index()
peru = peru.to_crs(crs_solar)

```

* `peru.dissolve(by='departamento')`: fusiona múltiples polígonos que comparten el mismo nombre de departamento en un único registro.

Luego extraemos la media espacial de cada mes cruzando los polígonos con nuestras matrices en memoria:

```python
radiacion = pd.DataFrame(index=peru['departamento'])

for mes in range(12):
    matriz_mes = datos_solar[mes].filled(np.nan)
    stats = zonal_stats(peru.geometry, matriz_mes, affine=transformacion,
                        stats=['mean'], nodata=np.nan)
    radiacion[mes + 1] = [r['mean'] for r in stats]

display(radiacion.round(2))
radiacion.to_csv('radiacion_mensual_peru.csv')

```

* `zonal_stats()`: calcula estadísticas zonales (en este caso el promedio `'mean'`) de los píxeles que caen dentro de cada polígono departamental usando la matriz `matriz_mes` y su referencia espacial `affine=transformacion`.

## 8. Preparar los perfiles para PyPSA

A partir de aquí comienza el modelamiento energético. Simularemos en cada departamento:

* Una central fotovoltaica de **100 MW** (costo marginal: **0 USD/MWh**).
* Una central térmica a gas de respaldo de **100 MW** (costo marginal: **70 USD/MWh**).
* Una demanda constante de **100 MW**.

Transformamos la irradiación diaria en un factor de disponibilidad medio mensual (`p_max_pu`, entre 0 y 1) asumiendo un rendimiento global (*Performance Ratio*, PR) del 80 %.

```python
ghi = radiacion.T.copy()
ghi.index = meses
horas = pd.Series(meses.days_in_month * 24, index=meses)

capacidad = 100  # MW
PR = 0.80
perfil_solar = (ghi * PR / 24).clip(0, 1)

display(perfil_solar.round(3))

```

* `radiacion.T`: transpone la tabla para colocar las fechas en las filas y los departamentos en las columnas, estructura estándar de series temporales en PyPSA.
* `.clip(0, 1)`: acota los valores para garantizar que la disponibilidad por unidad nunca sea menor que 0 ni mayor que 1.

## 9. Construir la red eléctrica

Cada departamento funcionará como un nodo eléctrico independiente (`Bus`) sin líneas de transmisión entre ellos.

```python
n = pypsa.Network()
n.set_snapshots(meses)

# Cada snapshot representa todas las horas reales del mes correspondiente
for col in n.snapshot_weightings.columns:
    n.snapshot_weightings[col] = horas

for carrier in ['AC', 'solar', 'gas']:
    n.add('Carrier', carrier)

```

* `n.set_snapshots(meses)`: define los 12 pasos temporales del modelo.
* `n.snapshot_weightings`: asigna el peso en horas de cada mes (ej. 744 horas en enero) para que el cálculo de energía y costos anuales sea exacto.

En la siguiente celda añadimos los nodos, generadores y cargas de los 25 departamentos mediante un bucle:

```python
puntos = peru.to_crs('EPSG:4326').representative_point()
coordenadas = pd.DataFrame({'x': puntos.x, 'y': puntos.y}, index=peru.departamento)

for dep in ghi.columns:
    n.add('Bus', dep, carrier='AC', v_nom=220,
          x=coordenadas.loc[dep, 'x'], y=coordenadas.loc[dep, 'y'])

    n.add('Generator', f'Solar_{dep}', bus=dep, carrier='solar',
          p_nom=capacidad, p_max_pu=perfil_solar[dep], marginal_cost=0)

    n.add('Generator', f'Gas_{dep}', bus=dep, carrier='gas',
          p_nom=100, marginal_cost=70)

    n.add('Load', f'Demanda_{dep}', bus=dep, p_set=100)

```

* `representative_point()`: obtiene una coordenada garantizada dentro del polígono de cada departamento para ubicar visualmente el nodo (`Bus`).
* `n.add()`: agrega componentes a la red. Para la central solar pasamos la serie temporal `p_max_pu=perfil_solar[dep]`; para el gas dejamos disponibilidad total por defecto (`1.0`).

## 10. Inspeccionar la red antes de optimizar

Antes de resolver el sistema, verificamos las tablas internas donde PyPSA almacena los componentes creados.

```python
print('Resumen de la red:', n)
display(n.generators.head(6))

```

* `n.generators`: es un `DataFrame` de pandas estándar que contiene todos los generadores registrados, sus nodos asociados, potencia nominal y costos marginales.

## 11. Ejecutar la optimización

HiGHS resuelve el problema de despacho económico: cubrir la demanda de 100 MW en cada departamento minimizando el costo total de operación.

```python
estado, condicion = n.optimize(solver_name='highs')
print('Condición:', condicion)
print(f'Costo anual total del sistema: {n.objective:,.2f} USD')

```

* `n.optimize()`: ejecuta la optimización lineal. Como la generación solar tiene costo marginal `0` y el gas `70`, el modelo despacha primero toda la energía solar disponible y usa el gas únicamente para cubrir el déficit restante.

## 12. Calcular la producción fotovoltaica anual

La potencia despachada (`n.generators_t.p`) está en MW promedio mensual. Multiplicamos por las horas de cada mes para obtener MWh y dividimos entre 1000 para expresar el resultado en GWh/año.

```python
solares = n.generators.index[n.generators.carrier == 'solar']
produccion_mwh = n.generators_t.p[solares].mul(horas, axis=0)
produccion_mwh.columns = n.generators.loc[solares, 'bus']

energia_anual = produccion_mwh.sum() / 1000  # GWh/año
display(energia_anual.sort_values(ascending=False).round(2))

```

* `n.generators_t.p`: almacena los resultados de potencia despachada tras la optimización.
* `.mul(horas, axis=0)`: multiplica cada fila (mes) por su cantidad de horas correspondiente.

Como referencia, una irradiación constante de 6 kWh/m²/día con PR de 80 % y 100 MW instalados produciría ~175.2 GWh/año.

## 13. Comparar el despacho mensual: costa sur vs. selva

Para observar cómo influye la estacionalidad climática en la operación del sistema, graficamos el aporte mensual de energía solar frente al respaldo térmico en dos departamentos contrastantes (por ejemplo, Arequipa y Loreto).

```python
fig, axes = plt.subplots(1, 2, figsize=(13, 4.5), sharey=True)
etiquetas_mes = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
                 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic']

for ax, dep in zip(axes, ['AREQUIPA', 'LORETO']):
    p_solar = n.generators_t.p[f'Solar_{dep}'].to_numpy()
    p_gas = n.generators_t.p[f'Gas_{dep}'].to_numpy()
    
    ax.bar(etiquetas_mes, p_solar, label='Solar FV', color='#f59e0b')
    ax.bar(etiquetas_mes, p_gas, bottom=p_solar, label='Térmica (Gas)', color='#64748b')
    ax.set_title(f'Despacho promedio mensual - {dep}')
    ax.set_ylabel('Potencia promedio (MW)')
    ax.legend(loc='lower right')

plt.tight_layout()
plt.show()

```

* `bottom=p_solar`: apila las barras de generación a gas sobre las barras solares, mostrando gráficamente que la suma de ambas siempre cubre los 100 MW de demanda constante.

## 14. Estimar el ahorro económico y de emisiones de $\text{CO}_2$

Si los 100 MW de demanda de cada departamento se cubrieran al 100 % con generación a gas (factor de emisión referencial de ~0.40 $\text{tCO}_2\text{/MWh}$), el sistema emitiría mucho más carbono y tendría un costo mayor. Calculamos cuánto ahorra la central solar en cada región:

```python
factor_emision = 0.40  # tCO2 por MWh desplazado
costo_gas = 70         # USD por MWh desplazado

resumen_impacto = pd.DataFrame({
    'Generacion_Solar_GWh': energia_anual,
    'Ahorro_Combustible_MUSD': (energia_anual * 1000 * costo_gas) / 1e6,
    'CO2_Evitado_kt': (energia_anual * 1000 * factor_emision) / 1000
}).sort_values(by='Generacion_Solar_GWh', ascending=False)

display(resumen_impacto.round(2))

```

* Al desplazar generación térmica de 70 USD/MWh, cada GWh solar producido ahorra 70,000 USD en combustible y evita aproximadamente 400 toneladas de $\text{CO}_2$.

## 15. Mapa de producción fotovoltaica simulada en Perú

Finalmente, integramos los resultados anuales con el mapa departamental usando el nombre de cada región como clave de unión.

```python
peru['generacion_gwh'] = peru.departamento.map(energia_anual)

fig, ax = plt.subplots(figsize=(8, 10))
peru.plot(ax=ax, column='generacion_gwh', cmap='YlOrRd',
          edgecolor='gray', linewidth=0.5, legend=True,
          legend_kwds={'label': 'Generación anual (GWh)', 'shrink': 0.6})
ax.set_title('Producción fotovoltaica simulada en Perú (100 MW)')
ax.set_axis_off()
plt.tight_layout()
plt.show()

```

* `peru.departamento.map(energia_anual)`: asigna a cada polígono su generación anual buscando por el nombre exacto del departamento, evitando desalineaciones por orden de filas.
* `peru.plot(column='generacion_gwh')`: genera un mapa coroplético donde la intensidad del color refleja la energía producida en cada región.

### Interpretación

Los departamentos en tonos más oscuros (principalmente en el sur del país) representan las zonas donde una central de igual potencia produciría más energía anual bajo los supuestos del modelo. Estos resultados ilustran el potencial relativo del recurso solar, pero no representan la generación real registrada actualmente ni incluyen las líneas de transmisión del SEIN, la variabilidad horaria día-noche ni sistemas de almacenamiento con baterías, aspectos que se modelan en escalas horarias con herramientas como PyPSA-Earth.

## Referencias

* [WorldClim 2.1](https://www.worldclim.org/data/worldclim21.html)
* [PyPSA](https://docs.pypsa.org/latest/)
* [PyPSA-Earth](https://github.com/pypsa-meets-earth/pypsa-earth)
* [GeoJSON del Perú](https://github.com/juaneladio/peru-geojson)
* [Script de referencia en R](https://github.com/FranciscoAscue/ProgramacionUNTRM/blob/master/consumo_energetico_peru/06_histograma_leyenda.R)