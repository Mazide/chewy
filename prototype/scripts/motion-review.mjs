import { createServer } from 'vite';
import { fileURLToPath } from 'node:url';
import { mkdirSync, readFileSync, readdirSync, writeFileSync, renameSync } from 'node:fs';
import { randomUUID } from 'node:crypto';
import { join } from 'node:path';
import { poses } from '../review/items.js';

const path = relative => fileURLToPath(new URL(relative, import.meta.url));
const testing = process.argv.includes('--test');
const folder = testing ? process.env.CHEWY_TEST_DIR : path('../../content-pipeline/art-review/motion-reviews/');
const history = () => readdirSync(folder).filter(f=>f.endsWith('.json')).sort().reverse()
  .map(f=>JSON.parse(readFileSync(join(folder,f),'utf8')));
const port = testing ? 16010 : 6010;
const hosts = ['localhost:'+port,'127.0.0.1:'+port];
mkdirSync(folder,{recursive:true});
const server = await createServer({
  root:path('../review/'), configFile:false, publicDir:false, esbuild:{jsx:'automatic'},
  server:{host:'127.0.0.1',port,strictPort:true,cors:false,
    fs:{allow:[path('../'),path('../../content-pipeline/art-review/chewy-style-v1/')] }},
  plugins:[{name:'local-motion-reviews',configureServer(vite){
    vite.middlewares.use('/api/batches',async(req,res)=>{
      res.setHeader('Content-Type','application/json');
      res.setHeader('Cache-Control','no-store');
      const reply = (code,body) => {res.statusCode=code;res.end(JSON.stringify(body));};
      try {
        if(!hosts.includes(req.headers.host)) return reply(403,{error:'Откройте локальную мастерскую.'});
        if(req.method==='GET') return reply(200,history());
        if(req.method!=='POST'||req.headers.origin!=='http://'+req.headers.host||
          req.headers['content-type']!=='application/json') return reply(403,{error:'Запрос отклонён.'});
        let raw='';
        req.setEncoding('utf8');
        for await(const chunk of req) {
          raw+=chunk;
          if(raw.length>250000) return reply(413,{error:'Слишком длинная партия.'});
        }
        const {cards,previous,token}=JSON.parse(raw);
        if(!Array.isArray(cards)||!cards.length||cards.length>poses.length||
          typeof token!=='string'||!(/^[a-f0-9-]{36}$/.test(token))) throw new TypeError();
        const seen=new Set();
        const verified=cards.map(({path,revision,note,decision,time})=>{
          const pose=poses.find(p=>p.path===path);
          if(!pose||seen.has(path)||typeof note!=='string'||note.length>4000||
            typeof revision!=='string'||!/^[a-f0-9]{64}$/.test(revision)||
            !['approve','revise'].includes(decision)||(decision==='revise'&&!note.trim())||
            !(time===null||(Number.isFinite(time)&&time>=0&&time<=3600))) throw new TypeError();
          seen.add(path);
          return {...pose,revision,decision,note:note.trim(),time};
        });
        const batches=history();
        const existing=batches.find(b=>b.token===token);
        if(existing && JSON.stringify(existing.cards)===JSON.stringify(verified)) return reply(200,existing);
        if(existing || previous!==(batches[0]?.id??null)) return reply(409,{error:'Есть новая партия. Обновите страницу, черновик сохранён.'});
        const at=new Date().toISOString();
        const id=at.replace(/[:.]/g,'-')+'-'+randomUUID().slice(0,8);
        const batch={at,id,token,cards:verified};
        const temp=join(folder,id+'.tmp');
        writeFileSync(temp,JSON.stringify(batch,null,2)+'\n',{flag:'wx'});
        renameSync(temp,join(folder,id+'.json'));
        reply(201,batch);
      } catch(e) {
        if(e instanceof SyntaxError||e instanceof TypeError) return reply(400,{error:'Проверьте решения и комментарии.'});
        reply(500,{error:'Не удалось прочитать или записать партию на диске.'});
      }
    });
  }}],
});
await server.listen();
server.printUrls();
