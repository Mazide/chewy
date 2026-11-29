const $ = id => document.getElementById(id);
const names = {'kettle-fire':'Чайник на крюке','vegetable-spit':'Овощи на вертеле','flatbread-hearth':'Лепёшка на камне','01-embers.png':'Угли','02-warming.png':'Малый огонь','03-ready.png':'Готово','tomato-bed':'Помидорная грядка','01-seedlings.png':'Рассада','02-blossoms.png':'Цветение','03-ripe.png':'Спелые помидоры'};
const decisions = {approve:'Принять',revise:'На доработку',select:'Взять за основу',drop:'Отложить'};
const title = name => names[name] || name.replace(/\.png$/,'').replace(/[-_]/g,' ');
const el = (tag,text) => {const node=document.createElement(tag);node.textContent=text;return node;};
let selected, batches = [], busy = false;
function notice(text,error=false){$('notice').textContent=text;$('notice').classList.toggle('error',error);}
function drawBatch(){
  $('batches').replaceChildren(); $('work').replaceChildren();
  for(const b of batches){
    const tab=el('button',title(b.id));tab.setAttribute('aria-pressed',String(b.id===selected));
    tab.onclick=()=>{if(!busy){selected=b.id;drawBatch();}};$('batches').append(tab);
  }
  const batch=batches.find(b=>b.id===selected);
  if(!batch){$('work').append(el('p','Сейчас на ревью нет партий.'));return;}
  const base='/camp-review-image/'+encodeURIComponent(batch.id);
  const heading=el('h2',batch.stages?'Три стадии':'Варианты дизайна');
  $('work').append(heading);
  if(batch.scene){const img=el('img','');img.src=base;img.alt='Сравнение всей партии';img.className='scene';$('work').append(img);}
  const form=el('form',''),grid=el('div','');grid.className='cards';form.append(grid);
  const key='chewy-review-'+batch.revision;
  let draft={};try{draft=JSON.parse(localStorage.getItem(key))||{};}catch{}
  const fields={};
  const values=()=>Object.fromEntries(Object.entries(fields).map(([file,{select,comment}])=>[file,{decision:select.value,note:comment.value}]));
  for(const file of batch.images){
    const card=$('card').content.firstElementChild.cloneNode(true);
    const link=card.querySelector('a'),img=card.querySelector('img'),select=card.querySelector('select'),comment=card.querySelector('textarea');
    link.href=base+'/'+encodeURIComponent(file);img.src=link.href;img.alt=title(file);
    card.querySelector('h3').textContent=title(file);
    select.add(new Option('Выбрать…',''));
    for(const option of batch.stages?['approve','revise']:['select','revise','drop'])select.add(new Option(decisions[option],option));
    select.value=draft[file]?.decision||'';comment.value=draft[file]?.note||'';
    comment.required=select.value==='revise';
    select.onchange=()=>{comment.required=select.value==='revise';};
    fields[file]={select,comment};grid.append(card);
  }
  form.oninput=()=>{localStorage.setItem(key,JSON.stringify(values()));};
  const send=el('button','Отправить партию');send.className='send';form.append(send);$('work').append(form);
  form.onsubmit=async event=>{
    event.preventDefault();if(busy)return;busy=true;send.disabled=true;$('refresh').disabled=true;
    try{
      const response=await fetch('/api/camp-reviews',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({id:batch.id,revision:batch.revision,cards:values()})});
      const result=await response.json();if(!response.ok)throw Error(result.error);
      localStorage.removeItem(key);await load();notice('Решения сохранены. '+destination(result.destination)+'.');
    }catch(error){notice(error.message,true);}finally{busy=false;send.disabled=false;$('refresh').disabled=false;}
  };
}
function destination(path){
  if(path.startsWith('camp-png-final/'))return 'Партия в финале';
  if(path.startsWith('in-progress/'))return 'Партия в работе';
  return 'Партия отложена';
}
async function load(){
  const response=await fetch('/api/camp-reviews');const data=await response.json();
  if(!response.ok)throw Error(data.error);
  batches=data.batches;if(!batches.some(b=>b.id===selected))selected=batches[0]?.id;
  drawBatch();const history=$('history');history.replaceChildren();
  if(data.history.length)history.append(el('h2','Отправленные партии'));
  for(const r of data.history){
    const row=el('details','');row.append(el('summary',title(r.id)+' · '+destination(r.destination)+' · '+new Date(r.at).toLocaleString('ru')));
    const list=el('ul','');for(const [file,v] of Object.entries(r.cards))list.append(el('li',title(file)+' — '+decisions[v.decision]+(v.note?' · '+v.note:'')));
    row.append(list);history.append(row);
  }
}
function refresh(){notice('');load().catch(e=>notice(e.message,true));}
$('refresh').onclick=refresh;refresh();
