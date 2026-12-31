<!DOCTYPE html><html lang="tr"><head><meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>Mırtı TV</title>
<script src="https://cdn.jsdelivr.net/npm/hls.js@1"></script>
<script src="https://cdn.jsdelivr.net/npm/mpegts.js@1.7.3/dist/mpegts.min.js"></script>
<script src="https://cdn.jsdelivr.net/npm/dashjs@4/dist/dash.all.min.js"></script>
<script src="https://cdn.jsdelivr.net/npm/shaka-player@4/dist/shaka-player.compiled.js"></script>
<style>
*{box-sizing:border-box}html,body{height:100%;margin:0;overflow:hidden}
body{font-family:Arial;background:#0b0f17;color:#fff;display:flex;flex-direction:column;height:100dvh}
header{padding:8px 12px;background:#111827;display:flex;gap:10px;align-items:center;flex:none}
h1{font-size:18px;margin:0;white-space:nowrap}#q{flex:1;min-width:100px;padding:9px;border-radius:8px;border:0;display:none}
nav,#groups{display:flex;gap:6px;padding:7px 10px;overflow-x:auto;background:#0f172a;flex:none;scrollbar-width:none}
button{padding:8px 13px;border:0;border-radius:20px;background:#1f2937;color:#fff;cursor:pointer;white-space:nowrap}
button.on{background:#e11d48}#groups button{font-size:13px;padding:6px 11px}#groups button.on{background:#f59e0b;color:#000}
#groupRow{display:flex;align-items:center;background:#0f172a;flex:none}
#groups{flex:1;min-width:0;scroll-behavior:smooth}.arrow{flex:none;font-size:20px;padding:8px 12px;margin:0 4px;background:#e11d48}
main{flex:1;min-height:0;display:grid;grid-template-columns:minmax(0,1.2fr) minmax(0,1fr);gap:10px;padding:8px 10px}
#left{min-height:0;display:flex;flex-direction:column;align-items:center}
#screen{position:relative;width:100%;flex:none;display:flex}
#v,#radioImg{width:100%;height:auto;aspect-ratio:16/9;background:#000;border-radius:10px;object-fit:contain}
#radioImg{display:none;object-fit:cover}
#loading{display:none;position:absolute;inset:0;align-items:center;justify-content:center;flex-direction:column;gap:10px;background:#0008;font-size:18px;z-index:3}
.spin{width:46px;height:46px;border:5px solid #fff3;border-top-color:#e11d48;border-radius:50%;animation:s 1s linear infinite}
@keyframes s{to{transform:rotate(360deg)}}
#controls{display:none;width:100%;gap:8px;align-items:center;padding:8px 0 2px}
#controls button{font-size:18px;padding:9px 16px}#controls input{flex:1}
#now{padding:6px;text-align:center}
#depg{margin:0;padding-left:18px;overflow-y:auto;min-height:0;font-size:14px;color:#d1d5db}
#list{overflow-y:auto;min-height:0;display:grid;grid-template-columns:repeat(auto-fill,minmax(140px,1fr));gap:9px;align-content:start}
.card{background:#1f2937;border-radius:10px;padding:9px;cursor:pointer;text-align:center}
.card img{width:100%;height:58px;object-fit:contain;background:#fff;border-radius:6px}
.card b{display:block;margin-top:7px;font-size:14px}.card small{color:#9ca3af;display:block}
.epg{color:#fbbf24!important}.fav{float:right;background:none;padding:0}
@media(max-width:800px){
 main{grid-template-columns:1fr;grid-template-rows:auto 1fr;padding:0;gap:0}
 #left{width:100%}
 #v,#radioImg{border-radius:0}
 #now{font-size:14px;padding:4px}
 #depg{font-size:13px}
 #list{padding:8px;grid-template-columns:repeat(3,1fr);gap:7px}
 .card{padding:7px}.card img{height:44px}.card b{font-size:12px}
 header{padding:6px 10px}h1{font-size:16px}
}
@media(max-width:800px) and (orientation:landscape){
 main{grid-template-columns:minmax(0,1.6fr) minmax(0,1fr);grid-template-rows:1fr}
 #list{grid-template-columns:repeat(2,1fr)}
}
</style></head><body>
<header><h1>📺 Mırtı TV</h1><input id="q" placeholder="Ara: film, dizi..."><span style="flex:1"></span><button onclick="load()">Yenile</button></header>
<nav id="cats"></nav>
<div id="groupRow"><button class="arrow" onclick="scrollGroups(-1)">◀</button><div id="groups"></div><button class="arrow" onclick="scrollGroups(1)">▶</button></div>
<main><section id="left">
<div id="screen">
<video id="v" controls playsinline autoplay muted loop src="https://raw.githubusercontent.com/canahmetdogan-rgb/Tv/main/info.mp4"></video>
<img id="radioImg" src="https://i.imgur.com/qXVln0D.jpeg">
<div id="loading"><div class="spin"></div>Yükleniyor...</div></div>
<div id="controls"><button id="btnPlay" onclick="togglePlay()">⏸</button>
<button onclick="stopRadio()">⏹ Stop</button><span>🔊</span>
<input type="range" min="0" max="100" value="100" oninput="setVol(this.value)"></div>
<div id="now">Kanal seç, oynasın</div><ul id="depg"></ul>
</section><section id="list"></section></main>
<script>
const M3U_URL="https://raw.githubusercontent.com/canahmetdogan-rgb/Tv/refs/heads/main/68.m3u";
const PROXY="https://tv.canahmetdogan.workers.dev/?url=";
const INFO="https://raw.githubusercontent.com/canahmetdogan-rgb/Tv/main/info.mp4";
let all=[],epg={},epgByName={},cat="CANLI",group="HEPSİ",hls=null,mpeg=null,dash=null,shaka=null,cur=null;
let favs=JSON.parse(localStorage.getItem("favs")||"[]");
const CATS=["CANLI","FİLM","DİZİ","RADYO","FAVORİ"];
const up=s=>(s||"").toUpperCase().replaceAll("İ","I").replaceAll("ı","I");
const $=id=>document.getElementById(id);
const prox=u=>u.startsWith("http://")?PROXY+encodeURIComponent(u):u;
function getCat(line,g){let G=up(g);
 if(/radio\s*=\s*"(true|1)"/i.test(line))return"RADYO";
 if(G.includes("DIZI"))return"DİZİ";
 if(G.includes("FILM"))return"FİLM";
 return"CANLI"}
function attr(l,k){let m=l.match(new RegExp(k+'="([^"]*)"'));return m?m[1]:""}
async function load(){
 try{let r=await fetch(M3U_URL+"?t="+Date.now(),{cache:"no-store"});
  if(!r.ok)throw new Error("HTTP "+r.status);
  let lines=(await r.text()).split(/\r?\n/),epgUrl="",list=[];
  for(let i=0;i<lines.length;i++){let l=lines[i].trim();
   if(l.startsWith("#EXTM3U"))epgUrl=attr(l,"url-tvg")||attr(l,"x-tvg-url");
   if(l.startsWith("#EXTINF")){
    let idx=l.lastIndexOf('",');
    let name=idx>=0?l.substring(idx+2).trim():l.substring(l.indexOf(",")+1).trim();
    let url="";
    for(let j=i+1;j<lines.length&&j<i+6;j++){let u=lines[j].trim();
     if(u.startsWith("http")){url=u;break}if(u.startsWith("#EXTINF"))break}
    if(url){let g=attr(l,"group-title")||"GRUPSUZ";
     list.push({name,url,group:g,logo:attr(l,"tvg-logo"),id:attr(l,"tvg-id").toLowerCase(),tvgName:attr(l,"tvg-name"),cat:getCat(l,g)})}}}
  all=list;group="HEPSİ";
  let c=x=>all.filter(e=>e.cat==x).length;
  drawCats();drawGroups();draw();
  if(epgUrl)loadEpg(epgUrl.split(",")[0].trim());
 }catch(e){$("now").textContent="HATA: "+e.message}}
function parseDate(s){let m=s.trim().match(/^(\d{14})\s*([+-]\d{4})?/);if(!m)return new Date();
 let d=m[1],dt=Date.UTC(+d.slice(0,4),+d.slice(4,6)-1,+d.slice(6,8),+d.slice(8,10),+d.slice(10,12),+d.slice(12,14));
 if(m[2]){let sg=m[2][0]=="-"?-1:1;dt-=sg*((+m[2].slice(1,3))*60+(+m[2].slice(3,5)))*60000}
 return new Date(dt)}
function normName(s){return up(s).replaceAll("Ğ","G").replaceAll("Ü","U").replaceAll("Ş","S").replaceAll("Ö","O").replaceAll("Ç","C")
 .replace(/\(.*?\)|\[.*?\]/g," ").replace(/\b(HD|SD|FHD|UHD|4K|HEVC|YEDEK|CANLI|YOUTUBE)\b/g," ").replace(/[^A-Z0-9]/g,"")}
function epgFor(ch){if(ch.id&&epg[ch.id])return epg[ch.id];
 let n=normName(ch.tvgName||ch.name);if(epgByName[n])return epgByName[n];
 let n2=normName(ch.name);if(epgByName[n2])return epgByName[n2];
 if(epgByName[n2+"TV"])return epgByName[n2+"TV"];
 if(n2.endsWith("TV")&&epgByName[n2.slice(0,-2)])return epgByName[n2.slice(0,-2)];
 return[]}
async function loadEpg(url){try{
 let doc=new DOMParser().parseFromString(await (await fetch(url)).text(),"text/xml");
 epg={};epgByName={};
 doc.querySelectorAll("channel").forEach(ch=>{let id=(ch.getAttribute("id")||"").toLowerCase();
  epgByName[normName(id)]=id;
  ch.querySelectorAll("display-name").forEach(d=>epgByName[normName(d.textContent)]=id)});
 doc.querySelectorAll("programme").forEach(e=>{let id=(e.getAttribute("channel")||"").toLowerCase();
  (epg[id]=epg[id]||[]).push({title:e.querySelector("title")?.textContent||"",
   start:parseDate(e.getAttribute("start")||""),stop:parseDate(e.getAttribute("stop")||"")})});
 for(let k in epgByName)epgByName[k]=epg[epgByName[k]]||[];
 draw()}catch(e){}}
function nowProg(ch){let n=new Date();return epgFor(ch).find(p=>n>p.start&&n<p.stop)}
function showLoading(on){$("loading").style.display=on?"flex":"none"}
function scrollGroups(d){$("groups").scrollBy({left:d*350,behavior:"smooth"})}
function playInfo(){stopMain();let v=$("v");v.muted=true;v.loop=true;v.src=INFO;v.play().catch(()=>{})}
function setCat(c){cat=c;group="HEPSİ";showLoading(false);
 $("q").style.display=(c=="FİLM"||c=="DİZİ")?"block":"none";
 if(c!="FİLM"&&c!="DİZİ")$("q").value="";
 if(c=="RADYO"){stopMain();$("v").style.display="none";$("radioImg").style.display="block";
  $("controls").style.display="flex";$("now").textContent="📻 Radyo seç, çalsın";$("depg").innerHTML=""}
 else{$("radioImg").style.display="none";$("v").style.display="block";
  $("controls").style.display="none";$("now").textContent="Seç, oynasın";$("depg").innerHTML="";playInfo()}
 drawCats();drawGroups();draw()}
function drawCats(){$("cats").innerHTML=CATS.map(c=>
 `<button class="${c==cat?'on':''}" onclick="setCat('${c}')">${c} (${c=='FAVORİ'?favs.length:all.filter(e=>e.cat==c).length})</button>`).join("")}
function drawGroups(){
 let gs=["HEPSİ",...new Set(all.filter(e=>cat=="FAVORİ"?favs.includes(e.url):e.cat==cat).map(e=>e.group))];
 $("groups").innerHTML=gs.map(g=>
 `<button class="${g==group?'on':''}" data-g="${g.replace(/"/g,"&quot;")}" onclick="group=this.dataset.g;drawGroups();draw()">${g}</button>`).join("")}
function draw(){let q=up($("q").value);
 let items=all.filter(e=>(cat=="FAVORİ"?favs.includes(e.url):e.cat==cat)&&(group=="HEPSİ"||e.group==group)&&(!q||up(e.name).includes(q)||up(e.group).includes(q)));
 $("list").innerHTML=items.slice(0,800).map(e=>{let p=nowProg(e);
  return `<div class="card" onclick="play(${all.indexOf(e)})">
  <button class="fav" onclick="event.stopPropagation();toggleFav(${all.indexOf(e)})">${favs.includes(e.url)?"⭐":"☆"}</button>
  ${e.logo?`<img src="${e.logo}" loading="lazy" onerror="this.style.display='none'">`:"📺"}
  <b>${e.name}</b><small>${e.group}</small>${p?`<small class="epg">▶ ${p.title}</small>`:""}</div>`}).join("")||"İçerik yok"}
function toggleFav(i){let u=all[i].url;favs=favs.includes(u)?favs.filter(x=>x!=u):[...favs,u];
 localStorage.setItem("favs",JSON.stringify(favs));drawCats();draw()}
function stopMain(){let v=$("v");v.pause();
 if(hls){hls.destroy();hls=null}if(mpeg){try{mpeg.destroy()}catch(e){}mpeg=null}
 if(dash){try{dash.reset()}catch(e){}dash=null}if(shaka){try{shaka.destroy()}catch(e){}shaka=null}
 v.removeAttribute("src");v.load();showLoading(false)}
function togglePlay(){let v=$("v");
 if(v.paused){v.play().catch(()=>{});$("btnPlay").textContent="⏸"}
 else{v.pause();$("btnPlay").textContent="▶"}}
function stopRadio(){stopMain();$("btnPlay").textContent="▶";$("now").textContent="📻 Durduruldu"}
function setVol(x){$("v").volume=x/100;$("v").muted=x==0}
function play(i){cur=all[i];let v=$("v");
 let u=cur.url.replace("http://1066.7382164.xyz:80/movie/turgut.batur/6T36S34wGG",
                       "https://izle.canahmetdogan.workers.dev");
 let low=u.toLowerCase().split("?")[0];
 v.muted=false;v.loop=false;
 if(cur.cat=="RADYO"){$("v").style.display="none";$("radioImg").style.display="block";$("controls").style.display="flex"}
 else{$("radioImg").style.display="none";$("v").style.display="block";$("controls").style.display="none"}
 $("btnPlay").textContent="⏸";
 $("now").textContent=(cur.cat=="RADYO"?"📻 ":"")+cur.name+" | "+cur.group;
 let list=epgFor(cur).filter(p=>p.stop>new Date()).slice(0,2);
 $("depg").innerHTML=list.map((p,i)=>
  `<li><b style="color:#fbbf24">${i==0?"▶ Şimdi":"⏭ Sonra"} ${String(p.start.getHours()).padStart(2,"0")}:${String(p.start.getMinutes()).padStart(2,"0")}</b> ${p.title}</li>`).join("");
 stopMain();showLoading(true);
 if(cur.cat=="RADYO"&&!low.includes(".m3u8")&&!low.endsWith(".mpd")){
  v.src=prox(u);v.play().catch(()=>{showLoading(false);$("now").textContent="⚠ Açılamadı: radyo yayını"});return}
 let triedNative=false;
 let fail=m=>{
  if(!triedNative){triedNative=true;if(hls){hls.destroy();hls=null}
   v.src=prox(u);v.play().catch(()=>{showLoading(false);$("now").textContent="⚠ Açılamadı: "+m});return}
  showLoading(false);$("now").textContent="⚠ Açılamadı: "+m};
 if(low.endsWith(".mpd")){
  if(window.shaka&&shaka.Player.isBrowserSupported()){shaka=new shaka.Player();shaka.attach(v);
   shaka.load(prox(u)).then(()=>v.play().catch(()=>{})).catch(()=>fail("DASH açılamadı"));return}
  if(window.dashjs){dash=dashjs.MediaPlayer().create();dash.initialize(v,prox(u),true);return}}
 if((low.endsWith(".ts")||low.endsWith(".flv")||u.includes("extension=ts"))&&window.mpegts&&mpegts.isSupported()){
  let urls=[u,PROXY+encodeURIComponent(u)],ai=0; // once direkt (senin IP), olmazsa proxy
  let tryTs=()=>{if(mpeg){try{mpeg.destroy()}catch(e){}}
   mpeg=mpegts.createPlayer({type:low.endsWith(".flv")?"flv":"mpegts",isLive:true,url:urls[ai]});
   mpeg.attachMediaElement(v);mpeg.load();mpeg.play().catch(()=>{});
   mpeg.on(mpegts.Events.ERROR,(t,d)=>{ai++;
    if(ai<urls.length){$("now").textContent="Direkt olmadı, proxy deneniyor...";tryTs()}
    else fail("ts açılamadı ("+t+" "+d+")")})};
  tryTs();return}
 if((low.includes(".m3u8")||!/\.(mp4|mkv|avi|mp3|aac|m4a|ogg|webm)$/.test(low))&&window.Hls&&Hls.isSupported()){
  hls=new Hls();hls.loadSource(prox(u));hls.attachMedia(v);
  hls.on(Hls.Events.MANIFEST_PARSED,()=>v.play().catch(()=>{}));
  let triedProxy=u.startsWith("http://");
  hls.on(Hls.Events.ERROR,(e,d)=>{if(d.fatal){
   if(!triedProxy){triedProxy=true;hls.loadSource(PROXY+encodeURIComponent(u));hls.startLoad();return}
   fail("yayına ulaşılamıyor (CORS/http/link ölü)")}});return}
 v.src=prox(u);v.play().catch(()=>fail("format desteklenmiyor"))}
let vv=$("v");
vv.addEventListener("waiting",()=>{if(cur)showLoading(true)});
vv.addEventListener("playing",()=>showLoading(false));
vv.addEventListener("canplay",()=>showLoading(false));
vv.addEventListener("error",()=>showLoading(false));
$("q").oninput=draw;load();
</script></body></html>
