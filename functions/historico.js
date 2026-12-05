const {createHash}=require('node:crypto');
function eventoAdocao(antes,depois,idEvento,dataEvento){
  if(!antes || !depois || (antes.adotado===true)===(depois.adotado===true))return null;
  if (depois.historicoAdocaoApiId &&
      depois.historicoAdocaoApiId !== antes.historicoAdocaoApiId) return null;
  const data=new Date(dataEvento);
  if(!Number.isFinite(data.getTime()))throw Error('Data de evento inválida');
  return {
    id:createHash('sha256').update(idEvento).digest('hex'),
    dados:{acao:depois.adotado===true?'adocao':'reabertura',especie:String(depois.especie||'Outros'),ocorridoEm:data}
  };
}
function contarTransicoes(eventos,filtro={}){
  const norm=v=>String(v??'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().trim();
  const cat=v=>['cao','caes','cachorro'].includes(norm(v))?'caes':['gato','gatos'].includes(norm(v))?'gatos':'outros';
  const meses=Object.create(null);
  for(const e of eventos){
    if(filtro.especie && cat(e.especie)!==cat(filtro.especie))continue;
    const data=typeof e.ocorridoEm?.toDate==='function'?e.ocorridoEm.toDate():new Date(e.ocorridoEm);
    if(!Number.isFinite(data.getTime()))continue;
    const dia=data.toISOString().slice(0,10);
    if((filtro.inicio && dia<filtro.inicio)||(filtro.fim && dia>filtro.fim))continue;
    const m=dia.slice(0,7);
    const item=meses[m]??={adocoes:0,reaberturas:0};
    if(e.acao==='adocao')item.adocoes++;
    if(e.acao==='reabertura')item.reaberturas++;
  }
  return Object.keys(meses).sort().map(m=>({mes:m,...meses[m]}));
}
module.exports={eventoAdocao,contarTransicoes};
