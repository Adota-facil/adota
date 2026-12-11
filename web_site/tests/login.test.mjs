import test from "node:test";
import assert from "node:assert/strict";
import {safeReturn,loginDestination,profileComplete} from "../lib/core.mjs";
const profile={nome:"Pessoa",telefone:"87999990000",tipo:"adotante"};
test("login completo retorna a página inicial ou solicitada",()=>{
 assert.equal(loginDestination(profile,false,null),"/");
 assert.equal(loginDestination(profile,false,"/pet/exemplo"),"/pet/exemplo");
 assert.equal(loginDestination(profile,true,"/admin"),"/admin");
 assert.equal(loginDestination(profile,false,"/admin"),"/");
 assert.equal(profileComplete(profile),true);
});
test("perfil incompleto retorna para completar, preservando o destino",()=>{
 assert.equal(loginDestination(null,false,"/pet/exemplo"),"/conta?next=%2Fpet%2Fexemplo");
 assert.equal(profileComplete({...profile,telefone:""}),false);
});
test("bloqueia redirecionamentos externos e caminhos ambíguos",()=>{
 for(const path of ["https://example.com","//example.com","/pet/%2Ffoo","/pet/..","/pet/%2e%2e","/pet/%00","/entrar","/admin?x=1","/\\example.com"])assert.equal(safeReturn(path,true),"/",path);
});
