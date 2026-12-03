const fs = require('node:fs');
const path = require('node:path');
const swagger = require('swagger-ui-dist');
const spec = require('./openapi.json');
function documentacao(req,res) {
  if (req.method !== 'GET') return false;
  const rota = req.path.replace(/^\/api(?=\/)/,'').replace(/\/$/,'');
  if (rota === '/openapi.json') { res.json(spec); return true; }
  if (rota === '/docs') {
    const pasta = req.path.endsWith('/') ? './' : './docs/';
    const arquivo = req.path.endsWith('/') ? '../openapi.json' : './openapi.json';
    res.type('html').send('<!doctype html><html lang="pt-BR"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Adota Fácil API</title><link rel="stylesheet" href="'+pasta+'swagger-ui.css"><div id="swagger-ui"></div><script src="'+pasta+'swagger-ui-bundle.js"></script><script>SwaggerUIBundle({url:"'+arquivo+'",dom_id:"#swagger-ui",persistAuthorization:false,validatorUrl:null});</script></html>');
    return true;
  }
  const assets = {'/docs/swagger-ui.css':'text/css','/docs/swagger-ui-bundle.js':'application/javascript'};
  if (Object.hasOwn(assets,rota)) {
    res.type(assets[rota]).send(fs.readFileSync(path.join(swagger.getAbsoluteFSPath(),path.basename(rota))));
    return true;
  }
  return false;
}
module.exports = { documentacao };
