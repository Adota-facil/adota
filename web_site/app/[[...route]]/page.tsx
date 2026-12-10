import {notFound} from "next/navigation";
import type {Metadata} from "next";
import {Portal} from "../../components/portal";
const single=["pets","sobre","download","privacidade","termos","entrar","cadastro","conta","favoritos","meus-animais","anunciar","mensagens","admin"];
const double=["pet","anunciante","editar","mensagens"];
type Props={params:Promise<{route?:string[]}>};
export async function generateMetadata({params}:Props):Promise<Metadata>{const r=(await params).route??[];return {title:r[0]==="admin"?"Administração":r[0]==="pets"?"Animais disponíveis":r[0]==="pet"?"Conheça o animal":undefined,robots:["admin","conta","favoritos","meus-animais","anunciar","editar","mensagens","entrar","cadastro"].includes(r[0])?{index:false,follow:false}:undefined}}
export default async function Page({params}:Props){const r=(await params).route??[];if(r.length>2||(r.length===1&&!single.includes(r[0]))||(r.length===2&&!double.includes(r[0])))notFound();return <Portal route={r[0]??"inicio"} id={r[1]??""}/>}
