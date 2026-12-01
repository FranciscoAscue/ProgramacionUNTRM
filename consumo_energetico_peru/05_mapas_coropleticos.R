# install.packages("nasapower")

library(nasapower)
library(tidyverse)

datos <- get_power(
  community = "RE",
  lonlat = c(-77.87, -6.23),
  pars = c(
    "ALLSKY_SFC_SW_DWN",
    "T2M",
    "WS10M",
    "RH2M",
    "PRECTOTCORR"
  ),
  dates = c("2024-01-01", "2024-12-31"),
  temporal_api = "daily"
)

View(datos)

glimpse(datos)