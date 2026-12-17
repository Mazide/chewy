import { createRoot } from 'react-dom/client';
import { useState, useEffect, useRef } from 'react';
import { motionSource } from '../src/core/StyleMotion.jsx';
import { groups, items, poses } from './items.js';
import './review.css';

const key='chewy.motion.review.v1';
const draft=()=>({token:crypto.randomUUID(),cards:{}});
const empty={decision:'',note:'',time:null};
function restore(){
  try{return JSON.parse(localStorage.getItem(key))||draft()}catch{return draft()}
}
async function request(body){
  const response=await fetch('/api/batches',body?{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body)}:{});
  const data=await response.json();
  if(!response.ok) throw Error(data.error);
  return data;
}
async function prepare(pose){
  const source=motionSource(pose.path);
  const hash=await crypto.subtle.digest('SHA-256',new TextEncoder().encode(source));
  const revision=Array.from(new Uint8Array(hash),n=>n.toString(16).padStart(2,'0')).join('');
  return {...pose,source,revision};
}
const start=()=>location.hash.slice(1);
const fmt=at=>new Date(at).toLocaleString('ru',{day:'numeric',month:'short',hour:'2-digit',minute:'2-digit'});
function Player({pose,clock,width}){
  const ref=useRef(null);
  useEffect(()=>{
    const obj=ref.current;
    let frame;
    const tick=()=>{
      const svg=obj.contentDocument?.documentElement;
      if(svg?.setCurrentTime){
        if(!svg.animationsPaused()) svg.pauseAnimations();
        svg.setCurrentTime(clock.current.time);
      }
      frame=requestAnimationFrame(tick);
    };
    tick();
    return ()=>cancelAnimationFrame(frame);
  },[clock,pose]);
  return <object ref={ref} type="image/svg+xml" aria-label={pose.label} style={{width}} data={pose.url} />;
}
function App({art,initial}){
  const [history,setHistory]=useState(initial);
  const [pending,setPending]=useState(restore);
  const [id,select]=useState(items.find(item=>item.id===start())?.id||'campfire');
  const [panel,show]=useState('');
  const [busy,setBusy]=useState(false);
  const [error,fail]=useState('');
  const [saved,save]=useState(false);
  const [playing,play]=useState(!matchMedia('(prefers-reduced-motion: reduce)').matches);
  const [rate,speed]=useState(1);
  const [actual,scale]=useState(false);
  const [dark,night]=useState(false);
  const [position,setPosition]=useState(0);
  const clock=useRef({time:0});
  const item=items.find(it=>it.id===id);
  const {cards}=pending;
  const list=Object.entries(cards).map(([path,card])=>({...art[path],...card}));
  const latest=path=>{
    for(const batch of history){
      const card=batch.cards.find(c=>c.path===path);
      if(card) return card;
    }
  };
  const stale=c=>c.revision!==art[c.path]?.revision;
  const invalid=c=>stale(c)||(c.decision==='revise'&&!c.note.trim());
  const blocked=list.some(invalid);
  const revise=list.filter(c=>c.decision==='revise').length;
  function update(next){
    setPending(next); save(false);fail('');
    try{localStorage.setItem(key,JSON.stringify(next))}catch{fail('Черновик не сохранён браузером. Оставьте вкладку открытой.')}
  }
  function edit(path,patch){
    const next={...cards};
    if(patch===null) delete next[path];
    else {
      const card={...empty,revision:art[path].revision,...cards[path],...patch};
      if(!card.decision&&card.note.trim()) card.decision='revise';
      if(!card.decision) delete next[path]; else next[path]=card;
    }
    update({token:crypto.randomUUID(),cards:next});
  }
  function seek(t){clock.current.time=t;setPosition(t)}
  function navigate(it,time=null){
    if(busy) return;
    select(it.id);location.hash=it.id;seek(time??0);show('');save(false);
    if(time!==null) play(false);
  }
  useEffect(()=>{
    let frame,previous=performance.now(),stamp=0;
    function tick(now){
      if(playing) clock.current.time=(clock.current.time+Math.min(100,now-previous)*rate/1000)%12;
      if(now-stamp>70){setPosition(clock.current.time);stamp=now}
      previous=now;frame=requestAnimationFrame(tick);
    }
    frame=requestAnimationFrame(tick);
    return ()=>cancelAnimationFrame(frame);
  },[playing,rate]);
  async function submit(){
    setBusy(true);fail('');
    try{
      const batch=await request({token:pending.token,previous:history[0]?.id??null,
        cards:list.map(({path,revision,decision,note,time})=>({path,revision,decision,note,time}))});
      setHistory([batch,...history.filter(b=>b.id!==batch.id)]);
      update(draft());save(true);show('history');
    }catch(e){fail(e.message)}finally{setBusy(false)}
  }
  function entry(c,editable){
    return <div className="entry" key={c.path}>
      <button onClick={()=>navigate(items.find(i=>i.poses.some(p=>p.path===c.path)),c.time)}>{c.name} · {c.label}</button>
      <strong className={c.decision}>{c.decision==='approve'?'Принято':'Правки'}</strong>
      {c.time!==null&&<small>{c.time.toFixed(1)} с</small>}
      {stale(c)&&<small>Версия изменилась</small>}<p>{c.note|| (invalid(c)&&editable?'Добавьте комментарий':'')}</p>
      {editable&&<button disabled={busy} onClick={()=>edit(c.path,null)}>Убрать</button>}
    </div>
  }
  return <div className="workshop">
    <header><b>chewy</b><span>Мастерская анимаций</span>
      <button onClick={()=>show('history')}>История</button>
      <button className="primary" onClick={()=>show('batch')}>Партия · {list.length}</button>
    </header>
    <aside>{Object.entries(groups).map(([slot,name])=><section key={slot}><h3>{name}</h3>
      {items.filter(it=>it.slot===slot).map(it=>{
        const n=it.poses.filter(p=>cards[p.path]).length;
        const changed=it.poses.some(p=>latest(p.path)&&stale(latest(p.path)));
        const done=it.poses.every(p=>latest(p.path)?.decision==='approve');
        const revise=it.poses.some(p=>latest(p.path)?.decision==='revise');
        return <button key={it.id} aria-current={it.id===id} onClick={()=>navigate(it)}>{it.name}
          <em>{n?n+'/'+it.poses.length:changed?'новое':revise?'правки':done?'✓':''}</em></button>
      })}</section>)}</aside>
    <main><div className="title"><h1>{item.name}</h1><span>{items.indexOf(item)+1} / {items.length}</span>
      <button onClick={()=>navigate(items[(items.indexOf(item)+1)%items.length])}>Дальше →</button></div>
      <div className="tools">
        <button className="primary" onClick={()=>play(!playing)}>{playing?'Ⅱ Пауза':'▶ Пуск'}</button>
        <button onClick={()=>{seek(0);play(true)}}>↺ Сначала</button>
        <select aria-label="Скорость" value={rate} onChange={e=>speed(+e.target.value)}>{[.25,.5,1,2].map(n=><option key={n} value={n}>{n}×</option>)}</select>
        <input aria-label="Позиция" type="range" min="0" max="12" step=".01" value={position} onChange={e=>{play(false);seek(+e.target.value)}}/>
        <output>{position.toFixed(1)} с</output>
        <button aria-pressed={actual} onClick={()=>scale(!actual)}>В игре</button>
        <button aria-pressed={dark} onClick={()=>night(!dark)}>Тёмный фон</button>
      </div>
      <div className="cards">{item.poses.map(({path,label,stage})=>{
        const pose=art[path],card=cards[path]||empty,last=latest(path);
        return <article key={path}><div className="caption"><small>0{stage+1}</small>{label}</div>
          <div className={dark?'preview dark':'preview'}><Player pose={pose} clock={clock} width={actual?item.width:'84%'}/></div>
          <div className="actions">
            {['approve','revise'].map((d,i)=><button key={d} className={d} aria-pressed={card.decision===d}
              onClick={()=>edit(path,card.decision===d&&!card.note?null:{decision:d})}>{i?'Правки':'✓ Принять'}</button>)}
          </div>
          <textarea aria-label={'Комментарий · '+label} maxLength={4000} placeholder="Что поправить в движении?" value={card.note} onChange={e=>edit(path,{note:e.target.value})}/>
          {cards[path]&&<button className="clear" onClick={()=>edit(path,null)}>Сбросить</button>}
          <button className="time" onClick={()=>{play(false);edit(path,{decision:card.decision||'revise',time:card.time===null?clock.current.time:null})}}>
            {card.time===null?'+ Отметить момент':card.time.toFixed(2)+' с ×'}</button>
          {cards[path]&&stale({...card,path})&&<button onClick={()=>edit(path,{revision:pose.revision})}>Обновить версию в черновике</button>}
          {last&&<details open={stale(last)}><summary>{stale(last)?'Новая версия':last.decision==='approve'?'Принято':'Запрошены правки'}</summary>{last.note}</details>}
        </article>
      })}</div>
      <footer><span>{list.length?'В партии '+list.length+' · Правок '+revise:'Комментарий добавит стадию в партию.'}<br/><small>Черновик сохраняется в этом браузере.</small></span>
        <button className="primary" onClick={()=>show('batch')}>Проверить партию →</button></footer>
      {error&&!panel&&<p role="alert">{error}</p>}
    </main>
    {panel&&<dialog ref={el=>{if(el&&!el.open)el.showModal()}} onCancel={e=>{e.preventDefault();if(!busy)show('')}}>
      <div className="title"><h2>{panel==='batch'?'Партия · '+list.length:'История партий'}</h2><button disabled={busy} onClick={()=>show('')}>Закрыть</button></div>
      {error&&<p role="alert">{error}</p>}
      {panel==='batch'?<>
        {!list.length&&<p>Выберите решение или напишите комментарий под рисунком.</p>}
        {list.map(c=>entry(c,true))}
        {blocked&&<p role="alert">Проверьте версии и добавьте описание каждой правки.</p>}
        <p>Партия сохранится в проекте. Чтобы начать работу, напишите в чат «разбери партию».</p>
        <button className="primary" disabled={busy||!list.length||blocked} onClick={submit}>Сохранить партию в проект</button>
      </>:<>
        {saved&&<p className="approve">Партия сохранена в проекте.</p>}
        {!history.length&&<p>Здесь появятся сохранённые партии.</p>}
        {history.map((b,i)=><details key={b.id} open={!i}><summary>№ {history.length-i} · {fmt(b.at)} · {b.cards.length} шт.</summary>{b.cards.map(c=>entry(c,false))}</details>)}
      </>}
    </dialog>}
  </div>
}
const root=createRoot(document.getElementById('root'));
async function boot(){
  const [initial,prepared]=await Promise.all([request(),Promise.all(poses.map(prepare))]);
  const art=Object.fromEntries(prepared.map(p=>{
    // Blob URLs keep SVG playback same-origin so the controls can seek without changing artwork.
    const raw=decodeURIComponent(p.source.slice(p.source.indexOf(',')+1));
    return [p.path,{...p,url:URL.createObjectURL(new Blob([raw],{type:'image/svg+xml'}))}];
  }));
  root.render(<App art={art} initial={initial}/>);
}
boot().catch(e=>root.render(<p>Не удалось открыть мастерскую. {e.message}</p>));
