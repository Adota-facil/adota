"use client";
import {useEffect,useRef,useState} from "react";
import {api} from "../lib/api";
import {useSession} from "../lib/session";
import {Notice,errorText} from "./common";

type Grupo = "principal" | "secundario";
type Banner = {id:string;url:string};
type Banners = Record<Grupo,Banner[]>;

export function AdminCarrosseis({revision}:{revision:number}){
 const {user}=useSession();
 const [dados,setDados]=useState<Banners|null>(null);
 const [busy,setBusy]=useState(false),[erro,setErro]=useState("");
 const lock=useRef(false);
 const [reload,setReload]=useState(0);
 useEffect(()=>{
   const c=new AbortController();
   setDados(null);setErro("");
   api<Banners>("/carrosseis",{signal:c.signal}).then(setDados).catch(e=>{if(!c.signal.aborted)setErro(errorText(e))});
   return()=>c.abort();
 },[revision,reload]);
 async function alterar(grupo:Grupo,arquivo?:File,id?:string){
   if(!user||lock.current)return;
   if(arquivo&&(arquivo.size>5*1024*1024||!["image/jpeg","image/png","image/webp"].includes(arquivo.type))){
     setErro("Selecione uma imagem JPEG, PNG ou WebP de até 5 MB.");return;
   }
   if(id&&!window.confirm("Retirar esta imagem do carrossel?"))return;
   lock.current=true;setBusy(true);setErro("");
   try{
     await api("/admin/carrosseis/"+grupo+(id?"/"+encodeURIComponent(id):""),{user,method:id?"DELETE":"POST",body:arquivo});
     setReload(v=>v+1);
   }catch(e){setErro(errorText(e))}
   finally{lock.current=false;setBusy(false)}
 }
 return <><Notice error={erro} busy={busy||(!dados&&!erro)}/>{dados&&(["principal","secundario"] as const).map(grupo=>
   <article className="panel" key={grupo}>
     <h2>{grupo==="principal"?"Carrossel principal":"Carrossel secundário"}</h2>
     <p className="muted">{dados[grupo].length}/8 imagens · JPEG, PNG ou WebP, até 5 MB. Sem imagens cadastradas, o aplicativo mantém a imagem padrão.</p>
     <div className="actions" style={{flexWrap:"wrap"}}>
       {dados[grupo].map((banner,i)=><div key={banner.id} style={{width:190}}>
         <img src={banner.url} alt={"Banner "+(i+1)} style={{width:"100%",height:110,objectFit:"contain"}}/>
         <button className="secondary small" disabled={busy} onClick={()=>void alterar(grupo,undefined,banner.id)}>Retirar imagem</button>
       </div>)}
     </div>
     <label>Adicionar imagem<input type="file" accept="image/jpeg,image/png,image/webp" disabled={busy||dados[grupo].length>=8} onChange={e=>{const f=e.target.files?.[0];e.target.value="";if(f)void alterar(grupo,f)}}/></label>
   </article>)}</>;
}
