guardar <- function(p,nombre) { print(p); ggsave(file.path('graficos',paste0(nombre,'.png')),p,width=10,height=7,dpi=300,bg='white') }
p1 <- ggplot(consumo_distrital,aes(consumo_promedio))+geom_histogram()
guardar(p1,'01_histograma_basico')
p2 <- ggplot(consumo_distrital,aes(consumo_promedio))+geom_histogram(bins=10,fill='steelblue',color='white')+theme_minimal()+labs(x='Consumo promedio (kWh)',y='Distritos')
guardar(p2,'02_histograma')
p3 <- ggplot(consumo_distrital,aes(departamento,consumo_promedio,fill=departamento))+geom_boxplot()+geom_jitter(width=.15,alpha=.5)+theme_minimal()+labs(x=NULL,y='Consumo promedio (kWh)')+theme(legend.position='none')
guardar(p3,'03_boxplot')
p4 <- consumo_distrital |> mutate(lugar=paste(distrito,provincia,sep=' - ')) |> slice_max(consumo_mwh,n=15,with_ties=FALSE) |> ggplot(aes(reorder(lugar,consumo_mwh),consumo_mwh,fill=departamento))+geom_col()+coord_flip()+theme_minimal()+labs(x=NULL,y='Consumo total (MWh)')
guardar(p4,'04_ranking')
