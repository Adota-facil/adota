import { apiBase } from "./config.mjs";
import type { User } from "firebase/auth";
export class ApiError extends Error { constructor(public status:number,message:string){super(message)} }
type Options={user?:User|null;method?:string;body?:unknown;query?:URLSearchParams;signal?:AbortSignal};
export async function api<T=any>(path:string,{user,method="GET",body,query,signal}:Options={}):Promise<T>{
 const root=new URL(apiBase); if(root.protocol!=="https:"||!path.startsWith("/")||path.startsWith("//"))throw new Error("Destino inválido.");
 const url=new URL(path,root);if(url.origin!==root.origin)throw new Error("Destino inválido.");if(query)url.search=query.toString();
 const headers:Record<string,string>={};if(user)headers.Authorization="Bearer "+await user.getIdToken();
 const binary=body instanceof Blob;if(body!==undefined)headers["Content-Type"]=binary?"application/octet-stream":"application/json";
 const res=await fetch(url,{method,headers,body:body===undefined?undefined:binary?body as Blob:JSON.stringify(body),cache:"no-store",credentials:"omit",redirect:"error",signal:signal?AbortSignal.any([signal,AbortSignal.timeout(90000)]):AbortSignal.timeout(90000)});
 const data=await res.json().catch(()=>null);if(!res.ok)throw new ApiError(res.status,typeof data?.erro==="string"?data.erro:"Serviço indisponível. Tente novamente.");if(!data||typeof data!=="object")throw new Error("Resposta inválida da API.");return data;
}
