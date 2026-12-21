"use strict";
// Layout probes only. Never written to the game or used for practice.
const samples = ['б[а]гаж','б[а]лкон','б[а]лет','б[а]р[а]бан','б[а]ссейн','б[е]рёза','б[е]реста','б[е]седа','б[и]бл[и]отека','б[и]лет','б[и]нокль','б[о]гатство','б[о]лото','б[о]тинки','б[у]львар','б[а]нан','б[а]рьер','б[а]тарея','б[и]ография','б[а]гажник','б[а]рхат','б[а]гровый','б[у]мага','б[и]сер'].map(s=>[s.replace(/[\[\]]/g,''),s.replace(/\[.\]/g,'_')]);
const W=1672, LH=941, PH=2270;
const LEAF=9, SPREAD=LEAF*2;
// In order of the journey. No initial, word or word mask is used to pick a drawing.
const brod=[
 {id:'bridge',title:'Из-под моста',form:'view',alt:'Лодка у опоры моста и дома Тихого Брода на другом берегу'},
 {id:'street',title:'Пустая улица',form:'view',alt:'Пустая улица с колодцем, колесом у плетня и чернилами в колее'},
 {id:'inn',title:'У таверны',form:'view',alt:'Закрытая дверь таверны, бочонок и ступени под фонарём'},
 {id:'lamp',title:'Фонарь',form:'object',alt:'Уличный фонарь на кованом крюке. Внутри горит свеча'},
 {id:'sign',title:'Вывеска',form:'object',alt:'Чернильная клякса скрыла вторую букву на вывеске таверны'},
 {id:'inkling',title:'Кляксёныш',form:'study',alt:'Кляксёныш с прищуренными глазами и завитком чернил'},
 {id:'mira',title:'Мира',form:'study',alt:'Мира смотрит на кусочек угля в своей руке'}
];
function placeSketches(pages){
 const available=pages.filter(page=>page.offset%SPREAD===0);
 const n=Math.min(available.length,brod.length);
 // Close opening views, with progressively wider pauses between encounters.
 const rhythm=[0,1,3,5,7,10,12];
 let last=-1;
 for(let i=0;i<n;i++){
  const preferred=Math.round((available.length-1)*rhythm[i]/13);
  last=Math.min(available.length-(n-i),Math.max(last+1,preferred));
  available[last].sketch=i;
 }
}
function groups(entries,portrait){
 const db=new Map();
 for(const entry of entries){
  const key=entry[0][0].toUpperCase();
  if(!db.has(key)) db.set(key,[]);
  db.get(key).push(entry);
 }
 const tabs=[],pages=[], limit=portrait?LEAF:SPREAD;
 for(const letter of Array.from(db.keys()).sort((a,b)=>a.localeCompare(b,'ru'))){
  const words=db.get(letter).sort((a,b)=>a[0].localeCompare(b[0],'ru'));
  const total=Math.ceil(words.length/limit);
  tabs.push({letter, index:pages.length});
  for(let i=0;i<total;i++) pages.push({letter,index:i,offset:i*limit,total,sketch:-1,words:words.slice(i*limit,(i+1)*limit)});
 }
 placeSketches(pages);
 return {tabs,pages,limit};
}
function grad(ctx,x,y,u,v,colors){
 const g=ctx.createLinearGradient(x,y,u,v);
 colors.forEach((s,i)=>g.addColorStop(i/(colors.length-1),s));return g;
}
function ribbon(c,x,y,width,h,active,label,side){
 c.save();c.translate(x,y);
 const w=width, b=h*.5;
 c.save();if(side){c.translate(w,0);c.scale(-1,1)}
 c.beginPath();c.moveTo(w,0);c.lineTo(w,h);c.lineTo(22,h);c.quadraticCurveTo(10,h,1,b);c.quadraticCurveTo(10,0,22,0);c.closePath();
 c.shadowColor='#080509bd';c.shadowBlur=10;c.shadowOffsetY=6;
 c.fillStyle=grad(c,0,0,0,h,active?['#ffe28f','#eca933','#c98932','#ffda7a']:['#3a526e','#1a3456','#10223d','#071325']);
 c.fill();c.shadowColor='transparent';
 c.lineWidth=2.2;c.strokeStyle=active?'#ffe191':'#ab8154';c.stroke();
 c.save();c.translate(w*.053,h*.08);c.scale(.91,.84);
 c.strokeStyle=active?'#915025':'#dfc291ab';c.lineWidth=1.5;c.setLineDash([6,5]);c.stroke();c.restore();
 c.restore();
 c.font='700 '+Math.min(h*.72,w*.5)+'px Chronic,serif';c.textAlign='center';c.textBaseline='middle';
 c.shadowColor=active?'#ffdc84':'#000';c.shadowOffsetY=2;c.shadowBlur=2;c.fillStyle=active?'#512404':'#ffe6ad';
 c.fillText(label,w*(side?.45:.55),b+h*.04);c.restore();
}
// Fixed baselines: the word number alone selects its leaf and row.
function layoutWords(c,words,portrait){
 const size=portrait?119:56;
 const first=portrait?476:263;
 const step=portrait?166:62;
 c.save();
 c.font='400 '+size+'px Chronic,serif';
 const rows=words.map(([word,mask],i)=>{
  const right=i>=LEAF,slot=i%LEAF;
  const x=portrait?306:right?924:231,y=first+slot*step;
  const max=portrait?1060:546;
  const value=word[0].toUpperCase()+word.slice(1);
  const widths=Array.from(value,ch=>c.measureText(ch).width);
  const advance=widths.reduce((sum,w)=>sum+w,0);
  return {value,mask,slot,right,x,y,size,widths,width:Math.min(max,advance),sx:Math.min(1,max/advance)};
 });
 c.restore();
 return rows;
}
function drawEntries(c,rows){
 for(const {x,y,size,sx,value,mask,widths} of rows){
  c.save();
  c.translate(x,y);c.scale(sx,1);
  c.font='400 '+size+'px Chronic,serif';c.textAlign='left';c.textBaseline='alphabetic';
  c.lineJoin='round';
  let at=0;
  for(let i=0;i<value.length;i++){
   const red=mask[i]==='_';
   c.fillStyle=red?'#a3190d':'#341a0c';c.strokeStyle=c.fillStyle;
   c.lineWidth=size*(red ? .019 : .015);
   c.strokeText(value[i],at,0);c.fillText(value[i],at,0);at+=widths[i];
  }
  c.restore();
 }
}
function arrow(c,x,y,dir,zoom){
 c.save();c.translate(x,y);c.scale(dir*zoom,zoom);
 c.beginPath();c.moveTo(-26,-3);c.lineTo(10,-3);c.lineTo(4,-13);c.lineTo(30,0);c.lineTo(4,13);c.lineTo(10,3);c.lineTo(-26,3);c.closePath();c.fillStyle='#522707';c.fill();c.restore();
}
// Keep the art under the writing. On busy pages, give the lines more
// room by moving the whole drawing towards the foot and outer margin.
function layoutArt(entry,img,portrait,count=0){
 const view=entry.form==='view',prop=entry.form==='object';
 let cx,cy,width,height;
 if(portrait){
  if(view){
   width=count>6?1016:1124;height=460;cx=1430-width/2;
   cy=count>6?1716:1660;
  }else if(count>3){
   width=884;height=884;cx=981;cy=1460;
  }else{
   cx=885;cy=prop?1504:1390;
   width=prop?1030:1060;height=prop?752:1040;
  }
 }else if(view){
  if(count>2){
   // The inn sign needs to stay left of the ribbon.
   cx=entry.id==='inn'?874:922;cy=581;width=1166;height=454;
  }else{
   cx=836;cy=528;width=1314;height=486;
  }
 }else if(count>LEAF){
  if(prop){cx=1263;cy=562;width=462;height=478}
  else {cx=1294;cy=601;width=420;height=420}
 }else{
  cx=1174;cy=498;
  width=prop?562:586;height=prop?474:550;
 }
 const scale=Math.min(width/img.width,height/img.height);
 const w=img.width*scale,h=img.height*scale;
 return {x:cx-w/2,y:cy-h/2,w,h};
}
// One ink weight across the entire sketch. No clipping, blur or erasing
// between letters. Measure intersecting text in equivalent line lengths.
function drawSketch(c,img,{x,y,w,h},rows){
 let overlap=0;
 for(const line of rows){
  const dx=Math.max(0,Math.min(x+w,line.x+line.width)-Math.max(x,line.x));
  const dy=Math.max(0,Math.min(y+h,line.y+.24*line.size)-Math.max(y,line.y-.84*line.size));
  overlap+=dx*dy/(line.width*line.size*1.08);
 }
 c.save();
 c.imageSmoothingEnabled=true;c.imageSmoothingQuality='high';
 c.globalCompositeOperation='multiply';
 c.globalAlpha=Math.max(.34,.84/(1+.25*overlap));
 c.drawImage(img,x,y,w,h);
 c.restore();
}
function render(c,paper,ink,model,pageIndex,portrait,sketch=model.pages[pageIndex].sketch){
 const H=portrait?PH:LH, page=model.pages[pageIndex], {letter,index,total,words}=page;
 const zones=[];
 const arrowY=H-(portrait?213:112),arrowHalfHeight=portrait?99:55;
 c.save();c.scale(c.canvas.width/W,c.canvas.height/H);
 if(!portrait) c.drawImage(paper,0,0,W,H);
 else{
  // Preserve the outer cover and paper edges in single-page mode.
  const strip=(sx,sw,dx,dw)=>{
   c.drawImage(paper,sx,0,sw,268,dx,0,dw,377);
   c.drawImage(paper,sx,268,sw,584,dx,377,dw,H-519);
   c.drawImage(paper,sx,852,sw,89,dx,H-142,dw,142);
  };
  strip(0,177,0,222);strip(177,570,222,1030);strip(paper.width-330,330,1252,420);
 }
 const rows=layoutWords(c,words,portrait);
 const entry=brod[sketch];
 if(entry&&ink[sketch]){
  const img=ink[sketch],box=layoutArt(entry,img,portrait,rows.length);
  drawSketch(c,img,box,rows);
  // Keep the entire page-turn strip available for navigation.
  const tapHeight=Math.min(box.h,arrowY-arrowHalfHeight-box.y);
  zones.push({...box,h:tapHeight,name:'Увеличить рисунок «'+entry.title+'»',drawing:true});
 }
 const mid=Math.ceil(model.tabs.length/2);
 const tabTop=portrait?230:98, span=H-2*tabTop;
 const step=span/mid, h=step*.66;
 model.tabs.forEach(({letter:key,index:target},i)=>{
  const right=i>=mid,active=letter===key;
  const w=(portrait?191:112)+(active?(portrait?27:16):0);
  const x=right?W-(portrait?219:141):(portrait?219:141)-w;
  const y=tabTop+(i%mid)*step+(step-h)/2;
  ribbon(c,x,y,w,h,active,key,right);
  zones.push({name:'Буква '+key,x:right?W-(portrait?229:158):0,y:y-(step-h)/2,w:portrait?229:158,h:step,target,active});
 });
 const close=portrait?147:67;
 c.save();c.translate(W-close*.57,close*.57);c.scale(close/65,close/65);
 c.fillStyle=grad(c,0,-24,0,24,['#5a4224','#30231c','#17131a']);
 c.strokeStyle='#e7b463';c.lineWidth=2.6;c.beginPath();c.roundRect(-26,-26,52,52,6);c.fill();c.stroke();
 c.lineWidth=5;c.strokeStyle='#ffda86';c.beginPath();c.moveTo(-12,-12);c.lineTo(12,12);c.moveTo(-12,12);c.lineTo(12,-12);c.stroke();c.restore();
 zones.push({name:'В главное меню',x:W-tabTop,y:0,w:tabTop,h:tabTop,close:true});
 const px=portrait?337:255, headingSize=portrait?256:157;
 c.textAlign='left';c.textBaseline='alphabetic';
 c.font='700 '+headingSize+'px Chronic,serif';c.fillStyle=grad(c,0,60,0,portrait?338:182,['#861609','#bc210d','#931008']);
 c.fillText(letter,px,portrait?332:168);
 if(total>1){
  const offset=c.measureText(letter).width;
  c.font='400 '+(portrait?67:39)+'px Chronic,serif';c.fillStyle='#784421';
  c.fillText((index+1)+' / '+total,px+offset+headingSize*.26,portrait?303:161);
 }
 drawEntries(c,rows);
 for(const dir of [-1,1]){
  const target=pageIndex+dir;
  if(target<0||target>=model.pages.length)continue;
  const x=dir<0?(portrait?380:235):W-(portrait?380:235);
  arrow(c,x,arrowY,dir,portrait?2.45:.92);
  zones.push({name:dir<0?'Предыдущая страница':'Следующая страница',x:x-(portrait?135:68),y:arrowY-arrowHalfHeight,w:portrait?270:136,h:arrowHalfHeight*2,target});
 }
 c.restore();
 return zones;
}
