export function norm(value){return String(value??"").normalize("NFD").replace(/[\u0300-\u036f]/g,"").toLowerCase().trim()}
export function species(value){const s=norm(value);return ["cao","caes","cachorro","cachorros"].includes(s)?"Cães":["gato","gatos"].includes(s)?"Gatos":"Outros"}
export function filterPets(rows,filters={}){return rows.filter(p=>p.adotado===false&&(!filters.species||species(p.especie)===filters.species)&&(!filters.size||norm(p.porte)===norm(filters.size))&&(!filters.location||norm(p.localizacao).includes(norm(filters.location)))&&(!filters.search||norm([p.nome,p.raca,p.descricao,p.especie].join(" ")).includes(norm(filters.search))))}
export function photoUrls(pet){const urls=[pet.fotoUrl,...(Array.isArray(pet.fotos)?pet.fotos:[])];return [...new Set(urls.filter(v=>typeof v==="string"&&/^https:\/\/res\.cloudinary\.com\//.test(v)))].slice(0,5)}
export function appendPage(items,data,oldCursor){if(!Array.isArray(data?.itens))throw new Error("Resposta inválida da API.");return {items:[...new Map([...items,...data.itens].filter(x=>x&&typeof x.id==="string").map(x=>[x.id,x])).values()],cursor:typeof data.proximo==="string"&&data.proximo!==oldCursor?data.proximo:null}}
export function pathId(id){if(typeof id!=="string"||!id||id.length>150||id==="."||id===".."||/[\/\x00-\x1f\x7f]/.test(id))throw new Error("Identificador inválido.");return encodeURIComponent(id)}
export function csv(rows){return "\uFEFF"+rows.map(row=>row.map(v=>{let s=String(v??"");if(/^[\s\uFEFF]*[=+\-@]/.test(s)||/^[\t\r\n]/.test(s))s="'"+s;return '"'+s.replace(/"/g,'""')+'"'}).join(";")).join("\r\n")}
export function adminAction(page,row,uid){const id=pathId(row.id);if(page==="usuarios"&&row.id!==uid&&row.administrador===false&&row.contaInexistente===false)return {label:row.bloqueado?"Desbloquear":"Bloquear",path:"/admin/usuarios/"+id+"/"+(row.bloqueado?"desbloquear":"bloquear")};if(page==="animais"&&row.adotado===false)return {label:"Arquivar",path:"/admin/animais/"+id+"/arquivar"};if(page==="denuncias"&&row.status==="pendente")return {label:"Resolver",path:"/admin/denuncias/"+id+"/resolver"};return null}
export function validPeriod(start,end){return !start||!end||start<=end}
export function validateProfile(v){const name=String(v.nome??"").trim();const phone=String(v.telefone??"").replace(/\D/g,"").replace(/^55(?=\d{11}$)/,"");if(!name||name.length>250)throw new Error("Informe seu nome.");if(!/^[1-9]\d9\d{8}$/.test(phone))throw new Error("Informe um celular brasileiro com DDD.");if(!["adotante","anunciante","ambos"].includes(v.tipo))throw new Error("Escolha um perfil.");if(v.tipo!=="adotante"&&!["Protetor Independente","ONG","Abrigo"].includes(v.tipoAnunciante))throw new Error("Escolha o tipo de anunciante.");return {nome:name,telefone:phone,tipo:v.tipo,tipoAnunciante:v.tipo==="adotante"?null:v.tipoAnunciante,cidade:String(v.cidade??"").trim().slice(0,120),estado:String(v.estado??"").trim().slice(0,120)}}

// Only allow known internal routes; never accept arbitrary redirect URLs.
export function safeReturn(value,admin=false){
 if(typeof value!=="string"||value.length>600||!/^\/(?:[a-z-]+(?:\/[A-Za-z0-9_%.-]+)?)?$/.test(value))return "/";
 if(value==="/"||["/pets","/sobre","/download","/privacidade","/termos","/conta","/favoritos","/meus-animais","/anunciar","/mensagens"].includes(value))return value;
 if(value==="/admin")return admin?value:"/";
 const match=value.match(/^\/(pet|anunciante|editar|mensagens)\/([^/]+)$/);
 if(match){try{const id=decodeURIComponent(match[2]);return "/"+match[1]+"/"+pathId(id)}catch{}}
 return "/";
}
export function profileComplete(profile){try{validateProfile(profile);return true}catch{return false}}
export function loginDestination(profile,admin,next){
 const target=safeReturn(next,admin);
 return profileComplete(profile)?target:"/conta"+(target!=="/"&&target!=="/conta"?"?next="+encodeURIComponent(target):"");
}
