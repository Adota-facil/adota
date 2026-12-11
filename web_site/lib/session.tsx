"use client";
import {createContext,useContext,useEffect,useState,ReactNode} from "react";
import {getApps,initializeApp} from "firebase/app";
import {initializeAuth,inMemoryPersistence,browserLocalPersistence,browserSessionPersistence,browserPopupRedirectResolver,getAuth,onIdTokenChanged,signOut,type Auth,type User} from "firebase/auth";
import {getFirestore,doc,getDocFromServer,type Firestore} from "firebase/firestore";
import {firebaseConfig} from "./config.mjs";
let instance:{auth:Auth;db:Firestore}|undefined;
export function services(){if(!instance){const app=getApps()[0]??initializeApp(firebaseConfig);let auth:Auth;try{auth=initializeAuth(app,{persistence:[browserLocalPersistence,browserSessionPersistence,inMemoryPersistence],popupRedirectResolver:browserPopupRedirectResolver})}catch{auth=getAuth(app)}instance={auth,db:getFirestore(app)}}return instance}
type Session={ready:boolean;user:User|null;admin:boolean;profile:any;error:string;refresh:()=>Promise<{admin:boolean;profile:any}|undefined>;logout:()=>Promise<void>};
const Context=createContext<Session>({ready:false,user:null,admin:false,profile:null,error:"",refresh:async()=>undefined,logout:async()=>{}});
export function SessionProvider({children}:{children:ReactNode}){
 const [state,setState]=useState<Omit<Session,"refresh"|"logout">>({ready:false,user:null,admin:false,profile:null,error:""});
 async function inspect(user:User|null){if(!user)return {ready:true,user:null,admin:false,profile:null,error:""};const {db}=services();const [token,snapshot]=await Promise.all([user.getIdTokenResult(),getDocFromServer(doc(db,"usuarios",user.uid))]);const profile=snapshot.exists()?snapshot.data():null;if(profile?.bloqueado===true||profile?.exclusaoPendente===true)throw new Error("Conta indisponível.");return {ready:true,user,admin:token.claims.admin===true,profile,error:""}}
 useEffect(()=>{let active=true,seq=0;const {auth}=services();const unsub=onIdTokenChanged(auth,async user=>{const id=++seq;try{const next=await inspect(user);if(active&&id===seq&&auth.currentUser===user)setState(next)}catch{if(active&&id===seq){setState({ready:true,user:null,admin:false,profile:null,error:"Não foi possível validar sua conta. Entre novamente."});if(auth.currentUser===user)await signOut(auth).catch(()=>{})}}});return()=>{active=false;unsub()}},[]);
 async function refresh(){const {auth}=services(),user=auth.currentUser;const next=await inspect(user);if(auth.currentUser===user){setState(next);return next}throw new Error("Sessão alterada.")}
 async function logout(){setState({ready:true,user:null,admin:false,profile:null,error:""});await signOut(services().auth)}
 return <Context.Provider value={{...state,refresh,logout}}>{children}</Context.Provider>
}
export const useSession=()=>useContext(Context);
