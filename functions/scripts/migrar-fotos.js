const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore, FieldPath, FieldValue } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');
const { randomUUID, createHash } = require('node:crypto');

function decodificar(valor) {
  if (typeof valor !== 'string' || !valor) throw Error('Base64 ausente');
  const texto = valor.replace(/^data:image\/(jpeg|png|webp);base64,/i,'').replace(/\s/g,'');
  if (!/^[A-Za-z0-9+/]+={0,2}$/.test(texto) || texto.length % 4 !== 0) throw Error('Base64 inválido');
  const bytes = Buffer.from(texto,'base64');
  if (bytes.length > 5*1024*1024 || bytes.length < 12) throw Error('Tamanho inválido');
  let tipo,ext;
  if (bytes[0]===255 && bytes[1]===216 && bytes[2]===255) { tipo='image/jpeg'; ext='jpg'; }
  else if (bytes.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10]))) { tipo='image/png'; ext='png'; }
  else if (bytes.toString('ascii',0,4)==='RIFF' && bytes.toString('ascii',8,12)==='WEBP') { tipo='image/webp'; ext='webp'; }
  else throw Error('Formato de imagem não suportado');
  return {bytes,tipo,ext};
}

function plano(colecao,id,dados) {
  const usuario = colecao === 'usuarios';
  const uid = usuario ? id : dados.anuncianteId;
  const origem = usuario ? (dados.fotoBase64 ? [dados.fotoBase64] : []) :
    (Array.isArray(dados.fotosBase64) && dados.fotosBase64.length ? dados.fotosBase64 : dados.fotoBase64 ? [dados.fotoBase64] : []);
  if (!origem.length) return null;
  if (typeof uid !== 'string' || !uid || uid.includes('/') || id.includes('/')) throw Error('Proprietário inválido');
  if (origem.length > 5) throw Error('Mais de cinco imagens: revisão manual');
  if (dados.fotoUrl || (!usuario && Array.isArray(dados.fotos) && dados.fotos.length)) throw Error('Registro misto: preservar e revisar manualmente');
  if (colecao === 'animaisArquivados') throw Error('Imagem arquivada: revisão de retenção e privacidade');
  return {usuario,pasta:usuario ? 'usuarios/'+uid : 'pets/'+uid+'/'+id,imagens:origem.map(decodificar)};
}

async function migrar(doc,colecao,bucket,aplicar) {
  const p=plano(colecao,doc.id,doc.data());
  if (!p) return 'sem_base64';
  if (!aplicar) return 'elegivel';
  const arquivos=[];
  const urls=[];
  let atualizado=false;
  try {
    for (const img of p.imagens) {
      const hash=createHash('sha256').update(img.bytes).digest('hex').slice(0,16);
      const token=randomUUID();
      const nome=p.pasta+'/migracao_'+hash+'_'+token+'.'+img.ext;
      const arquivo=bucket.file(nome);
      arquivos.push(arquivo);
      await arquivo.save(img.bytes,{resumable:false,preconditionOpts:{ifGenerationMatch:0},metadata:{contentType:img.tipo,metadata:{firebaseStorageDownloadTokens:token}}});
      urls.push('https://firebasestorage.googleapis.com/v0/b/'+encodeURIComponent(bucket.name)+'/o/'+encodeURIComponent(nome)+'?alt=media&token='+token);
    }
    const campos={fotoUrl:urls[0],fotoBase64:FieldValue.delete()};
    if (!p.usuario) Object.assign(campos,{fotos:urls,fotosBase64:FieldValue.delete()});
    await doc.ref.update(campos,{lastUpdateTime:doc.updateTime});
    atualizado=true;
    return 'migrado';
  } catch(e) {
    if (!atualizado) {
      // Em falha ambígua de rede, preserva os arquivos se não for possível confirmar o estado.
      let atual;
      try { atual=(await doc.ref.get()).data(); } catch (_) {}
      if (atual && !urls.includes(atual.fotoUrl)) await Promise.allSettled(arquivos.map(a=>a.delete({ignoreNotFound:true})));
    }
    throw e;
  }
}

async function executar() {
  const [projectId,bucketName,...flags]=process.argv.slice(2);
  if (!projectId || !bucketName || flags.some(f=>f!=='--apply' && f!=='--confirm='+projectId)) throw Error('Uso: node scripts/migrar-fotos.js PROJETO BUCKET [--apply --confirm=PROJETO]');
  const aplicar=flags.includes('--apply');
  if (aplicar && !flags.includes('--confirm='+projectId)) throw Error('Confirme explicitamente o projeto');
  if (![projectId+'.appspot.com',projectId+'.firebasestorage.app'].includes(bucketName)) throw Error('Bucket precisa corresponder ao projeto');
  initializeApp({projectId,storageBucket:bucketName,credential:applicationDefault()});
  const db=getFirestore(),bucket=getStorage().bucket();
  const totais={sem_base64:0,elegivel:0,migrado:0,revisao:0};
  for (const colecao of ['usuarios','animais','animaisArquivados']) {
    let cursor;
    while(true) {
      let q=db.collection(colecao).orderBy(FieldPath.documentId()).limit(100);
      if(cursor)q=q.startAfter(cursor);
      const snap=await q.get();
      if(snap.empty)break;
      for(const doc of snap.docs) {
        try { totais[await migrar(doc,colecao,bucket,aplicar)]++; }
        catch(e) { totais.revisao++; console.error(colecao+'/'+doc.id+': '+(e.code || e.message)); }
      }
      cursor=snap.docs.at(-1);
    }
  }
  console.log(JSON.stringify({projectId,modo:aplicar?'aplicacao':'simulacao',totais},null,2));
  if(totais.revisao)process.exitCode=2;
}
if(require.main===module)executar().catch(e=>{console.error(e.code||e.message);process.exitCode=1;});
module.exports={decodificar,plano};
