const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const [projectId,uid,acao] = process.argv.slice(2);
if (!projectId || !uid || !['grant','revoke'].includes(acao)) {
  console.error('Uso: node scripts/admin.js PROJETO_FIREBASE UID grant|revoke');
  process.exit(1);
}
initializeApp({projectId,credential:applicationDefault()});
async function executar() {
  const auth = getAuth();
  const user = await auth.getUser(uid);
  const claims = {...user.customClaims};
  if (acao === 'grant') claims.admin = true;
  else delete claims.admin;
  await auth.setCustomUserClaims(uid,claims);
  await auth.revokeRefreshTokens(uid);
  console.log('Permissão atualizada. Entre novamente na conta.');
}
executar().catch(e=>{console.error(e.code || 'Erro ao atualizar permissão');process.exitCode=1;});
