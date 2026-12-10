import { initializeApp } from 'https://www.gstatic.com/firebasejs/13.4.0/firebase-app.js';
import { initializeAuth, inMemoryPersistence, signInWithEmailAndPassword, onAuthStateChanged, signOut } from 'https://www.gstatic.com/firebasejs/13.4.0/firebase-auth.js';
import { firebaseConfig, apiBase } from './config.mjs';
import { pages, adminGroup, recordsFor, filtersFrom, actionFor, requestApi } from './core.mjs';

const auth = initializeAuth(initializeApp(firebaseConfig), {persistence: inMemoryPersistence});
const $ = id => document.getElementById(id);
const el = (tag, text, cls) => { const node = document.createElement(tag); if (text != null) node.textContent = String(text); if (cls) node.className = cls; return node; };
const number = new Intl.NumberFormat('pt-BR', {maximumFractionDigits: 1});
let user = null, generation = 0, page = 'resumo', controller, items = [], cursor = null, pending = false, action = null, authGeneration = 0;
const status = (message = '', error = false) => { $('status').textContent = message; $('status').classList.toggle('error', error); };
function clear() {
  generation++; controller?.abort(); controller = undefined; user = null; items = []; cursor = null; action = null; pending = false;
  for (const id of ['metrics','months','species','transitions','locations','table-head','table-body','account','record-count','empty','status','action-error','action-detail']) $(id).replaceChildren();
  $('record-search').value = ''; $('filters').reset(); $('reason').value = ''; $('action-dialog').close(); $('app').hidden = true; $('login').hidden = false;
}
async function api(path, options = {}) {
  const active = user;
  if (!active || auth.currentUser !== active) throw new Error('Sessão encerrada.');
  const token = await active.getIdToken();
  if (user !== active || auth.currentUser !== active) throw new Error('Sessão encerrada.');
  return requestApi(apiBase, token, path, {...options, signal: options.signal || AbortSignal.timeout(90000)});
}
$('login-form').addEventListener('submit', async event => {
  event.preventDefault(); $('login-error').textContent = ''; $('login-button').disabled = true;
  try { await signInWithEmailAndPassword(auth, $('email').value.trim(), $('password').value); }
  catch { $('login-error').textContent = 'Não foi possível entrar. Confira suas credenciais e tente novamente.'; }
  finally { $('password').value = ''; $('login-button').disabled = false; }
});
onAuthStateChanged(auth, async account => {
  const check = ++authGeneration; clear();
  if (!account) return;
  try {
    const result = await account.getIdTokenResult(true);
    if (check !== authGeneration || auth.currentUser !== account) return;
    if (result.claims.admin !== true) { $('login-error').textContent = 'Acesso exclusivo para administradores autorizados.'; await signOut(auth); return; }
    user = account; $('account').textContent = account.email || 'Administrador';
    $('login').hidden = true; $('app').hidden = false; $('login-error').textContent = '';
    await navigate('resumo');
  } catch {
    if (check === authGeneration) { $('login-error').textContent = 'Não foi possível verificar a autorização.'; await signOut(auth); }
  }
});
$('logout').addEventListener('click', async () => { clear(); await signOut(auth); });
window.addEventListener('pagehide', clear);
const metrics = [['totalAnimais','Animais cadastrados'],['disponiveis','Disponíveis'],['adotados','Adotados'],['taxaAdocao','Taxa de adoção','%'],['usuarios','Usuários'],['anunciantes','Anunciantes'],['ongs','ONGs'],['solicitacoesPendentes','Solicitações pendentes'],['arquivados','Arquivados'],['aguardando90Dias','Aguardando há 90+ dias'],['tempoMedioDias','Tempo médio',' dias'],['adocoesSemData','Adoções sem data'],['vacinados','Vacinados'],['castrados','Castrados']];
function bars(target, rows, names) {
  const root = $(target); root.replaceChildren();
  const max = Math.max(1, ...rows.flatMap(r => r.values.map(v => Number(v) || 0)));
  if (!rows.length) { root.append(el('p','Sem registros no período.','muted')); return; }
  root.append(el('p', names.join(' / '), 'muted'));
  for (const row of rows) {
    const line = el('div',null,'chart-row'); line.append(el('strong',row.label));
    const group = el('div',null,'bars');
    row.values.forEach((value,i) => { const bar = el('div',null,'bar-line'); const p = el('progress'); p.max = max; p.value = Math.max(0,Number(value)||0); p.setAttribute('aria-label', row.label + ' — ' + names[i]); bar.append(p,el('span',number.format(p.value))); group.append(bar); });
    line.append(group); root.append(line);
  }
}
function showDashboard(data) {
  const root = $('metrics'); root.replaceChildren();
  for (const [key,label,suffix=''] of metrics) {
    const card = el('div',null,'metric' + (key === 'adotados' || key === 'taxaAdocao' ? ' emphasis' : ''));
    card.append(el('span',label),el('strong',typeof data[key] === 'number' ? number.format(data[key]) + suffix : '—')); root.append(card);
  }
  bars('months',(data.mensal || []).slice(-12).map(x=>({label:x.mes,values:[x.cadastrados,x.adotados]})),['Cadastros','Adoções']);
  bars('species',[{label:'Cães',values:[data.caes]},{label:'Gatos',values:[data.gatos]},{label:'Outros',values:[data.outros]}],['Animais']);
  bars('transitions',(data.transicoes || []).slice(-12).map(x=>({label:x.mes,values:[x.adocoes,x.reaberturas]})),['Adoções','Reaberturas']);
  bars('locations',Object.entries(data.localidades || {}).sort((a,b)=>b[1]-a[1]).slice(0,10).map(([label,v])=>({label,values:[v]})),['Animais']);
}
const columns = {
  animais: [['nome','Animal'],['especie','Espécie'],['localizacao','Localização'],['adotado','Situação'],['adotadoEm','Data da adoção']],
  usuarios: [['nome','Nome'],['tipo','Perfil'],['cidade','Cidade'],['estado','Estado'],['bloqueado','Situação'],['administrador','Administrador']],
  denuncias: [['animalId','Animal'],['motivo','Motivo'],['status','Situação'],['criadoEm','Data']],
  auditoria: [['acao','Ação'],['alvoId','Registro'],['motivo','Justificativa'],['status','Situação'],['criadoEm','Data']],
};
function cell(key,v) {
  if (key==='adotado') return el('span',v===true?'Adotado':v===false?'Disponível':'Não informado','pill'+(v===true?' green':''));
  if (key==='bloqueado') return el('span',v===true?'Bloqueado':v===false?'Ativo':'Não informado','pill'+(v===true?' red':''));
  if (typeof v==='boolean') return el('span',v?'Sim':'Não');
  if (key.endsWith('Em') && typeof v==='string' && !Number.isNaN(Date.parse(v))) return el('span',new Date(v).toLocaleString('pt-BR'));
  return el('span',v == null || v === '' ? '—' : typeof v === 'object' ? '—' : v);
}
function showRecords() {
  const cols=columns[adminGroup(page)], head=el('tr'), body=$('table-body');
  $('table-head').replaceChildren(); body.replaceChildren();
  for(const [,label] of cols) head.append(el('th',label));
  head.append(el('th','Ações')); $('table-head').append(head);
  const visible=recordsFor(page,items,$('record-search').value);
  $('record-count').textContent=visible.length+' exibido(s) · '+items.length+' registro(s) carregado(s)'+(cursor?' · há mais páginas':'');
  for(const item of visible) {
    const tr=el('tr');
    for(const [key] of cols){const td=el('td');td.append(cell(key,item[key]));tr.append(td);}
    const td=el('td'), a=actionFor(page,item,user?.uid);
    if(a){const button=el('button',a.label,'secondary small');button.addEventListener('click',()=>openAction(a,item));td.append(button);}else td.textContent='—';
    tr.append(td);body.append(tr);
  }
  $('empty').textContent=visible.length?'':cursor?'Nenhum resultado nas páginas carregadas. Carregue a próxima página.':'Nenhum registro encontrado.';
  $('more').hidden=!cursor; $('more').disabled=pending;
}
async function navigate(next, append=false) {
  if(!user || !Object.hasOwn(pages,next)) return;
  const seq=++generation; controller?.abort(); controller=new AbortController(); const signal=AbortSignal.any([controller.signal,AbortSignal.timeout(90000)]);
  const active=user; page=next; pending=true;
  $('page-title').textContent=pages[page]; $('record-title').textContent=pages[page];
  for(const button of $('nav').querySelectorAll('button')) button.dataset.page===page?button.setAttribute('aria-current','page'):button.removeAttribute('aria-current');
  $('dashboard').hidden=page!=='resumo'; $('records').hidden=page==='resumo'; $('reload').disabled=true; $('more').disabled=true;
  if(!append){items=[];cursor=null;$('table-body').replaceChildren();$('record-count').textContent='';$('empty').textContent='';$('more').hidden=true; for(const id of ['metrics','months','species','transitions','locations']) $(id).replaceChildren();}
  status('Carregando dados da API…');
  try {
    if(page==='resumo'){
      const data=await api('/dashboard/resumo',{query:filtersFrom(new FormData($('filters'))),signal});
      if(seq!==generation||user!==active)return;
      showDashboard(data);
    }else{
      const query=new URLSearchParams();if(append&&cursor)query.set('cursor',cursor);
      const data=await api('/admin/'+adminGroup(page),{query,signal});
      if(seq!==generation||user!==active)return;
      if(!Array.isArray(data.itens))throw new Error('Resposta inválida da API.');
      const previous=cursor;
      items=[...new Map([...items,...data.itens].map(x=>[x.id,x])).values()];
      cursor=typeof data.proximo==='string'&&data.proximo!==previous?data.proximo:null;showRecords();
    }
    status('');
  }catch(error){
    if(seq!==generation||user!==active)return;
    status(error.name==='TimeoutError'?'A API demorou para responder. Tente atualizar novamente.':error.message||'Falha ao consultar a API.',true);
    if(error.status===401||error.status===403){$('login-error').textContent='Sessão expirada ou acesso revogado.';clear();await signOut(auth);}
  }finally{if(seq===generation){pending=false;$('reload').disabled=false;$('more').disabled=false;}}
}
$('nav').addEventListener('click', e=>{const button=e.target.closest('button[data-page]');if(button){$('record-search').value='';navigate(button.dataset.page);}});
$('reload').addEventListener('click',()=>navigate(page));
$('more').addEventListener('click',()=>{if(cursor&&!pending)navigate(page,true);});
$('record-search').addEventListener('input',showRecords);
$('filters').addEventListener('submit',e=>{e.preventDefault();navigate('resumo');});
$('filters').addEventListener('reset',()=>{if(user&&page==='resumo')queueMicrotask(()=>navigate('resumo'));});
function openAction(a,item){if(!user)return;action={...a,owner:user};$('action-title').textContent=a.label+' registro';$('action-detail').textContent=item.nome||item.id;$('reason').value='';$('action-error').textContent='';$('confirm-action').disabled=false;$('cancel-action').disabled=false;$('action-dialog').showModal();}
$('cancel-action').addEventListener('click',()=>{action=null;$('action-dialog').close();});
$('action-dialog').addEventListener('cancel',e=>{if($('confirm-action').disabled)e.preventDefault();else action=null;});
$('action-form').addEventListener('submit',async e=>{
  e.preventDefault();const current=action;if(!current||current.owner!==user)return;
  const motivo=$('reason').value.trim();if(motivo.length<5){$('action-error').textContent='Informe uma justificativa com pelo menos cinco caracteres.';return;}
  $('confirm-action').disabled=true;$('cancel-action').disabled=true;$('action-error').textContent='';
  try{await api(current.path,{method:'POST',body:{motivo}});if(action!==current||user!==current.owner)return;action=null;$('action-dialog').close();await navigate(page);}
  catch(error){if(action===current&&user===current.owner)$('action-error').textContent=error.message||'Não foi possível concluir a operação.';}
  finally{if(action===current){$('confirm-action').disabled=false;$('cancel-action').disabled=false;}}
});
