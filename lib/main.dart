
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:xml/xml.dart';

const M3U_URL='https://raw.githubusercontent.com/canahmetdogan-rgb/Tv/refs/heads/main/68.m3u';

class Ch{String name,url,group,logo,id;Ch(this.name,this.url,this.group,this.logo,this.id);
 String get cat{var g=group.toUpperCase(),n=name.toUpperCase();
  if(g.contains('RADYO')||g.contains('RADIO'))return 'RADYO';
  if(g.contains('FILM')||g.contains('FİLM')||g.contains('SINEMA')||g.contains('SİNEMA'))return 'FİLM';
  if(g.contains('DIZI')||g.contains('DİZİ'))return 'DİZİ';
  return 'CANLI';}}
class Prog{String title,desc;DateTime start,stop;Prog(this.title,this.desc,this.start,this.stop);}

void main(){WidgetsFlutterBinding.ensureInitialized();MediaKit.ensureInitialized();
 SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft,DeviceOrientation.landscapeRight,DeviceOrientation.portraitUp]);
 runApp(const MaterialApp(debugShowCheckedModeBanner:false,home:Home()));}

class Home extends StatefulWidget{const Home({super.key});@override State<Home> createState()=>_Home();}
class _Home extends State<Home>{
 List<Ch> all=[];Map<String,List<Prog>> epg={};String cat='CANLI',q='',status='Yükleniyor...';
 final cats=['CANLI','FİLM','DİZİ','RADYO','TÜMÜ'];
 @override void initState(){super.initState();load();}
 String attr(String s,String k){var m=RegExp(k+r'="([^"]*)"').firstMatch(s);return m?.group(1)??'';}
 Future<void> load()async{
  try{
   var r=await http.get(Uri.parse(M3U_URL));var lines=utf8.decode(r.bodyBytes).split('\n');
   String? epgUrl;List<Ch> list=[];
   for(int i=0;i<lines.length;i++){var l=lines[i].trim();
    if(l.startsWith('#EXTM3U'))epgUrl=attr(l,'url-tvg').isNotEmpty?attr(l,'url-tvg'):attr(l,'x-tvg-url');
    if(l.startsWith('#EXTINF')){var name=l.split(',').last.trim();
     var url=i+1<lines.length?lines[i+1].trim():'';
     if(url.startsWith('http'))list.add(Ch(name,url,attr(l,'group-title'),attr(l,'tvg-logo'),attr(l,'tvg-id').toLowerCase()));}}
   setState((){all=list;status='${list.length} içerik';});
   if(epgUrl!=null&&epgUrl.isNotEmpty)loadEpg(epgUrl.split(',').first);
  }catch(e){setState(()=>status='Hata: $e');}
 }
 Future<void> loadEpg(String url)async{try{
  var r=await http.get(Uri.parse(url));var doc=XmlDocument.parse(utf8.decode(r.bodyBytes));
  DateTime p(String s){s=s.replaceAll(RegExp(r'[^0-9]'),'');return DateTime.utc(int.parse(s.substring(0,4)),int.parse(s.substring(4,6)),int.parse(s.substring(6,8)),int.parse(s.substring(8,10)),int.parse(s.substring(10,12))).toLocal();}
  for(var e in doc.findAllElements('programme')){
   var id=(e.getAttribute('channel')??'').toLowerCase();
   epg.putIfAbsent(id,()=>[]).add(Prog(e.findElements('title').firstOrNull?.innerText??'',e.findElements('desc').firstOrNull?.innerText??'',p(e.getAttribute('start')!),p(e.getAttribute('stop')!)));}
  setState((){});
 }catch(_){}}
 Prog? nowProg(Ch c){var now=DateTime.now();for(var p in epg[c.id]??[])if(now.isAfter(p.start)&&now.isBefore(p.stop))return p;return null;}

 @override Widget build(BuildContext c){
  var items=all.where((e)=>(cat=='TÜMÜ'||e.cat==cat)&&(q.isEmpty||e.name.toLowerCase().contains(q.toLowerCase())||e.group.toLowerCase().contains(q.toLowerCase()))).toList();
  // Dizi/Filmde grup = dizi adı gibi göster, arama kolay
  return Scaffold(backgroundColor:const Color(0xFF0B0F1A),
   appBar:AppBar(backgroundColor:Colors.black,title:Text('MIRTI68  •  $status'),actions:[
    IconButton(icon:const Icon(Icons.refresh),onPressed:load)]),
   body:Column(children:[
    Padding(padding:const EdgeInsets.all(10),child:TextField(
      style:const TextStyle(color:Colors.white),decoration:const InputDecoration(hintText:'Ara: kanal, film, dizi...',hintStyle:TextStyle(color:Colors.white54),prefixIcon:Icon(Icons.search,color:Colors.white),filled:true,fillColor:Colors.white10,border:OutlineInputBorder()),
      onChanged:(v)=>setState(()=>q=v))),
    SizedBox(height:52,child:ListView(scrollDirection:Axis.horizontal,children:cats.map((e)=>Padding(padding:const EdgeInsets.all(6),
      child:FocusableActionDetector(child:ElevatedButton(
        style:ElevatedButton.styleFrom(backgroundColor:cat==e?Colors.red:Colors.white12,foregroundColor:Colors.white),
        onPressed:()=>setState(()=>cat=e),child:Text(e,style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)))))).toList())),
    Expanded(child:items.isEmpty?const Center(child:CircularProgressIndicator()):
     GridView.builder(padding:const EdgeInsets.all(10),
      gridDelegate:const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent:220,childAspectRatio:.78,crossAxisSpacing:10,mainAxisSpacing:10),
      itemCount:items.length,itemBuilder:(_,i){var ch=items[i];var pr=nowProg(ch);
       return InkWell(focusColor:Colors.red.withOpacity(.4),borderRadius:BorderRadius.circular(12),
        onTap:()=>Navigator.push(c,MaterialPageRoute(builder:(_)=>Detail(ch:ch,epg:epg[ch.id]??[]))),
        child:Card(color:Colors.white10,child:Column(children:[
         Expanded(child:ch.logo.isNotEmpty?CachedNetworkImage(imageUrl:ch.logo,fit:BoxFit.contain,errorWidget:(_,__,___)=>const Icon(Icons.tv,size:60,color:Colors.white)):const Icon(Icons.tv,size:60,color:Colors.white)),
         Padding(padding:const EdgeInsets.all(6),child:Column(children:[
          Text(ch.name,maxLines:2,textAlign:TextAlign.center,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),
          Text(ch.group,maxLines:1,style:const TextStyle(color:Colors.white54,fontSize:11)),
          if(pr!=null)Text('▶ ${pr.title}',maxLines:1,style:const TextStyle(color:Colors.amber,fontSize:11)),
         ]))])));}))
   ]));
 }
}

class Detail extends StatefulWidget{final Ch ch;final List<Prog> epg;const Detail({super.key,required this.ch,required this.epg});@override State<Detail> createState()=>_Detail();}
class _Detail extends State<Detail>{
 String info='Bilgi aranıyor...',poster='';
 @override void initState(){super.initState();fetchInfo();}
 Future<void> fetchInfo()async{
  if(widget.ch.cat=='CANLI'||widget.ch.cat=='RADYO'){setState(()=>info=widget.epg.isEmpty?'EPG yok':'EPG aşağıda');return;}
  try{ // Ücretsiz, anahtarsız: TVMaze (dizi) + Wikipedia (film)
   var clean=widget.ch.name.replaceAll(RegExp(r'\(.*?\)|\[.*?\]|S\d+E\d+|\d+\.?\s*Bölüm',caseSensitive:false),'').trim();
   var r=await http.get(Uri.parse('https://api.tvmaze.com/search/shows?q=${Uri.encodeComponent(clean)}'));
   var j=jsonDecode(r.body);if(j is List&&j.isNotEmpty){var s=j[0]['show'];
    setState((){poster=s['image']?['original']??'';info='${s['name']} (${s['premiered']??''}) ⭐${s['rating']?['average']??''}\n${(s['summary']??'').replaceAll(RegExp(r'<[^>]*>'),'')}';});return;}
   var w=await http.get(Uri.parse('https://tr.wikipedia.org/api/rest_v1/page/summary/${Uri.encodeComponent(clean)}'));
   var wj=jsonDecode(w.body);setState((){poster=wj['thumbnail']?['source']??'';info=wj['extract']??'Bilgi bulunamadı';});
  }catch(_){setState(()=>info='Bilgi bulunamadı');}
 }
 @override Widget build(BuildContext c)=>Scaffold(backgroundColor:Colors.black,
  appBar:AppBar(backgroundColor:Colors.black,title:Text(widget.ch.name)),
  body:ListView(children:[
   if(poster.isNotEmpty)CachedNetworkImage(imageUrl:poster,height:320,fit:BoxFit.contain),
   if(widget.ch.logo.isNotEmpty&&poster.isEmpty)CachedNetworkImage(imageUrl:widget.ch.logo,height:180,fit:BoxFit.contain),
   Padding(padding:const EdgeInsets.all(16),child:Text(info,style:const TextStyle(color:Colors.white,fontSize:16))),
   Padding(padding:const EdgeInsets.symmetric(horizontal:16),child:ElevatedButton.icon(
     style:ElevatedButton.styleFrom(backgroundColor:Colors.red,padding:const EdgeInsets.all(18)),
     icon:const Icon(Icons.play_arrow,size:32),label:const Text('ŞİMDİ İZLE',style:TextStyle(fontSize:22)),
     onPressed:()=>Navigator.push(c,MaterialPageRoute(builder:(_)=>Play(ch:widget.ch))))),
   const Padding(padding:EdgeInsets.all(16),child:Text('EPG / Yayın Akışı',style:TextStyle(color:Colors.amber,fontSize:20,fontWeight:FontWeight.bold))),
   ...widget.epg.where((p)=>p.stop.isAfter(DateTime.now())).take(30).map((p)=>ListTile(
     title:Text('${p.start.hour.toString().padLeft(2,'0')}:${p.start.minute.toString().padLeft(2,'0')}  ${p.title}',style:const TextStyle(color:Colors.white)),
     subtitle:Text(p.desc,style:const TextStyle(color:Colors.white54)))),
  ]));
}

class Play extends StatefulWidget{final Ch ch;const Play({super.key,required this.ch});@override State<Play> createState()=>_Play();}
class _Play extends State<Play>{
 late final player=Player();late final controller=VideoController(player);
 @override void initState(){super.initState();
  // media_kit = mpv: m3u8, mp4, mkv, avi, ts, mp3, aac hepsi
  player.open(Media(widget.ch.url,httpHeaders:{'User-Agent':'Mozilla/5.0'}));
 }
 @override void dispose(){player.dispose();super.dispose();}
 @override Widget build(BuildContext c)=>Scaffold(backgroundColor:Colors.black,
  body:Stack(children:[
   Center(child:Video(controller:controller,controls:AdaptiveVideoControls)), // kumanda OK, dokunmatik, mouse
   Positioned(top:10,left:10,child:IconButton(icon:const Icon(Icons.arrow_back,color:Colors.white,size:32),onPressed:()=>Navigator.pop(c))),
   Positioned(top:16,left:60,right:20,child:Text(widget.ch.name,style:const TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.bold),overflow:TextOverflow.ellipsis)),
  ]));
}
main.dart
