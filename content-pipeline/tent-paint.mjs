const ink = '#24241b';
const tentColors={
  '#eb812d':'#df8c42','#efb96b':'#f0c58a','#453325':'#534030',
  '#855f3f':'#976b49','#81512c':'#76523c','#ac8056':'#d7a56e',
  '#a65a2b':'#985733','#ae7c4f':'#bd8851',
};
export const tentPaint = svg=>svg
  .replace(/stroke="#\w+"/g,'stroke="'+ink+'"')
  .replace(/stroke-width="([.\d]+)"/g,(_,n)=>'stroke-width="'+(+n*1.24).toFixed(2)+'"')
  .replace(/fill="(#[a-f0-9]+)"/gi,(_,c)=>'fill="'+(tentColors[c]??c)+'"');
