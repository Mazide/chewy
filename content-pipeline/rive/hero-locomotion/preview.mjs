// Development only. One local Rive scene, one writer, one frame in flight.
// Accept numeric controls only. The client cannot supply CLI commands or paths.
import {commandClock,crossing,endFrame} from './travel.mjs';
import {createServer} from 'node:http';
import {spawn} from 'node:child_process';
import {createInterface} from 'node:readline';
import {mkdtempSync,readFileSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';

const folder=mkdtempSync(join(tmpdir(),'chewy-motion-'));
const frame=join(folder,'preview.png');
const cwd=fileURLToPath(new URL('.',import.meta.url));
const player=spawn(process.env.RIVE_CLI||'rive',['.','--commands','--scale=0.36'],{
  cwd,stdio:['pipe','pipe','pipe']
});
const limits={view:2,gait:2,outfit:3,hat:4,heading:100,travelX:crossing(endFrame()).travelX,travelY:370};
let pending=null;
const tick=commandClock();
const server=createServer((req,res)=>{
  const origin=req.headers.origin;
  if(!['http://localhost:6006','http://127.0.0.1:6006'].includes(origin)||
    req.headers.host!=='127.0.0.1:6017'||req.method!=='GET'){
    res.writeHead(403).end();return;
  }
  res.setHeader('Access-Control-Allow-Origin',origin);
  res.setHeader('Cache-Control','no-store');
  const url=new URL(req.url,'http://127.0.0.1:6017');
  if(url.pathname!=='/frame'){res.writeHead(404).end();return;}
  if(pending){res.writeHead(429).end();return;}
  const values={};
  for(const [key,max] of Object.entries({...limits,frames:12})){
    const value=Number(url.searchParams.get(key));
    if(!Number.isInteger(value)||value<0||value>max){res.writeHead(400).end();return;}
    values[key]=value;
  }
  const {frames,...controls}=values;
  const commands=tick(controls,Math.max(1,frames));
  commands.push('screenshot '+frame);
  pending=res;
  player.stdin.write(commands.join('\n')+'\n');
});
createInterface({input:player.stdout}).on('line',line=>{
  if(!pending)return;
  if(line.startsWith('err ')){console.error(line);pending.writeHead(500).end();pending=null;}
  else if(line.startsWith('ok screenshot')){
    pending.writeHead(200,{'Content-Type':'image/png'}).end(readFileSync(frame));
    pending=null;
  }
});
player.stderr.on('data',line=>{if(!line.toString().includes('wrote '))process.stderr.write(line);});
player.on('error',error=>{console.error(error.message);process.exit(1);});
player.on('exit',code=>process.exit(code??1));
process.on('exit',()=>{player.kill();rmSync(folder,{force:true,recursive:true});});
for(const signal of ['SIGTERM','SIGINT'])process.on(signal,()=>process.exit(0));
server.listen(6017,'127.0.0.1',()=>console.log('Rive preview on 127.0.0.1:6017'));
