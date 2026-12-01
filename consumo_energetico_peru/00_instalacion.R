paquetes <- c('tidyverse','sf','geodata','janitor','patchwork','scales','RColorBrewer')
faltan <- setdiff(paquetes, rownames(installed.packages()))
if(length(faltan)) install.packages(faltan, repos='https://cloud.r-project.org')
