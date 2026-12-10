import type {Metadata} from "next";
import {SessionProvider} from "../lib/session";
import "./globals.css";
export const metadata:Metadata={title:{default:"Adota Fácil | Um novo lar, uma nova história",template:"%s | Adota Fácil"},description:"Encontre animais disponíveis para adoção e conecte-se com seus tutores."};
export default function Layout({children}:{children:React.ReactNode}){return <html lang="pt-BR"><body><SessionProvider>{children}</SessionProvider></body></html>}
