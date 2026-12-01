referencia <- mean(datos$consumo)
if(referencia>0) {
 mapa_consumo <- mapa_consumo |> mutate(diferencia_pct=100*(consumo_promedio-referencia)/referencia)
 amplitud <- max(abs(mapa_consumo$diferencia_pct),na.rm=TRUE)
 if(amplitud==0) amplitud <- 1
 p8 <- ggplot(mapa_consumo)+geom_sf(aes(fill=diferencia_pct),color='white',linewidth=.2)+scale_fill_gradient2(low='#2166ac',mid='#f7f7f7',high='#b2182b',midpoint=0,limits=c(-amplitud,amplitud),na.value='grey90',labels=scales::label_number(suffix='%'))+theme_void()+labs(title='Diferencia respecto al promedio ENOSA',fill='Diferencia (%)')
 guardar(p8,'14_divergente')
}
