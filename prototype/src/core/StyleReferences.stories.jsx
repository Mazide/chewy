import { outdoorArt } from './style-series';
import {transitionDuration} from './stage-transition';
import {stylePlate} from './chewy-style';
import { pets,petPath,controls,marks,maps,scenes } from './style-catalog';
import { StyleMotion, motionSource } from './StyleMotion';
import { CampBackdrop } from './CampBackdrop';
import { useEffect, useRef, useState } from 'react';
import { artUrl, collection, stageUrl } from './chewy-style';
import { CAMP_ART } from './camp-art';
import crops from '../../../content-pipeline/rive/camp-svg-idles/artboard-crops.json';
import bounds from './sandbox-image-bounds';
import basket from './previews/provisions-basket.png';
import './style-references.css';

export default {
  title: 'Мастерская/Эталоны стиля', id: 'style-references',
  parameters: { layout: 'fullscreen', controls: { disable: true } },
};

// Widths at 390 px in the hearth study. Other skins use the fitting gallery.
const widths = { tent: 254, campfire: 133, lantern: 35, daisies: 82 };
const camp = CAMP_ART.map(({ id, name, sceneWidth, poses }) => ({
  id, name, width: widths[id] ?? sceneWidth, src: `/camp-svg/${id}/${poses[2]}.svg`, crop: crops[id],
}));
const bag = bounds.backpack;
const items = [
  { id: 'hero', name: 'Чуви', width: 125, src: '/camp-svg/chewy/chewy.svg' },
  ...camp,
  { id: 'pet', name: 'Ёжик', width: 66, src: '/assets/variant-motion/hedgehog/poster.png' },
  ...Object.entries(pets).filter(([id])=>id!=='pet').map(([id,name])=>({
    id,name,width:66,src:'/assets/variant-motion/'+id+'/poster.png',
  })),
  { id:'map', name:'Карта', width:32, src:'/assets/sandbox/camp-v3-flat/map.png',crop:[bounds.map.x,bounds.map.y,bounds.map.width,bounds.map.height] },
  { id: 'bag', name: 'Рюкзак', width: 26, src: '/assets/sandbox/camp-v3-flat/backpack.png', crop: [bag.x, bag.y, bag.width, bag.height] },
  { id: 'basket', name: 'Корзинка · проба', width: 80, src: basket, crop: [233, 65, 1060, 927] },
];
const initial = ['hero', 'tent', 'campfire', 'daisies', 'lantern', 'pet'];
const key = 'chewy.style-references.v1';
function selection() {
  try {
    const saved = JSON.parse(localStorage.getItem(key));
    if (Array.isArray(saved)) return saved.filter(id => items.some(item => item.id === id));
  } catch { /* Storage can be disabled in an embedded preview. */ }
  return initial;
}

async function loadArt(item) {
  const img = new Image();
  let src = item.src;
  let crop = item.crop;
  if (crop && src.endsWith('.svg')) {
    const data = await (await fetch(src)).text();
    const svg = new DOMParser().parseFromString(data, 'image/svg+xml').documentElement;
    svg.setAttribute('viewBox', crop.join(' '));
    svg.setAttribute('width', crop[2]);
    svg.setAttribute('height', crop[3]);
    src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(new XMLSerializer().serializeToString(svg));
    crop = null;
  }
  img.src = src;
  await img.decode();
  const box = crop ?? [0, 0, img.naturalWidth, img.naturalHeight];
  return { ...item, img, box, height: item.width * box[3] / box[2] };
}

function paint(canvas, art, background, thumbnail = false) {
  const gap = 26;
  const rows = [];
  for (const item of art) {
    let row = rows.at(-1);
    if (!row || row.width + gap + item.width > 965) {
      row = { width: 0, height: 0, items: [] };
      rows.push(row);
    }
    row.width += (row.items.length ? gap : 0) + item.width;
    row.height = Math.max(row.height, item.height);
    row.items.push(item);
  }
  const w = thumbnail ? 160 : Math.max(340, ...rows.map(row => row.width + gap * 2));
  const h = thumbnail ? 104 : rows.reduce((total, row) => total + row.height + gap, gap);
  if (!thumbnail) canvas.style.width = w + 'px';
  canvas.width = Math.ceil(w * 2);
  canvas.height = Math.ceil(h * 2);
  const ctx = canvas.getContext('2d');
  ctx.scale(2, 2);
  ctx.imageSmoothingQuality = 'high';
  ctx.fillStyle = background;
  ctx.fillRect(0, 0, Math.ceil(w), Math.ceil(h));
  let y = gap;
  for (const row of rows) {
    y += row.height;
    let x = (w - row.width) / 2;
    for (const { img, box, width, height } of row.items) {
      const scale = thumbnail ? Math.min(140 / width, 92 / height) : 1;
      ctx.drawImage(img, ...box, thumbnail ? (w - width * scale) / 2 : x,
        thumbnail ? (h - height * scale) / 2 : y - height, width * scale, height * scale);
      x += width + gap;
    }
    y += gap;
  }
}

function styledItem(item) {
  if (item.id === 'hero') return item;
  if (item.id === 'map') return {...item,src:artUrl('icons/map'),crop:null};
  if (item.id === 'bag') return {...item,src:artUrl('icons/backpack'),crop:null};
  if (item.id in pets) return {...item,src:artUrl(petPath(item.id)),crop:null};
  const id = item.id === 'basket' ? 'provisions-basket' : item.id;
  const src = stageUrl(collection.find(piece => piece.id === id), 2);
  return { ...item, src, crop: null };
}

function References() {
  const [style, setStyle] = useState('v1');
  const [art, setArt] = useState([]);
  const [ids, setIds] = useState(selection);
  const [background, setBackground] = useState('#a1ab5b');
  const [error, setError] = useState(false);
  const sheet = useRef(null);
  useEffect(() => {
    let cancelled = false;
    setArt([]);
    setError(false);
    const sources = style === 'v1' ? items.map(styledItem) : items;
    Promise.all(sources.map(loadArt)).then(loaded => {
      if (!cancelled) setArt(loaded);
    }).catch(() => { if (!cancelled) setError(true); });
    return () => { cancelled = true; };
  }, [style]);
  useEffect(() => {
    if (art.length && ids.length) paint(sheet.current, ids.map(id => art.find(item => item.id === id)), background);
  }, [art, ids, background]);
  function update(next) {
    setIds(next);
    try { localStorage.setItem(key, JSON.stringify(next)); } catch { /* Keep in memory. */ }
  }
  function download() {
    const link = document.createElement('a');
    link.download = 'chewy-references.png';
    link.href = sheet.current.toDataURL();
    link.click();
  }
  return <main className="style-ref" lang="ru">
    <header><div><small>CHEWY　 /　 МАСТЕРСКАЯ</small><h1>Эталоны лагеря</h1></div>
      <div className="ref-tools">
        <select aria-label="Версия рисунков" value={style} onChange={e => setStyle(e.target.value)}>
          <option value="v1">Chewy v1</option><option value="old">Исходники</option>
        </select>
        <select aria-label="Фон листа" value={background} onChange={e => setBackground(e.target.value)}>
          <option value="#a1ab5b">На траве</option><option value="#f6efde">На бумаге</option><option value="#40554b">На тёмном</option>
        </select>
        <button onClick={() => update([...initial, 'basket'])}>Сравнить с корзинкой</button>
        <button onClick={() => update(initial)}>Исходный набор</button>
        <button disabled={!ids.length || !art.length} onClick={download}>Скачать PNG ↓</button>
      </div>
    </header>
    {error ? <p role="alert">Не удалось загрузить рисунки. Проверьте файлы лагеря.</p> : !art.length ? <p>Загружаю рисунки…</p> : <>
      <div className="ref-sheet" style={{ background }}>
        {ids.length ? <canvas ref={sheet} aria-label="Выбранные образцы в игровом масштабе" /> : <p>Выберите предметы ниже</p>}
      </div>
      <h2>Предметы <span>Выбрано {ids.length} из {art.length}</span></h2>
      <p>Нажмите на рисунок, чтобы добавить его на лист или убрать. На листе сохранены пропорции лагеря, в каталоге мелкие предметы увеличены.</p>
      <div className="ref-grid">{art.map(item => {
        const active = ids.includes(item.id);
        return <button key={item.id} aria-pressed={active} onClick={() => update(active ? ids.filter(id => id !== item.id) : [...ids, item.id])}>
          <canvas aria-hidden="true" ref={node => { if (node) paint(node, [item], 'transparent', true); }} />
          <span>{item.name}</span><b aria-hidden="true">{active ? '✓' : '+'}</b>
        </button>;
      })}</div>
    </>}
  </main>;
}
export const Set = { name: 'Собрать набор', render: () => <References /> };

function Comparison() {
  const [rows, setRows] = useState([]);
  const [background, setBackground] = useState('#a1ab5b');
  const [error, setError] = useState(false);
  const after = useRef(null);
  useEffect(() => {
    const original = initial.map(id => items.find(item => item.id === id));
    const revised = original.map(styledItem);
    Promise.all([original, revised].map(row => Promise.all(row.map(loadArt))))
      .then(setRows).catch(() => setError(true));
  }, []);
  return <main className="style-ref style-compare" lang="ru">
    <header><div><small>CHEWY　 /　 ART STYLE V1</small><h1>В стиле Чуви</h1></div>
      <div className="ref-tools">
        <select aria-label="Фон листа" value={background} onChange={e => setBackground(e.target.value)}>
          <option value="#a1ab5b">На траве</option><option value="#f6efde">На бумаге</option><option value="#40554b">На тёмном</option>
        </select>
        <button disabled={!rows.length} onClick={() => {
          const link = document.createElement('a');
          link.download = 'chewy-style-01.png';
          link.href = after.current.toDataURL();
          link.click();
        }}>Скачать пробу ↓</button>
      </div>
    </header>
    {error && <p role="alert">Не удалось загрузить образцы.</p>}
    {rows.map((row, index) => <figure key={index} style={{ background }}>
      <figcaption>{index ? 'Новая рисовка' : 'Исходники'}</figcaption>
      <canvas ref={node => {
        if (node) paint(node, row, background);
        if (index) after.current = node;
      }} aria-label={index ? 'Новые рисунки рядом с Чуви' : 'Исходные рисунки рядом с Чуви'} />
    </figure>)}
    {rows.length === 2 && <>
      <h2>Детали <span>Сверху исходник, снизу проба</span></h2>
      <div className="ref-pairs">{rows[0].slice(1).map(({ id, name }, i) =>
        <section key={id}><h3>{name}</h3>{rows.map((row, j) =>
          <canvas key={j} ref={node => { if (node) paint(node, [row[i+1]], background, true); }} />
        )}</section>)}</div>
    </>}
  </main>;
}
export const ComparisonSheet = { name: 'В стиле Чуви · до и после', render: () => <Comparison /> };


export const Series = {
  name: 'Стиль v1 · Все стадии',
  args: { background: '#a1ab5b' },
  argTypes: { background: { name: 'Фон', control: 'color' } },
  parameters: { controls: { disable: false } },
  render: ({ background }) => <main className="style-ref style-series" lang="ru">
    <header><div><small>CHEWY　 /　 ART STYLE V1</small><h1>Лагерь в течение дня</h1></div>
      <a href="?id=chewy--style-camp-v-1&viewMode=story">В лагерь →</a>
    </header>
    {collection.map(item =>
      <section key={item.id}>
        <h2>{item.name}</h2>
        <div className="series-row">{item.stages.map(([file, label], stage) =>
          <a key={file} href={stageUrl(item, stage)} download={item.id+'-'+file+'.svg'}>
            <div style={{ background }}><img src={stageUrl(item, stage)} alt={label}/></div>
            <span>{label}</span>
          </a>)}</div>
      </section>)}
  </main>,
};

const studies = import.meta.glob('../../../content-pipeline/art-review/in-progress/style-detail/*.svg', {
  eager: true, query: '?url', import: 'default',
});
const detailUrl = id => studies['../../../content-pipeline/art-review/in-progress/style-detail/' + id + '.svg'];
const studyNames = ['Оригинал', 'Первая проба', 'Новая адаптация'];
const simplified = import.meta.glob('../../../content-pipeline/art-review/in-progress/chewy-style/{pet,tent}.svg', {
  eager:true, query:'?url', import:'default',
});
function originalV1(item) {
  const src=simplified['../../../content-pipeline/art-review/in-progress/chewy-style/'+item.id+'.svg'];
  return src ? {...item,src,crop:null} : styledItem(item);
}
function DetailStudy() {
  const [rows, setRows] = useState([]);
  const [bg, setBg] = useState('#a1ab5b');
  const [scene, setScene] = useState(false);
  const [error, setError] = useState(false);
  useEffect(() => {
    const originals = ['tent', 'branch-hut', 'pet'].map(id => items.find(item => item.id === id));
    const adapted = originals.map(item => ({...item, src:detailUrl(item.id)}));
    Promise.all([originals, originals.map(originalV1), adapted].map(row =>
      Promise.all([items[0],...row].map(loadArt)))).then(setRows).catch(()=>setError(true));
  },[]);
  return <main className="style-ref detail-study" lang="ru">
    <header><div><small>CHEWY　 /　 РИСОВКА И ДЕТАЛИ</small><h1>Три версии рядом</h1></div>
      <div className="ref-tools">
        <select aria-label="Фон" value={bg} onChange={e=>setBg(e.target.value)}>
          <option value="#a1ab5b">На траве</option><option value="#f6efde">На бумаге</option><option value="#40554b">На тёмном</option>
        </select>
        <button aria-pressed={scene} onClick={()=>setScene(!scene)}>{scene?'Рассмотреть детали':'Сравнить с Чуви'}</button>
      </div>
    </header>
    {error && <p role="alert">Не удалось загрузить рисунки.</p>}
    {scene ? rows.map((row,i)=><section key={i}>
      <h2>{studyNames[i]}</h2><div className="ref-sheet" style={{background:bg}}>
        <canvas ref={el=>{if(el)paint(el,row,bg)}} aria-label={studyNames[i]}/>
      </div>
    </section>) : rows.length>0 && <div className="detail-grid">
      {studyNames.map(name=><h2 key={name}>{name}</h2>)}
      {rows[0].slice(1).map(({id,name},idx)=>rows.map((row,i)=>{
        const art=row[idx+1];
        return <figure key={id+i} style={{background:bg}}>
          <canvas aria-label={name+' · '+studyNames[i]} ref={el=>{
            if(!el)return;
            el.width=1080;el.height=630;
            const ctx=el.getContext('2d');
            const factor=Math.min(958/art.width,546/art.height);
            ctx.imageSmoothingQuality='high';
            ctx.drawImage(art.img,...art.box,(1080-art.width*factor)/2,(630-art.height*factor)/2,art.width*factor,art.height*factor);
          }}/>
        </figure>;
      }))}
    </div>}
  </main>;
}
export const Details = {name:'Детальная адаптация · три версии',render:()=><DetailStudy/>};

function HutStudy(){
  const [rows, setRows]=useState([]);
  const [bg,setBg]=useState('#a1ab5b');
  const [error,setError]=useState(false);
  useEffect(()=>{
    const hut=items.find(it=>it.id==='branch-hut');
    const options=[hut,...['autumn','grove'].map(id=>({...hut,crop:null,src:detailUrl(id)}))];
    Promise.all(options.map(option=>Promise.all([items[0],option,styledItem(items.find(it=>it.id==='pet'))].map(loadArt))))
      .then(setRows).catch(()=>setError(true));
  },[]);
  return <main lang="ru" className="style-ref detail-study">
    <header><div><small>CHEWY　 /　 ЖИЛЬЁ</small><h1>Шалаш из листьев</h1></div>
      <div className="ref-tools"><select aria-label="Фон" value={bg} onChange={e=>setBg(e.target.value)}>
        <option value="#a1ab5b">На траве</option><option value="#f6efde">На бумаге</option><option value="#40554b">На тёмном</option>
      </select></div>
    </header>
    {error && <p role="alert">Не удалось загрузить рисунки.</p>}
    <div className="detail-grid">
      {['1 · Оригинал','2 · Сухая листва','3 · Зелёная листва'].map(x=><h2 key={x}>{x}</h2>)}
      {rows.map(([,hut])=><figure key={hut.src} style={{background:bg}}>
        <canvas ref={el=>{
          if(!el)return;
          el.width=1040;el.height=780;
          el.getContext('2d').drawImage(hut.img,...hut.box,40,48,960,960*hut.height/hut.width);
        }} aria-label={hut.name}/>
      </figure>)}
      {rows.map(row=><figure key={row[1].src+'-camp'} style={{background:bg,overflow:'hidden'}}>
        <canvas ref={el=>{if(el){paint(el,row,bg);el.style.width='100%'}}} aria-label="Рядом с Чуви и ёжиком"/>
      </figure>)}
    </div>
  </main>;
}
export const HutOptions={name:'Шалаш · выбор листвы',render:()=><HutStudy/>};

function CampCollection() {
  const [stage, setStage] = useState(2);
  const [motion, setMotion] = useState(true);
  const [paper, setPaper] = useState(false);
  const tile = (id, name, path) => <a key={id} href={'http://127.0.0.1:6010/#'+id} target="_blank" rel="noreferrer" title="Оставить комментарий">
    <StyleMotion path={path} enabled={motion} label={name}/><span>{name}</span>
  </a>;
  return <main className="style-ref art-catalog" lang="ru" data-paper={paper}>
    <header><div><small>CHEWY　 /　 МАСТЕРСКАЯ</small><h1>Весь лагерь</h1></div>
      <div className="ref-tools">
        <select value={stage} onChange={e=>setStage(Number(e.target.value))} aria-label="Стадия">
          {['Начало дня','В процессе','Всё готово'].map((label,i)=><option value={i} key={i}>{label}</option>)}
        </select>
        <button onClick={()=>setPaper(!paper)}>{paper?'На траве':'На бумаге'}</button>
        <button onClick={()=>setMotion(!motion)}>{motion?'Пауза':'Оживить'}</button>
      </div>
    </header>
    <p><a href="/?path=/story/style-references--provisions" target="_top">Походные припасы</a> · <a href="/?path=/story/style-references--motion" target="_top">Все стадии в движении</a> · Нажми на рисунок, чтобы оставить комментарий. Выбери место в нижнем ряду, чтобы увидеть лагерь целиком.</p>
    <div className="art-tiles">
      <div className="art-hero"><img src="/camp-svg/chewy/chewy.svg" alt="Чуви"/><span>Чуви</span></div>
      {collection.map(item=>tile(item.id,item.name,item.id+'/'+item.stages[stage][0]))}
    </div>
    <div className="art-tiles art-pets">{Object.entries(pets).map(([id,name])=>tile(id,name,petPath(id)))}</div>
    <div className="art-tiles art-icons">{Object.entries(controls).map(([id,name])=>tile(id,name,'icons/'+id))}</div>
    <div className="art-tiles art-scenes">{Object.entries(scenes).map(([id,name])=>
      <a key={id} target="_top" href={'/?path=/story/chewy--style-camp-v-1&args=scene:'+id+';stage:'+stage+';phase:day'}>
        <CampBackdrop plateUrl={stylePlate} id={id} label={name} paused={!motion}/><span>{name}</span>
      </a>)}</div>
  </main>;
}
export const Catalog = {name:'Весь лагерь · общий лист',render:()=><CampCollection/>};

function IconSheet() {
  const drawings = Object.entries({...controls, ...marks}).map(([id, name]) =>
    ({ id, name, src: artUrl('icons/' + id) }));
  return <main className="icon-sheet" lang="ru">
    <header><h1>Значки</h1><span>Chewy v1 · 26 px</span></header>
    <section aria-label="Значки в интерфейсе">
      {['Меню', 'Бумага', 'Камера'].map(surface =>
        <div key={surface} aria-label={surface} role="group">
          {drawings.map(({id, name, src}) =>
            <img key={id} src={src} alt={name} title={id} width="26" height="26" />)}
        </div>)}
    </section>
    <header><h2>Все рисунки</h2><span>96 px</span></header>
    <div className="icon-grid">
      {drawings.map(({id, name, src}) => <figure key={id}>
        <img src={src} alt="" width="96" height="96" />
        <figcaption>{name}<span>{id}</span></figcaption>
      </figure>)}
    </div>
    {Object.entries(maps).map(([id,name]) => <div key={id} className="icon-map">
      <header><h2>{name}</h2><span>340 × 240 px</span></header>
      <img src={artUrl('maps/'+id)} alt={name} title={id} width="340" height="240" />
    </div>)}
  </main>;
}

export const Icons = { name:'Значки', render:() => <IconSheet /> };

function SourcePair({item,stage}) {
  const canvas = useRef(null);
  useEffect(()=>{
    let cancelled = false;
    const file = item.poses && item.id+'/'+item.poses[stage]+'.svg';
    const source = file ? {src:'/camp-svg/'+file,crop:crops[item.id]} : item;
    const updated = file ? {src:stageUrl(item,stage)} : styledItem(item);
    Promise.all([
      loadArt({...source,width:220}),
      loadArt({...updated,width:220}),
    ]).then(pair=>{
      if (cancelled) return;
      const ctx = canvas.current.getContext('2d');
      ctx.clearRect(0,0,1000,440);
      pair.forEach(({img,box,width,height},i)=>{
        const k = Math.min(2,356/height);
        ctx.drawImage(img,...box,250+i*500-width*k/2,368-height*k,width*k,height*k);
        ctx.font = '26px system-ui';
        ctx.fillStyle = '#675a45';
        ctx.textAlign = 'center';
        ctx.fillText(i?'В стиле Чуви':'Исходник',250+i*500,418);
      });
    });
    return ()=>{cancelled=true;};
  },[item,stage]);
  return <section><strong>{item.name}</strong><canvas ref={canvas} width="1000" height="440" style={{display:'block',width:'100%'}} /></section>;
}
function SourceReview() {
  const [stage,setStage] = useState(2);
  return <main className="style-ref" lang="ru">
    <header><h1>Исходники и новая рисовка</h1>
      <div className="ref-tools"><select aria-label="Стадия" value={stage} onChange={e=>setStage(Number(e.target.value))}>
        {['Начало дня','В процессе','Всё готово'].map((label,i)=><option value={i} key={i}>{label}</option>)}
      </select></div>
    </header>
    <div style={{display:'grid',gridTemplateColumns:'repeat(auto-fit,minmax(min(100%,420px),1fr))',gap:24,maxWidth:1100,margin:'auto'}}>
      {[...CAMP_ART,...items.filter(item=>item.id in pets || item.id==='bag' || item.id==='basket' || item.id==='map')].map(item=><SourcePair key={item.id} item={item} stage={stage}/>)}
    </div>
  </main>;
}
export const SourcePairs = {name:'Сравнение с исходниками',render:()=><SourceReview/>};

const fourSources = import.meta.glob('../../../content-pipeline/art-review/in-progress/style-four/*.svg',
  { eager:true, query:'?url', import:'default' });
function FourStudies() {
  const [grass,setGrass] = useState(false);
  const [small,setSmall] = useState(false);
  const [loaded,setLoaded] = useState([]);
  useEffect(()=>{
    const ids = ['branch-hut','kettle-fire','tomato-bed','rabbit'];
    Promise.all(ids.map(id=>loadArt(items.find(item=>item.id===id)))).then(setLoaded);
  },[]);
  return <main lang="ru" className="four-study" data-grass={grass} data-small={small}>
    <header><h1>Четыре пробы</h1><div className="ref-tools">
      <button onClick={()=>setSmall(!small)}>{small?'Увеличить':'В размере игры'}</button>
      <button onClick={()=>setGrass(!grass)}>{grass?'На бумаге':'На траве'}</button>
    </div></header>
    <div className="four-grid">{loaded.map(item=>
      <section key={item.id}>
        <h2>{item.name}</h2>
        <div className="four-pair" style={{'--size':item.width+'px'}}>
          <figure><img src={item.img.src} alt={item.name}/><figcaption>Исходник</figcaption></figure>
          <figure><img src={fourSources['../../../content-pipeline/art-review/in-progress/style-four/'+item.id+'.svg']} alt={item.name}/><figcaption>Новая версия</figcaption></figure>
          <figure><img src={items[0].src} alt="Чуви"/><figcaption>Чуви</figcaption></figure>
        </div>
      </section>)}</div>
  </main>;
}
export const Four = {name:'Четыре пробы',render:()=><FourStudies/>};

function MotionPlayer({path,label,playing,previous}){
  const ref=useRef(null);
  const [data,setData]=useState('');
  useEffect(()=>{
    const src=motionSource(path,previous);
    const url=URL.createObjectURL(new Blob([decodeURIComponent(src.slice(src.indexOf(',')+1))],{type:'image/svg+xml'}));
    setData(url);
    return ()=>URL.revokeObjectURL(url);
  },[path,previous]);
  const sync=()=>{
    const svg=ref.current?.contentDocument?.documentElement;
    if(svg?.pauseAnimations) playing?svg.unpauseAnimations():svg.pauseAnimations();
  };
  useEffect(sync,[playing]);
  return data && <object ref={ref} data={data} type="image/svg+xml" onLoad={sync} aria-label={label}/>;
}
function MotionSheet(){
  const [playing,setPlaying]=useState(!matchMedia('(prefers-reduced-motion: reduce)').matches);
  const [grass,setGrass]=useState(true);
  const rows=[...collection,...Object.entries(pets).map(([id,name])=>({id,name}))];
  return <main className="style-ref style-series motion-sheet" lang="ru">
    <header>
      <h1>Движение в лагере</h1>
      <div className="ref-tools">
        <button onClick={()=>setGrass(!grass)}>{grass?'На бумаге':'На траве'}</button>
        <button onClick={()=>setPlaying(!playing)}>{playing?'Пауза':'Оживить'}</button>
      </div>
    </header>
    <p><a href="/?path=/story/style-references--transitions" target="_top">Переходы между стадиями</a> · Нажми на рисунок, чтобы замедлить движение или отметить момент в мастерской.</p>
    {rows.map(({id,name,stages})=>
      <section key={id}>
        <h2>{name}</h2>
        <div className="series-row">{(stages||[[null,name]]).map(([file,label])=>{
          const path=file?id+'/'+file:petPath(id);
          return <a key={path} data-motion={path} href={'http://127.0.0.1:6010/#'+id} target="_blank" rel="noreferrer">
            <div style={{background:grass?'#a1ab5b':'#fffaf0'}}>
              <MotionPlayer path={path} label={label} playing={playing}/>
            </div><span>{label}</span>
          </a>;
        })}</div>
      </section>)}
  </main>;
}
export const Motion = {name:'Анимации · все стадии',render:()=><MotionSheet/>};

function TransitionSheet({series=collection}){
  const sheet=useRef(null);
  const time=useRef(0);
  const slider=useRef(null);
  const [playing,play]=useState(!matchMedia('(prefers-reduced-motion: reduce)').matches);
  const [slow,slowDown]=useState(false);
  const [paper,setPaper]=useState(false);
  const end=transitionDuration+.8;
  function seek(t){
    time.current=t;
    slider.current.value=t;
    for(const el of sheet.current.querySelectorAll('object')){
      const svg=el.contentDocument?.documentElement;
      if(svg?.setCurrentTime)svg.setCurrentTime(t);
    }
  }
  useEffect(()=>{
    if(!playing)return;
    let last=performance.now(),frame;
    function tick(now){
      seek((time.current+Math.min(80,now-last)*(slow?.0004:.001))%end);
      last=now;
      frame=requestAnimationFrame(tick);
    }
    frame=requestAnimationFrame(tick);
    return ()=>cancelAnimationFrame(frame);
  },[playing,slow]);
  return <main className="style-ref style-series motion-sheet stage-sheet" ref={sheet} lang="ru">
    <header>
      <h1>Переходы между стадиями</h1>
      <div className="ref-tools">
        <button onClick={()=>setPaper(!paper)}>{paper?'На траве':'На бумаге'}</button>
        <button aria-pressed={slow} onClick={()=>slowDown(!slow)}>{slow?'Обычная скорость':'Замедлить'}</button>
        <button onClick={()=>{seek(0);play(true)}}>Сначала</button>
        <button onClick={()=>play(!playing)}>{playing?'Пауза':'Смотреть'}</button>
      </div>
      <input ref={slider} aria-label="Время перехода" type="range" min="0" max={end} step=".01" defaultValue="0" onInput={e=>{play(false);seek(Number(e.currentTarget.value))}}/>
      <div className="transition-labels"><strong>1 → 2</strong><strong>2 → 3</strong></div>
    </header>
    {series.map(item=><section key={item.id}>
      <h2>{item.name}</h2>
      <div className="series-row">{[1,2].map(to=>{
        const path=i=>item.id+'/'+item.stages[i][0];
        return <article key={to} data-transition={path(to)}>
          <div style={{background:paper?'#fffaf0':'#abb972'}}>
            <MotionPlayer path={path(to)} previous={path(to-1)} label={item.name+' · '+item.stages[to][1]} playing={false}/>
          </div>
          <span>{item.stages[to-1][1]} → {item.stages[to][1]}</span>
        </article>;
      })}</div>
    </section>)}
  </main>;
}
export const Transitions={name:'Переходы между стадиями',render:()=><TransitionSheet/>};

const outdoorRefs={tipi:'tent',hammock:'branch-hut',strawberries:'tomato-bed',sunflowers:'daisies'};
function SkinSheet({series,metric,title,transitions,references}){
  const [compare,setCompare]=useState(false);
  const rows=compare?series.flatMap(item=>[collection.find(ref=>ref.id===references[item.id]),item]):series;
  const [paper,setPaper]=useState(true);
  const [motion,setMotion]=useState(true);
  return <main className="style-ref supplies-sheet" lang="ru">
    <header><div><small>CHEWY　 /　 {metric}</small><h1>{title}</h1></div>
      <div className="ref-tools">
        {references && <button aria-pressed={compare} onClick={()=>setCompare(!compare)}>{compare?'Скрыть эталоны':'Сравнить с эталонами'}</button>}
        <button onClick={()=>setPaper(!paper)}>{paper?'На траве':'На бумаге'}</button>
        <button onClick={()=>setMotion(!motion)}>{motion?'Пауза':'Оживить'}</button>
      </div>
    </header>
    <p><a href={'/?path=/story/style-references--'+transitions} target="_top">Переходы между стадиями</a> · Нажми на рисунок, чтобы увидеть эту стадию в лагере.</p>
    <div className="supply-table" data-paper={paper} data-compare={compare}>
      <b>Оформление</b><b>Начало дня</b><b>В процессе</b><b>Всё готово</b>
      {rows.map(({id,name,stages,slot,sceneWidth},index)=>
        <section key={id}><h2>{compare && index%2===0 && <small>Эталон<br/></small>}{name}</h2>
          {stages.map(([file,label],stage)=>
            <a key={file} style={compare?{'--camp-width':(widths[id]??({'branch-hut':191,'tomato-bed':82})[id]??sceneWidth)+'px'}:undefined}
              href={'/?path=/story/chewy--style-camp-v-1&args='+slot+':'+id+';stage:'+stage+';phase:day'} target="_top">
              <StyleMotion path={id+'/'+file} label={label} enabled={motion}/>
              <span>{label}</span>
            </a>)}
        </section>)}
    </div>
  </main>;
}
const supplies=collection.filter(item=>item.slot==='supplies');
export const Provisions={name:'Припасы · пять оформлений',render:()=><SkinSheet series={supplies} metric="ЖИРЫ" title="Походные припасы" transitions="supply-transitions"/>};

export const SupplyTransitions={name:'Припасы · переходы',render:()=><TransitionSheet series={supplies}/>};

export const Outdoor={name:'Жильё и растения · новые серии',render:()=>
  <SkinSheet references={outdoorRefs} series={outdoorArt} metric="ЖИЛЬЁ И РАСТЕНИЯ" title="Новые серии" transitions="outdoor-transitions"/>};
export const OutdoorTransitions={name:'Жильё и растения · переходы',render:()=><TransitionSheet series={outdoorArt}/>};
