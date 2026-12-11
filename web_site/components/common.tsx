"use client";
import Link from "next/link";
import {usePathname} from "next/navigation";
import {photoUrls,profileComplete} from "../lib/core.mjs";
import {useSession} from "../lib/session";
export type Row=Record<string,any>&{id:string};
export function errorText(e:unknown){return e instanceof Error?e.message:"Não foi possível concluir a operação."}
export function Notice({error,busy}:{error?:string;busy?:boolean}){return <>{busy&&<p role="status" className="notice">Carregando… A API pode demorar um pouco ao iniciar.</p>}{error&&<p role="alert" className="error">{error}</p>}</>}
export function PetCard({pet}:{pet:Row}){const photos=photoUrls(pet);return <Link className="pet-card" href={"/pet/"+encodeURIComponent(pet.id)}>{photos[0]?<img loading="lazy" src={photos[0]} alt={String(pet.nome??"Animal")}/>:<div className="placeholder" aria-label="Sem fotografia">🐾</div>}<div><span className="eyebrow">{pet.especie??"Animal"} · {pet.porte??"Porte não informado"}</span><h3>{pet.nome??"Animal"}</h3><p>{pet.localizacao??"Localização não informada"}</p><span className="pet-more">Conhecer →</span></div></Link>}
export function Gate({children,admin=false}:{children:React.ReactNode;admin?:boolean}){const s=useSession();const pathname=usePathname();if(!s.ready)return <Notice busy/>;if(!s.user)return <section className="center"><h2>Entre na sua conta</h2><p>{s.error||"É necessário estar autenticado."}</p><Link className="primary" href={"/entrar?next="+encodeURIComponent(pathname)}>Entrar</Link></section>;if(admin&&!s.admin)return <section className="center"><h2>Acesso restrito</h2><p>Somente administradores autorizados.</p></section>;if(!profileComplete(s.profile))return <section className="center"><h2>Complete seu perfil</h2><Link className="primary" href={"/conta?next="+encodeURIComponent(pathname)}>Minha conta</Link></section>;return <>{children}</>}
