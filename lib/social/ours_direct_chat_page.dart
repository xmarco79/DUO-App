import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:gal/gal.dart';
import 'package:public_file_saver/public_file_saver.dart';
import 'package:flutter/material.dart';
import 'package:image_background_remover/image_background_remover.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart' as emoji;
import 'package:google_fonts/google_fonts.dart';
import 'dart:ui' show ImageFilter;
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/ours_offline_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'ours_profile_page.dart';
import 'ours_music_page.dart';

final Future<void> _oursStickerModelReady=BackgroundRemover.instance.initializeOrt();

Future<List<Map<String,dynamic>>>? _oursAnimatedStickerCatalogFuture;
Future<List<Map<String,dynamic>>> _loadOursAnimatedStickerCatalog(){
 return _oursAnimatedStickerCatalogFuture??=()async{
  final raw=await rootBundle.loadString('assets/ours_stickers/animated/manifest.json');
  final decoded=jsonDecode(raw);
  if(decoded is! Map||decoded['stickers'] is! List)throw const FormatException('Invalid animated sticker catalogue');
  return (decoded['stickers'] as List).whereType<Map>().map((row)=>Map<String,dynamic>.from(row)).toList(growable:false);
 }();
}
const _navy=Color(0xFF10101C),_gold=Color(0xFFD9BC86),_lavender=Color(0xFFB9A2D5),_bucket='ours-direct-media';
class OursMessageFonts{static const names=<String>['Noto Sans Arabic','Cairo','Tajawal','Almarai','IBM Plex Sans Arabic','Alexandria','Readex Pro','Roboto','Inter','Nunito','Lato','Open Sans','Manrope','DM Sans'];}
class _ChatSkin{
 final String id,ar,en;final Color bg,mine,partner,accent;
 const _ChatSkin(this.id,this.ar,this.en,this.bg,this.mine,this.partner,this.accent);
}
const _skins=[
 _ChatSkin('ours','هوية OURS','OURS Signature',Color(0xFF10101C),Color(0xFF48316B),Color(0xFF29213D),Color(0xFFD9BC86)),
 _ChatSkin('sea','نسيم البحر','Sea Breeze',Color(0xFF071B2A),Color(0xFF087E9B),Color(0xFF123B53),Color(0xFF8BE7E1)),
 _ChatSkin('tropical','شاطئ استوائي','Tropical Shore',Color(0xFF09252B),Color(0xFF12A99A),Color(0xFF17515A),Color(0xFFFFD79A)),
 _ChatSkin('forest','الغابة الهادئة','Forest Calm',Color(0xFF0B1D17),Color(0xFF26835D),Color(0xFF1B4937),Color(0xFFB3E7B8)),
 _ChatSkin('wildflower','زهور برية','Wildflower',Color(0xFF21152A),Color(0xFFAD65B8),Color(0xFF4C3157),Color(0xFFE8B9F2)),
 _ChatSkin('love','حب','Love',Color(0xFF28121E),Color(0xFFBD4778),Color(0xFF57263D),Color(0xFFFFC4D8)),
 _ChatSkin('sakura','ساكورا','Sakura',Color(0xFF251624),Color(0xFFB968A1),Color(0xFF55364F),Color(0xFFFFD5E9)),
 _ChatSkin('sunset','غروب','Sunset Glow',Color(0xFF27151A),Color(0xFFD66A45),Color(0xFF5B342D),Color(0xFFFFD08A)),
 _ChatSkin('starlight','ضوء النجوم','Starlight',Color(0xFF0C1128),Color(0xFF536BD1),Color(0xFF28365E),Color(0xFFC4D4FF)),
 _ChatSkin('lavender','لافندر','Lavender Dream',Color(0xFF1B1529),Color(0xFF8067BD),Color(0xFF453653),Color(0xFFDCCBFF)),
 _ChatSkin('winter','شتاء','Winter Frost',Color(0xFF101D2B),Color(0xFF579BC8),Color(0xFF29465D),Color(0xFFD3F0FF)),
 _ChatSkin('coffee','قهوة','Coffee House',Color(0xFF211711),Color(0xFFAD754A),Color(0xFF563B2D),Color(0xFFE8C69D)),
 _ChatSkin('meadow','مرج','Meadow',Color(0xFF142019),Color(0xFF79A83C),Color(0xFF3E5932),Color(0xFFD9F49B)),
 _ChatSkin('aurora','شفق قطبي','Aurora',Color(0xFF0A1D27),Color(0xFF258F83),Color(0xFF204B5B),Color(0xFFB7FFE6)),
 _ChatSkin('clear_sky','سماء صافية','Clear Sky',Color(0xFF101F32),Color(0xFF4D91C9),Color(0xFF304F70),Color(0xFFCBEAFF)),
 _ChatSkin('violet_night','ليلة بنفسجية','Violet Night',Color(0xFF171329),Color(0xFF7652B8),Color(0xFF40345F),Color(0xFFE0CEFF)),
];


ui.TextDirection _oursMessageTextDirection(String text, ui.TextDirection fallback) {
 for (final rune in text.runes) {
  // Use the first strong character so mixed-language messages keep their
  // natural paragraph direction; digits and punctuation do not decide it.
  if ((rune >= 0x0600 && rune <= 0x08FF) ||
      (rune >= 0xFB50 && rune <= 0xFDFF) ||
      (rune >= 0xFE70 && rune <= 0xFEFF) ||
      (rune >= 0x1EE00 && rune <= 0x1EEFF) ||
      (rune >= 0x0590 && rune <= 0x05FF)) {
   return ui.TextDirection.rtl;
  }
  if ((rune >= 0x0041 && rune <= 0x005A) ||
      (rune >= 0x0061 && rune <= 0x007A) ||
      (rune >= 0x00C0 && rune <= 0x02AF) ||
      (rune >= 0x0370 && rune <= 0x052F)) {
   return ui.TextDirection.ltr;
  }
 }
 return fallback;
}

String _normalizeOursSkinId(String id){
 const aliases={'ocean':'sea','rose':'love','cosmos':'starlight','desert':'coffee','glacier':'winter','ember':'sunset','neon':'violet_night','mint':'meadow','candy':'wildflower','mono':'ours'};
 return aliases[id]??id;
}

String _oursMessageTimestamp(DateTime date,bool arabic){
 final now=DateTime.now(),today=DateUtils.dateOnly(now),day=DateUtils.dateOnly(date);
 final time=DateFormat('h:mm a',arabic?'ar':'en').format(date);
 if(day==today)return time;
 if(day==today.subtract(const Duration(days:1)))return '${arabic?'أمس':'Yesterday'} $time';
 return '${_oursDate(day,arabic,withYear:false)} $time';
}

Widget _oursTimeGapPill(String label,_ChatSkin skin,{double vertical=10})=>Padding(
 padding:EdgeInsets.symmetric(vertical:vertical),
 child:Center(child:Container(
  padding:const EdgeInsets.symmetric(horizontal:12,vertical:6),
  decoration:BoxDecoration(
   color:skin.partner.withValues(alpha:.76),
   borderRadius:BorderRadius.circular(16),
   border:Border.all(color:skin.accent.withValues(alpha:.14)),
  ),
  child:Text(label,style:TextStyle(
   color:skin.accent.withValues(alpha:.92),
   fontSize:10,
   fontWeight:FontWeight.w700,
  )),
 )),
);

String _oursDate(DateTime date,bool arabic,{bool withYear=true}){
 const months=['يناير','فبراير','مارس','أبريل','مايو','يونيو','يوليو','أغسطس','سبتمبر','أكتوبر','نوفمبر','ديسمبر'];
 if(arabic)return '${date.day} ${months[date.month-1]}${withYear?' ${date.year}':''}';
 return DateFormat(withYear?'MMM d, y':'MMM d').format(date);
}

class _ChatAtmospherePainter extends CustomPainter {
 final _ChatSkin skin;
 const _ChatAtmospherePainter(this.skin);

 @override
 void paint(Canvas canvas, Size size) {
  if(size.isEmpty)return;
  final rect=Offset.zero&size;
  final accent=skin.accent;
  final mid=Color.lerp(skin.bg,skin.partner,.42)!;
  canvas.drawRect(rect,Paint()..shader=LinearGradient(
   begin:Alignment.topLeft,end:Alignment.bottomRight,
   colors:[Color.lerp(skin.bg,accent,.12)!,mid,skin.bg],
   stops:const [0,.48,1],
  ).createShader(rect));

  void glow(Alignment center,double radius,Color color,double opacity){
   final c=Offset(size.width*(center.x+1)/2,size.height*(center.y+1)/2);
   canvas.drawCircle(c,size.width*radius,Paint()..shader=RadialGradient(
    colors:[color.withValues(alpha:opacity),color.withValues(alpha:0)],
   ).createShader(Rect.fromCircle(center:c,radius:size.width*radius)));
  }
  void dot(Offset p,double radius,double opacity){
   canvas.drawCircle(p,radius,Paint()..color=accent.withValues(alpha:opacity));
  }
  void heart(Offset c,double s,double opacity){
   final p=Path()..moveTo(c.dx,c.dy+s*.42)
    ..cubicTo(c.dx-s*.95,c.dy-s*.12,c.dx-s*.58,c.dy-s*.86,c.dx,c.dy-s*.38)
    ..cubicTo(c.dx+s*.58,c.dy-s*.86,c.dx+s*.95,c.dy-s*.12,c.dx,c.dy+s*.42)..close();
   canvas.drawPath(p,Paint()..color=accent.withValues(alpha:opacity));
  }
  void petal(Offset c,double s,double angle,double opacity){
   canvas.save();canvas.translate(c.dx,c.dy);canvas.rotate(angle);
   canvas.drawOval(Rect.fromCenter(center:Offset(0,-s*.55),width:s*.48,height:s),Paint()..color=accent.withValues(alpha:opacity));
   canvas.restore();
  }

  // Soft color blooms sit behind the conversation rather than competing with it.
  glow(const Alignment(-.9,-.95),.78,accent,.13);
  glow(const Alignment(.95,.92),.72,skin.mine,.10);
  glow(const Alignment(.15,-.05),.62,skin.partner,.075);

  // Instagram-DM-inspired theme motifs: small, sparse and mostly near the edges.
  switch(skin.id){
   case 'love':
    for(var i=0;i<9;i++){
     final x=size.width*((i*137+31)%997)/997;
     final y=size.height*((i*173+71)%991)/991;
     heart(Offset(x,y),size.width*(.012+(i%3)*.004),.10+(i%2)*.025);
    }
    break;
   case 'wildflower':
   case 'meadow':
   case 'lavender':
   case 'sakura':
    for(var i=0;i<13;i++){
     final x=size.width*((i*83+29)%997)/997;
     final y=size.height*((i*149+43)%991)/991;
     final s=size.width*(.009+(i%3)*.003);
     for(var k=0;k<4;k++)petal(Offset(x,y),s,k*math.pi/2,.10+(i%3)*.018);
     dot(Offset(x,y),s*.20,.16);
    }
    break;
   case 'starlight':
   case 'violet_night':
   case 'ours':
    for(var i=0;i<46;i++){
     final x=size.width*((i*71+19)%997)/997;
     final y=size.height*((i*137+53)%991)/991;
     dot(Offset(x,y),.65+(i%3)*.45,.10+(i%4)*.018);
    }
    break;
   case 'forest':
   case 'tropical':
    for(var i=0;i<11;i++){
     final x=size.width*((i*97+13)%997)/997;
     final y=size.height*((i*163+37)%991)/991;
     canvas.save();canvas.translate(x,y);canvas.rotate((i%5-2)*.28);
     final leaf=Path()..moveTo(0,0)
      ..quadraticBezierTo(size.width*.018,-size.width*.035,size.width*.052,-size.width*.012)
      ..quadraticBezierTo(size.width*.02,size.width*.014,0,0)..close();
     canvas.drawPath(leaf,Paint()..color=accent.withValues(alpha:.11));
     canvas.restore();
    }
    break;
   case 'sea':
   case 'clear_sky':
   case 'sunset':
   case 'aurora':
    for(var i=0;i<4;i++){
     final y=size.height*(.18+i*.20);
     final p=Path()..moveTo(-size.width*.05,y)
      ..quadraticBezierTo(size.width*.28,y-size.height*.025,size.width*.52,y)
      ..quadraticBezierTo(size.width*.78,y+size.height*.025,size.width*1.05,y-size.height*.005);
     canvas.drawPath(p,Paint()..color=accent.withValues(alpha:.075)..style=PaintingStyle.stroke..strokeWidth=1.2);
    }
    break;
   case 'winter':
    for(var i=0;i<12;i++){
     final x=size.width*((i*89+17)%997)/997;
     final y=size.height*((i*151+61)%991)/991;
     final c=Offset(x,y),r=size.width*(.006+(i%3)*.002);
     for(var k=0;k<3;k++){
      final a=k*math.pi/3;
      canvas.drawLine(Offset(c.dx-math.cos(a)*r,c.dy-math.sin(a)*r),Offset(c.dx+math.cos(a)*r,c.dy+math.sin(a)*r),Paint()..color=accent.withValues(alpha:.13)..strokeWidth=1);
     }
    }
    break;
   case 'coffee':
    for(var i=0;i<9;i++){
     final x=size.width*((i*113+47)%997)/997;
     final y=size.height*((i*157+23)%991)/991;
     canvas.drawOval(Rect.fromCenter(center:Offset(x,y),width:size.width*.012,height:size.width*.024),Paint()..color=accent.withValues(alpha:.09));
    }
    break;
  }

  // A restrained vignette keeps text and controls readable on every theme.
  canvas.drawRect(rect,Paint()..shader=LinearGradient(
   begin:Alignment.topCenter,end:Alignment.bottomCenter,
   colors:[Colors.black.withValues(alpha:.12),Colors.transparent,Colors.black.withValues(alpha:.16)],
   stops:const [0,.48,1],
  ).createShader(rect));
 }

 @override
 bool shouldRepaint(covariant _ChatAtmospherePainter oldDelegate)=>
  oldDelegate.skin.id!=skin.id;
}
class _MessageFocusHoleClipper extends CustomClipper<Path> {
 final Rect hole;
 const _MessageFocusHoleClipper(this.hole);
 @override
 Path getClip(Size size)=>Path()
  ..fillType=PathFillType.evenOdd
  ..addRect(Offset.zero&size)
  ..addRRect(RRect.fromRectAndRadius(hole, const Radius.circular(18)));
 @override
 bool shouldReclip(covariant _MessageFocusHoleClipper old)=>old.hole!=hole;
}

class _RoundedMediaMessageClipper extends CustomClipper<Path> {
 const _RoundedMediaMessageClipper();
 @override
 Path getClip(Size size)=>Path()..addRRect(RRect.fromRectAndRadius(Offset.zero&size,const Radius.circular(18)));
 @override
 bool shouldReclip(covariant _RoundedMediaMessageClipper oldClipper)=>false;
}

class _MediaMessageClipper extends CustomClipper<Path> {
 @override
 Path getClip(Size size) => Path()..addRect(Offset.zero & size);
 @override
 bool shouldReclip(covariant _MediaMessageClipper oldClipper) => false;
}

class _MessageBubbleClipper extends CustomClipper<Path> {
 const _MessageBubbleClipper();

 @override
 Path getClip(Size size) {
  if(size.isEmpty)return Path();
  final radius=math.min(22.0,math.min(size.height*.5,size.width*.5));
  return Path()..addRRect(RRect.fromRectAndRadius(
   Offset.zero&size,Radius.circular(radius),
  ));
 }

 @override
 bool shouldReclip(covariant _MessageBubbleClipper oldClipper)=>false;
}

class _OursUnifiedMessageSurface extends StatelessWidget {
 final _ChatSkin skin; final bool isMine,isVisual; final Widget child;
 const _OursUnifiedMessageSurface({required this.skin,required this.isMine,required this.child,this.isVisual=false});
 @override Widget build(BuildContext context){
  final base=isMine?skin.mine:skin.partner;
  final bubbleGradient=LinearGradient(
   begin:Alignment.topLeft,end:Alignment.bottomRight,
   colors:[
    Color.lerp(base,Colors.white,isMine ? .105 : .045)!.withValues(alpha:.99),
    base,
    Color.lerp(base,skin.bg,isMine ? .16 : .30)!.withValues(alpha:.99),
   ],
   stops:const [0,.48,1],
  );
  final content=Container(
   constraints:BoxConstraints(minWidth:0,maxWidth:MediaQuery.of(context).size.width*.75),
   padding:isVisual?EdgeInsets.zero:const EdgeInsets.fromLTRB(12,8,12,8),
   decoration:isVisual?BoxDecoration(
    borderRadius:BorderRadius.circular(16),
    border:Border.all(color:skin.accent.withValues(alpha:.30),width:.85),
   ):BoxDecoration(
    gradient:bubbleGradient,
    border:Border.all(
     color:isMine?skin.accent.withValues(alpha:.34):Colors.white.withValues(alpha:.095),
     width:isMine?1.0:.75,
    ),
   ),
   child:child,
  );
  return Padding(
   padding:const EdgeInsets.symmetric(vertical:.75),
   child:isVisual
    ?ClipRRect(borderRadius:BorderRadius.circular(16),child:content)
    :PhysicalShape(
      clipper:_MessageBubbleClipper(),
      color:Colors.transparent,
      elevation:3.6,
      shadowColor:(isMine?skin.accent:Colors.black).withValues(alpha:isMine ? .16 : .26),
      clipBehavior:Clip.antiAlias,
      child:content,
     ),
  );
 }
}

BoxDecoration _oursGlassPanelDecoration(_ChatSkin skin,{double radius=25})=>BoxDecoration(
 gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[
  Color.lerp(skin.partner,Colors.white,.035)!.withValues(alpha:.96),
  skin.bg.withValues(alpha:.94),
  Color.lerp(skin.partner,skin.bg,.48)!.withValues(alpha:.96),
 ],stops:const [0,.52,1]),
 borderRadius:BorderRadius.circular(radius),
 border:Border.all(color:skin.accent.withValues(alpha:.22),width:.85),
 boxShadow:[
  BoxShadow(color:Colors.black.withValues(alpha:.28),blurRadius:28,spreadRadius:-8,offset:const Offset(0,9)),
  BoxShadow(color:skin.accent.withValues(alpha:.055),blurRadius:18,spreadRadius:-5,offset:const Offset(0,-2)),
 ],
);

Widget _oursHeaderCircleButton({required IconData icon,required Color accent,required VoidCallback? onPressed,String? tooltip,double iconSize=19})=>Padding(
 padding:const EdgeInsets.symmetric(horizontal:2),
 child:Container(
  width:36,height:36,
  decoration:BoxDecoration(color:accent.withValues(alpha:.12),shape:BoxShape.circle,border:Border.all(color:accent.withValues(alpha:.27),width:.85)),
  child:IconButton(tooltip:tooltip,onPressed:onPressed,padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:36,height:36),icon:Icon(icon,color:accent,size:iconSize)),
 ),
);

Widget _oursAtmosphereDepth(_ChatSkin skin)=>DecoratedBox(decoration:BoxDecoration(
 gradient:RadialGradient(center:const Alignment(-.88,-.92),radius:1.18,colors:[skin.accent.withValues(alpha:.075),Colors.transparent],stops:const [0,.82]),
 ),child:DecoratedBox(decoration:BoxDecoration(
 gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[
  Colors.black.withValues(alpha:.10),Colors.transparent,Colors.transparent,Colors.black.withValues(alpha:.20),
 ],stops:const [0,.22,.72,1]),
 ),child:const SizedBox.expand()));

Widget _wallpaperStudioAction(BuildContext ctx,{required IconData icon,required String title,required String subtitle,required Color accent,required VoidCallback onTap,bool danger=false}) {
 return Material(color:Colors.transparent,child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(17),child:Container(
  padding:const EdgeInsets.symmetric(horizontal:13,vertical:12),
  decoration:BoxDecoration(color:accent.withValues(alpha:.075),borderRadius:BorderRadius.circular(17),border:Border.all(color:accent.withValues(alpha:.18))),
  child:Row(children:[
   Container(width:38,height:38,decoration:BoxDecoration(color:accent.withValues(alpha:.13),borderRadius:BorderRadius.circular(12)),child:Icon(icon,color:accent,size:20)),
   const SizedBox(width:11),
   Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(title,style:TextStyle(color:danger?accent:Colors.white,fontWeight:FontWeight.w800,fontSize:12)),
    const SizedBox(height:3),
    Text(subtitle,style:TextStyle(color:Colors.white.withValues(alpha:.55),fontSize:10))
   ])),
   Icon(Icons.chevron_right_rounded,color:accent.withValues(alpha:.7))
  ])
 )));
}

Future<Map<String,dynamic>?> _openOursWallpaperStudio({
 required BuildContext context,required _ChatSkin skin,required String Function(String,String) t,
 required String? currentPath,required String preferenceKey,required String filePrefix,
 required double currentOpacity,currentZoom,currentRotation,currentDim,currentOffsetX,currentOffsetY,
 List<Map<String,dynamic>> previewMessages=const [],String? currentUserId,String partnerName='',
}) async {
 final exists=currentPath!=null&&await File(currentPath).exists();
 final action=await showModalBottomSheet<String>(context:context,backgroundColor:Colors.transparent,isScrollControlled:true,
  builder:(ctx)=>SafeArea(child:Container(
   margin:const EdgeInsets.fromLTRB(10,0,10,10),padding:const EdgeInsets.fromLTRB(18,12,18,18),
   decoration:BoxDecoration(color:const Color(0xFF171326),borderRadius:BorderRadius.circular(28),border:Border.all(color:skin.accent.withValues(alpha:.28)),boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:.30),blurRadius:28,offset:const Offset(0,-5))]),
   child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Center(child:Container(width:38,height:4,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.42),borderRadius:BorderRadius.circular(8)))),
    const SizedBox(height:18),
    Row(children:[Container(width:44,height:44,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.13),borderRadius:BorderRadius.circular(15)),child:Icon(Icons.wallpaper_rounded,color:skin.accent,size:21)),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text(t('استوديو خلفية المحادثة','Chat wallpaper studio'),style:TextStyle(color:skin.accent,fontSize:17,fontWeight:FontWeight.w900)),
     Text(t('اصنع أجواء محادثتك الخاصة','Create your own conversation atmosphere'),style:TextStyle(color:Colors.white.withValues(alpha:.58),fontSize:11))
    ]))]),
    const SizedBox(height:16),
    Container(height:132,decoration:BoxDecoration(color:const Color(0xFF292338),borderRadius:BorderRadius.circular(20),border:Border.all(color:skin.accent.withValues(alpha:.18))),clipBehavior:Clip.antiAlias,child:Stack(fit:StackFit.expand,children:[
     if(exists)Image.file(File(currentPath!),fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox.shrink())
     else DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[skin.bg,skin.partner,skin.bg]))),
     DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withValues(alpha:.04),Colors.black.withValues(alpha:.72)]))),
     PositionedDirectional(start:12,bottom:12,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.circle,size:7,color:exists?skin.accent:Colors.white54),const SizedBox(width:6),Text(exists?t('الخلفية الحالية','Current wallpaper'):t('لا توجد خلفية مخصصة','No custom wallpaper'),style:const TextStyle(color:Colors.white,fontSize:11,fontWeight:FontWeight.w800))]),
      const SizedBox(height:3),Text(exists?t('معاينة مباشرة لمظهر المحادثة','Preview of your chat background'):t('اختر صورة لتخصيص المساحة','Choose an image to personalize your space'),style:TextStyle(color:Colors.white.withValues(alpha:.72),fontSize:10))
     ]))
    ])),
    const SizedBox(height:14),
    _wallpaperStudioAction(ctx,icon:Icons.add_photo_alternate_rounded,title:t('اختيار خلفية جديدة','Choose a new wallpaper'),subtitle:t('اختر صورة من جهازك وابدأ التخصيص','Pick an image and start customizing'),accent:skin.accent,onTap:()=>Navigator.pop(ctx,'new')),
    if(exists) ...[
     const SizedBox(height:9),
     _wallpaperStudioAction(ctx,icon:Icons.tune_rounded,title:t('تعديل الخلفية الحالية','Edit current wallpaper'),subtitle:t('تابع ضبط الموضع والسطوع والتكبير','Adjust position, brightness and zoom'),accent:skin.accent,onTap:()=>Navigator.pop(ctx,'edit')),
     const SizedBox(height:9),
     _wallpaperStudioAction(ctx,icon:Icons.delete_outline_rounded,title:t('إزالة الخلفية','Remove wallpaper'),subtitle:t('العودة إلى خلفية الثيم الأصلية','Restore the theme background'),accent:Colors.redAccent,onTap:()=>Navigator.pop(ctx,'remove'),danger:true),
    ],
   ])
  )));
 if(action==null)return null;
 final prefs=await SharedPreferences.getInstance();
 if(action=='remove'){
  await prefs.remove(preferenceKey);
  for(final key in ['opacity','zoom','rotation','dim','offset_x','offset_y']){await prefs.remove('${preferenceKey}_${key}');}
  if(currentPath!=null){try{final old=File(currentPath);if(await old.exists())await old.delete();}catch(_){}}
  return {'path':null,'opacity':.22,'zoom':1.0,'rotation':0.0,'dim':.55,'offset_x':0.0,'offset_y':0.0};
 }
 File? source;
 if(action=='new'){final picked=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:96,maxWidth:3200,maxHeight:3200);if(picked==null)return null;source=File(picked.path);}
 else if(exists){source=File(currentPath!);}
 if(source==null||!await source.exists())return null;
 var zoom=action=='edit'?currentZoom:1.0,rotation=action=='edit'?currentRotation:0.0,dim=action=='edit'?currentDim:.48,opacity=action=='edit'?currentOpacity:.22,offsetX=action=='edit'?currentOffsetX:0.0,offsetY=action=='edit'?currentOffsetY:0.0;
 var gestureZoom=zoom,gestureRotation=rotation;
 final saved=await showDialog<bool>(context:context,barrierDismissible:false,builder:(dialogContext)=>StatefulBuilder(builder:(ctx,setEditor)=>Dialog.fullscreen(
  backgroundColor:skin.bg,
  child:Stack(fit:StackFit.expand,children:[
   Positioned.fill(child:Transform.translate(offset:Offset(offsetX,offsetY),child:Transform.rotate(angle:rotation,child:Transform.scale(scale:zoom,child:Opacity(opacity:(.55+opacity).clamp(.55,1.0),child:Image.file(source!,fit:BoxFit.cover,errorBuilder:(_,__,___)=>ColoredBox(color:skin.bg))))))),
   Positioned.fill(child:ColoredBox(color:skin.bg.withValues(alpha:dim))),
   SafeArea(child:Column(children:[
    Padding(padding:const EdgeInsets.fromLTRB(16,10,16,8),child:Row(children:[
     IconButton(onPressed:()=>Navigator.pop(ctx,false),icon:const Icon(Icons.close_rounded,color:Colors.white)),
     Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(t('معاينة خلفيتك','Your wallpaper preview'),style:const TextStyle(color:Colors.white,fontSize:16,fontWeight:FontWeight.w900)),
      Text(t('شكل المحادثة قبل التطبيق','See how your chat will look'),style:TextStyle(color:Colors.white.withValues(alpha:.65),fontSize:10))
     ])),
     Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:6),decoration:BoxDecoration(color:skin.accent.withValues(alpha:.16),borderRadius:BorderRadius.circular(20),border:Border.all(color:skin.accent.withValues(alpha:.4))),child:Text(t('مباشر','LIVE'),style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w900)))
    ])),
    Expanded(child:Padding(padding:const EdgeInsets.fromLTRB(14,8,14,10),child:Column(children:[
     Expanded(child:previewMessages.isEmpty
      ?Column(mainAxisAlignment:MainAxisAlignment.center,children:[
       _oursWallpaperPreviewBubble(t('مرحبًا! هذه معاينة لشكل الرسائل على الخلفية.','Hello! This is how messages will look on your wallpaper.'),false,skin),
       const SizedBox(height:12),_oursWallpaperPreviewBubble(t('الخلفية صارت أجمل بكثير ✨','The chat looks better already ✨'),true,skin),
      ])
      :ListView.builder(reverse:true,itemCount:previewMessages.length.clamp(0,8).toInt(),itemBuilder:(context,index){
       final m=previewMessages[previewMessages.length-1-index];
       final mine=currentUserId!=null&&m['sender_id']==currentUserId;
       final type=(m['message_type']??'text').toString();
       final body=(m['body']??'').toString();
       final label=type=='image'?t('صورة','Photo'):type=='video'?t('مقطع فيديو','Video'):type=='audio'?t('رسالة صوتية','Voice message'):type=='sticker'?t('ملصق','Sticker'):body;
       return Align(alignment:mine?AlignmentDirectional.centerEnd:AlignmentDirectional.centerStart,child:Container(
        constraints:BoxConstraints(maxWidth:MediaQuery.of(context).size.width*.76),
        margin:const EdgeInsets.symmetric(vertical:5),
        padding:const EdgeInsets.symmetric(horizontal:13,vertical:10),
        decoration:BoxDecoration(color:mine?skin.mine.withValues(alpha:.96):skin.partner.withValues(alpha:.96),borderRadius:BorderRadius.circular(17),border:Border.all(color:(mine?skin.accent:_lavender).withValues(alpha:.35)),boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:.12),blurRadius:12)]),
        child:Text(label,maxLines:4,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:13,height:1.4))
       ));
      })),
     Row(crossAxisAlignment:CrossAxisAlignment.center,children:[
      IconButton(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,visualDensity:VisualDensity.standard,onPressed:null,tooltip:t('إرفاق صورة أو ملف أو ملصق','Attach photo, file or sticker'),icon:Icon(Icons.add_circle_outline_rounded,color:skin.accent,size:22)),
      Expanded(child:Container(
       padding:const EdgeInsets.symmetric(horizontal:14,vertical:12),
       decoration:BoxDecoration(color:skin.partner.withValues(alpha:.94),borderRadius:BorderRadius.circular(21),border:Border.all(color:skin.accent.withValues(alpha:.10),width:.7)),
       child:Text(t('اكتب رسالة…','Write a message…'),style:TextStyle(color:Colors.white.withValues(alpha:.6),fontSize:13,height:1.25)),
      )),
      IconButton(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,visualDensity:VisualDensity.standard,onPressed:null,tooltip:t('تسجيل صوتي','Record audio'),icon:Icon(Icons.mic_none_rounded,color:skin.accent,size:22)),
      IconButton.filled(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,visualDensity:VisualDensity.standard,onPressed:null,style:IconButton.styleFrom(backgroundColor:skin.accent,foregroundColor:skin.bg),icon:const Icon(Icons.send_rounded,size:20)),
     ])
    ]))),
    Container(
     constraints:BoxConstraints(maxHeight:MediaQuery.of(ctx).size.height*.48),
     decoration:BoxDecoration(color:const Color(0xFF171326).withValues(alpha:.97),borderRadius:const BorderRadius.vertical(top:Radius.circular(28)),border:Border(top:BorderSide(color:skin.accent.withValues(alpha:.35))),boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:.3),blurRadius:24,offset:const Offset(0,-8))]),
     child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(18,12,18,18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Center(child:Container(width:38,height:4,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.4),borderRadius:BorderRadius.circular(8)))),
      const SizedBox(height:12),
      Row(children:[Icon(Icons.tune_rounded,color:skin.accent),const SizedBox(width:8),Expanded(child:Text(t('ضبط الخلفية','Wallpaper controls'),style:TextStyle(color:skin.accent,fontSize:15,fontWeight:FontWeight.w900))),Text(t('اسحب الصورة لتحريكها','Drag photo to move'),style:const TextStyle(color:_lavender,fontSize:9))]),
      const SizedBox(height:8),
      ClipRRect(borderRadius:BorderRadius.circular(15),child:SizedBox(height:78,child:GestureDetector(
       onScaleStart:(d){gestureZoom=zoom;gestureRotation=rotation;},
       onScaleUpdate:(d)=>setEditor((){zoom=(gestureZoom*d.scale).clamp(1.0,3.2);rotation=gestureRotation+d.rotation;offsetX+=d.focalPointDelta.dx;offsetY+=d.focalPointDelta.dy;}),
       child:Stack(fit:StackFit.expand,children:[
        Transform.translate(offset:Offset(offsetX,offsetY),child:Transform.rotate(angle:rotation,child:Transform.scale(scale:zoom,child:Image.file(source!,fit:BoxFit.cover)))),
        ColoredBox(color:skin.bg.withValues(alpha:dim*.65)),
        Center(child:Text(t('اسحب هنا للتحريك والتكبير','Drag here to position and zoom'),style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w700)))
       ])
      ))),
      const SizedBox(height:10),
      _oursWallpaperSliderLabel(t('التكبير','Zoom'),'${zoom.toStringAsFixed(2)}×',skin),
      Slider(value:zoom,min:1,max:3.2,onChanged:(v)=>setEditor(()=>zoom=v),activeColor:skin.accent),
      _oursWallpaperSliderLabel(t('التعتيم','Dim'),'${(dim*100).round()}%',skin),
      Slider(value:dim,min:0,max:.85,onChanged:(v)=>setEditor(()=>dim=v),activeColor:skin.accent),
      _oursWallpaperSliderLabel(t('وضوح الصورة','Image clarity'),'${((.55+opacity)*100).round()}%',skin),
      Slider(value:opacity,min:.05,max:.45,onChanged:(v)=>setEditor(()=>opacity=v),activeColor:skin.accent),
      Row(children:[
       Expanded(child:OutlinedButton.icon(onPressed:()=>setEditor((){zoom=1;rotation=0;dim=.48;opacity=.22;offsetX=0;offsetY=0;gestureZoom=1;gestureRotation=0;}),icon:const Icon(Icons.restart_alt_rounded),label:Text(t('إعادة ضبط','Reset')))),
       const SizedBox(width:8),Expanded(child:OutlinedButton.icon(onPressed:()=>setEditor(()=>rotation=(rotation+math.pi/2)%(math.pi*2)),icon:const Icon(Icons.rotate_right_rounded),label:Text(t('تدوير 90°','Rotate 90°'))))
      ]),
      const SizedBox(height:8),
      SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:()=>Navigator.pop(ctx,true),style:FilledButton.styleFrom(backgroundColor:skin.accent,foregroundColor:skin.bg,padding:const EdgeInsets.symmetric(vertical:13)),icon:const Icon(Icons.check_rounded),label:Text(t('تطبيق الخلفية','Apply wallpaper'),style:const TextStyle(fontWeight:FontWeight.w900))))
     ]))
    )
   ])),
   Positioned.fill(child:IgnorePointer(child:GestureDetector(
    behavior:HitTestBehavior.translucent,
    onScaleStart:(d){gestureZoom=zoom;gestureRotation=rotation;},
    onScaleUpdate:(d){if(d.pointerCount>0)setEditor((){zoom=(gestureZoom*d.scale).clamp(1.0,3.2);rotation=gestureRotation+d.rotation;offsetX+=d.focalPointDelta.dx;offsetY+=d.focalPointDelta.dy;});}
   )))
  ])
 )));
 if(saved!=true)return null;
 try{
  var targetPath=currentPath??'';
  if(action=='new'){final dir=await getApplicationDocumentsDirectory();final target=File('${dir.path}/${filePrefix}_wallpaper_${DateTime.now().microsecondsSinceEpoch}.jpg');await source.copy(target.path);targetPath=target.path;}
  await prefs.setString(preferenceKey,targetPath);
  await prefs.setDouble('${preferenceKey}_opacity',opacity);await prefs.setDouble('${preferenceKey}_zoom',zoom);await prefs.setDouble('${preferenceKey}_rotation',rotation);await prefs.setDouble('${preferenceKey}_dim',dim);await prefs.setDouble('${preferenceKey}_offset_x',offsetX);await prefs.setDouble('${preferenceKey}_offset_y',offsetY);
  return {'path':targetPath,'opacity':opacity,'zoom':zoom,'rotation':rotation,'dim':dim,'offset_x':offsetX,'offset_y':offsetY};
 }catch(_){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تعذر حفظ الخلفية. حاول اختيار صورة أخرى.','Could not save wallpaper. Try another image.'))));return null;}
}
Widget _oursWallpaperPreviewBubble(String value,bool mine,_ChatSkin skin)=>Align(alignment:mine?AlignmentDirectional.centerEnd:AlignmentDirectional.centerStart,child:Container(margin:const EdgeInsets.symmetric(vertical:5),padding:const EdgeInsets.symmetric(horizontal:14,vertical:11),constraints:const BoxConstraints(maxWidth:290),decoration:BoxDecoration(color:mine?skin.mine.withValues(alpha:.96):skin.partner.withValues(alpha:.96),borderRadius:BorderRadius.circular(17),border:Border.all(color:(mine?skin.accent:_lavender).withValues(alpha:.35))),child:Text(value,style:const TextStyle(color:Colors.white,fontSize:13,height:1.4))));
Widget _oursWallpaperSliderLabel(String label,String value,_ChatSkin skin)=>Row(children:[Expanded(child:Text(label,style:TextStyle(color:skin.accent,fontWeight:FontWeight.w700))),Text(value,style:TextStyle(color:skin.accent))]);

bool _oursMessageIsVideo(Map<String,dynamic> message) {
 final mime=(message['mime_type']??'').toString().toLowerCase();
 final messageType=(message['message_type']??'').toString().toLowerCase();
 final names=[
  (message['file_name']??'').toString().toLowerCase(),
  (message['body']??'').toString().toLowerCase(),
  (message['local_file_path']??'').toString().toLowerCase(),
  (message['local_path']??'').toString().toLowerCase(),
 ];
 final videoExtension=RegExp(r'\.(mp4|m4v|mov|webm|mkv|3gp|avi)$');
 return mime.startsWith('video/')||messageType=='video'||names.any(videoExtension.hasMatch);
}
}

class _OursMessageMiniPreview extends StatefulWidget {
 final Map<String,dynamic> message;final String mediaType,label;final Future<String>? signedUrl;final Color accent;
 const _OursMessageMiniPreview({required this.message,required this.mediaType,required this.label,required this.signedUrl,required this.accent});
 @override State<_OursMessageMiniPreview> createState()=>_OursMessageMiniPreviewState();
}
class _OursMessageMiniPreviewState extends State<_OursMessageMiniPreview>{
 VideoPlayerController? _video;bool _videoReady=false;
 bool get _temporary=>widget.mediaType=='view_once'||widget.mediaType=='view_twice';
 bool get _temporaryVideo=>_temporary&&_oursMessageIsVideo(widget.message);
 @override void initState(){super.initState();_initVideo();}
 Future<void> _initVideo()async{
  if(widget.mediaType!='video'&&!_temporaryVideo)return;
  try{final local=(widget.message['local_file_path']??widget.message['local_path']??'').toString();
   if(local.isNotEmpty&&File(local).existsSync())_video=VideoPlayerController.file(File(local));
   else if(widget.signedUrl!=null){final url=await widget.signedUrl!;_video=VideoPlayerController.networkUrl(Uri.parse(url));}
   if(_video==null)return;await _video!.initialize();await _video!.setVolume(0);await _video!.pause();if(mounted)setState(()=>_videoReady=true);
  }catch(_){}
 }
 @override void dispose(){_video?.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  final type=widget.mediaType,accent=widget.accent;
  final maxViews=(widget.message['max_views'] as num?)?.toInt()??1;
  final viewCount=(widget.message['view_count'] as num?)?.toInt()??0;
  final viewed=_temporary&&(viewCount>=maxViews||widget.message['viewed_at']!=null||widget.message['body']=='[viewed]');
  if(viewed)return Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.visibility_off_outlined,color:accent,size:15),const SizedBox(width:5),Text(Localizations.localeOf(context).languageCode=='ar'?'تمت المشاهدة':'Viewed',style:TextStyle(color:Colors.white.withValues(alpha:.78),fontSize:10,fontWeight:FontWeight.w700))]);
  if(type=='audio')return Row(mainAxisSize:MainAxisSize.min,children:[SizedBox(height:20,width:58,child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,crossAxisAlignment:CrossAxisAlignment.center,children:[for(final h in const [5,9,13,7,16,10,6,14,8,12,5,10])Container(width:2.2,height:h.toDouble(),decoration:BoxDecoration(color:accent.withValues(alpha:.75),borderRadius:BorderRadius.circular(2)))])),const SizedBox(width:5),Text(widget.label,style:TextStyle(color:Colors.white.withValues(alpha:.78),fontSize:10),maxLines:1,overflow:TextOverflow.ellipsis)]);
  if(type=='text')return ConstrainedBox(constraints:const BoxConstraints(maxWidth:170),child:Text(widget.label,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white.withValues(alpha:.78),fontSize:11)));
  if(type=='image'||type=='sticker'||(_temporary&&!_temporaryVideo)){
   final local=(widget.message['local_file_path']??widget.message['local_path']??'').toString();
   final stickerBody=(widget.message['body']??'').toString();
   Widget image=type=='sticker'&&stickerBody.startsWith('mssgs:')?Image.asset('assets/ours_stickers/animated/${stickerBody.substring(6)}.gif',width:46,height:42,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.image_outlined,color:accent,size:20)):local.isNotEmpty&&File(local).existsSync()?Image.file(File(local),width:46,height:42,fit:BoxFit.cover):widget.signedUrl==null?const SizedBox(width:46,height:42):FutureBuilder<String>(future:widget.signedUrl,builder:(ctx,s)=>s.hasData?Image.network(s.data!,width:46,height:42,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Icon(Icons.image_outlined,color:accent,size:20)):SizedBox(width:46,height:42,child:Center(child:CircularProgressIndicator(color:accent,strokeWidth:1.5))));
   if(_temporary)image=ImageFiltered(imageFilter:ImageFilter.blur(sigmaX:8,sigmaY:8),child:image);
   return ClipRRect(borderRadius:BorderRadius.circular(6),child:SizedBox(width:46,height:42,child:Stack(fit:StackFit.expand,children:[image,if(_temporary)DecoratedBox(decoration:BoxDecoration(color:Colors.black.withValues(alpha:.22))),if(_temporary)Center(child:Icon(Icons.timer_outlined,color:Colors.white.withValues(alpha:.95),size:17))])));
  }
  if(type=='video'||_temporaryVideo)return ClipRRect(borderRadius:BorderRadius.circular(6),child:Container(width:54,height:42,color:Colors.black.withValues(alpha:.35),child:Stack(alignment:Alignment.center,fit:StackFit.expand,children:[if(_videoReady&&_video!=null)Positioned.fill(child:_temporaryVideo?ImageFiltered(imageFilter:ImageFilter.blur(sigmaX:8,sigmaY:8),child:VideoPlayer(_video!)):VideoPlayer(_video!)),if(_temporaryVideo)DecoratedBox(decoration:BoxDecoration(color:Colors.black.withValues(alpha:.22))),Center(child:Icon(_temporaryVideo?Icons.timer_outlined:Icons.play_circle_fill_rounded,color:accent,size:22)),if(!_videoReady)Center(child:Icon(Icons.videocam_outlined,color:accent.withValues(alpha:.45),size:19))])));
  return Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.insert_drive_file_outlined,color:accent,size:16),const SizedBox(width:5),Flexible(child:Text(widget.label,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white.withValues(alpha:.78),fontSize:11)))]);
 }
}
class OursDirectChatPage extends StatefulWidget{
 final String conversationId,partnerName,partnerId;
 final String? spaceId;
 const OursDirectChatPage({super.key,required this.conversationId,required this.partnerName,required this.partnerId,this.spaceId});
 @override State<OursDirectChatPage> createState()=>_OursDirectChatPageState();
}
class _OursDirectChatPageState extends State<OursDirectChatPage>{
 final db=Supabase.instance.client,input=TextEditingController(),scroll=ScrollController(),picker=ImagePicker();
 final Map<String,Future<String>> urls={};final List<Map<String,dynamic>> messages=[];
 final Set<String> hiddenIds={},pinnedMessageIds={},_reactionBusyIds={};
 final Map<String,List<Map<String,dynamic>>> messageReactions={};
 Uint8List? _editedPreviewBytes;
 Map<String,dynamic>? replyTo;
 RealtimeChannel? channel,liveChannel;AudioRecorder? recorder;String? recordingPath;
 Timer? typingTimer,recordingTimer;final ValueNotifier<Duration> _recordingClock=ValueNotifier<Duration>(Duration.zero);bool typingSent=false,partnerOnline=false,partnerTyping=false;DateTime? partnerLastSeen,recordingStartedAt;Duration recordingElapsed=Duration.zero;String? highlightedMessageId, _draggingReplyMessageId;
 double _replyDragOffset=0;
 bool loading=true,sending=false,recording=false,uploading=false,downloading=false;bool _messageActionFocusActive=false;double? downloadProgress;String? localPartnerName,wallpaperPath;
 Timer? _outboxTimer;bool _syncingPendingMedia=false;bool _syncingOutbox=false;double wallpaperOpacity=.22,wallpaperZoom=1,wallpaperRotation=0,wallpaperDim=.55,wallpaperOffsetX=0,wallpaperOffsetY=0;_ChatSkin skin=_skins.first;
 String _messageFontFamily='System';
 RealtimeChannel? wallpaperChannel;
 bool get ar=>Localizations.localeOf(context).languageCode=='ar';
 String t(String a,String e)=>ar?a:e;String get uid=>db.auth.currentUser!.id;
 
 @override void initState(){super.initState();localPartnerName=widget.partnerName;_loadMessageFont();_loadSkin();_listenSharedWallpaper();unawaited(_loadSharedWallpaper());_load();_listen();_startLiveStatus();_outboxTimer=Timer.periodic(const Duration(seconds:15),(_){_syncPendingText();_syncPendingMedia();});}

 Future<String> _sharedWallpaperCachePath(String remotePath) async {final root=await getApplicationSupportDirectory();final dir=Directory('${root.path}/ours_shared_wallpapers');await dir.create(recursive:true);final safe=remotePath.split('/').last.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');return '${dir.path}/${widget.conversationId}_${safe}';}
 Future<void> _applySharedWallpaperRow(Map<String,dynamic> row,{bool notify=false}) async {try{final remote=(row['wallpaper_path']??'').toString();String? local;if(remote.isNotEmpty){local=await _sharedWallpaperCachePath(remote);final f=File(local);if(!await f.exists()){final bytes=await db.storage.from(_bucket).download(remote);await f.writeAsBytes(bytes,flush:true);}}final settings=Map<String,dynamic>.from(row['settings'] is Map?row['settings']:{});if(!mounted)return;setState((){wallpaperPath=local;wallpaperOpacity=((settings['opacity'] as num?)?.toDouble()??.22).clamp(.08,.45).toDouble();wallpaperZoom=((settings['zoom'] as num?)?.toDouble()??1).clamp(1,2.5).toDouble();wallpaperRotation=((settings['rotation'] as num?)?.toDouble()??0);wallpaperDim=((settings['dim'] as num?)?.toDouble()??.55).clamp(0,.85).toDouble();wallpaperOffsetX=((settings['offset_x'] as num?)?.toDouble()??0);wallpaperOffsetY=((settings['offset_y'] as num?)?.toDouble()??0);});final prefs=await SharedPreferences.getInstance();final pref='ours_direct_wallpaper_${widget.conversationId}';if(local==null){await prefs.remove(pref);}else{await prefs.setString(pref,local);}for(final entry in settings.entries){if(['opacity','zoom','rotation','dim','offset_x','offset_y'].contains(entry.key)&&entry.value is num)await prefs.setDouble('${pref}_${entry.key}',(entry.value as num).toDouble());}if(notify&&row['changed_by']?.toString()!=uid){final name=(settings['changer_name']??widget.partnerName).toString();_show(t('غيّر $name خلفية المحادثة',' $name changed the chat wallpaper'));}}catch(e){if(notify)_show(t('تعذر مزامنة الخلفية المشتركة','Shared wallpaper sync failed'));}}
 Future<void> _loadSharedWallpaper() async {try{final row=await db.from('ours_direct_chat_wallpapers').select().eq('conversation_id',widget.conversationId).maybeSingle();if(row!=null)await _applySharedWallpaperRow(Map<String,dynamic>.from(row));}catch(_){}}
 void _listenSharedWallpaper(){wallpaperChannel=db.channel('ours-wallpaper-${widget.conversationId}').onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'ours_direct_chat_wallpapers',callback:(p){final row=p.newRecord;if(row.isNotEmpty&&row['conversation_id']?.toString()==widget.conversationId)unawaited(_applySharedWallpaperRow(Map<String,dynamic>.from(row),notify:true));}).subscribe((status,error){if(status==RealtimeSubscribeStatus.subscribed)unawaited(_loadSharedWallpaper());});}
 Future<Map<String,dynamic>> _publishSharedWallpaper(Map<String,dynamic> result) async {final local=(result['path'] as String?)??'';String? remotePath;if(local.isNotEmpty){final file=File(local);if(!await file.exists())throw Exception('Wallpaper file not found');final remote='${widget.conversationId}/${uid}/wallpaper_${DateTime.now().millisecondsSinceEpoch}.jpg';await db.storage.from(_bucket).upload(remote,file,fileOptions:const FileOptions(contentType:'image/jpeg',upsert:true,cacheControl:'3600'));remotePath=remote;}final meta=db.auth.currentUser?.userMetadata??{};final changer=(meta['username']??meta['user_name']??meta['name']??(widget.partnerName.toLowerCase().contains('zoi')?'naif':'zoi')).toString();final settings={'opacity':result['opacity'],'zoom':result['zoom'],'rotation':result['rotation'],'dim':result['dim'],'offset_x':result['offset_x'],'offset_y':result['offset_y'],'changer_name':changer};final pair=[uid,widget.partnerId]..sort();await db.from('ours_direct_chat_wallpapers').upsert({'conversation_id':widget.conversationId,'participant_a':pair[0],'participant_b':pair[1],'wallpaper_path':remotePath,'settings':settings,'changed_by':uid,'changed_at':DateTime.now().toUtc().toIso8601String()},onConflict:'conversation_id');final eventBody=remotePath==null?'WALLPAPER_REMOVED|$changer':'WALLPAPER_CHANGED|$changer';final inserted=await db.from('duo_direct_messages').insert({'conversation_id':widget.conversationId,'sender_id':uid,'body':eventBody,'message_type':'wallpaper_event','created_at':DateTime.now().toUtc().toIso8601String()}).select().single();return Map<String,dynamic>.from(inserted);}
 Future<void> _changeLocalNickname() async{
  final prefs=await SharedPreferences.getInstance();final key='ours_partner_alias_${uid}_${widget.partnerId}';
  final controller=TextEditingController(text:prefs.getString(key)??widget.partnerName);
  final value=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:skin.bg,title:Text(t('اسم الطرف الآخر عندك','Your private nickname')),content:TextField(controller:controller,maxLength:24,decoration:InputDecoration(hintText:t('اسم يظهر لك فقط','Only visible to you'))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),TextButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(t('حفظ','Save')))]));
  controller.dispose();if(value==null)return;if(value.isEmpty)await prefs.remove(key);else await prefs.setString(key,value);
  if(mounted)setState(()=>localPartnerName=value.isEmpty?widget.partnerName:value);
 }
 Future<void> _loadSkin() async{
  final p=await SharedPreferences.getInstance();final id=_normalizeOursSkinId(p.getString('ours_direct_skin_'+widget.conversationId)??'ours');
  final found=_skins.where((s)=>s.id==id);
  final savedWallpaper=p.getString('ours_direct_wallpaper_'+widget.conversationId);
  final wallpaperKey='ours_direct_wallpaper_'+widget.conversationId;
  final savedOpacity=p.getDouble('${wallpaperKey}_opacity')??p.getDouble('ours_direct_wallpaper_opacity_'+widget.conversationId)??.22;
  final savedZoom=p.getDouble('${wallpaperKey}_zoom')??p.getDouble('ours_direct_wallpaper_zoom_'+widget.conversationId)??1.0;
  final savedRotation=p.getDouble('${wallpaperKey}_rotation')??p.getDouble('ours_direct_wallpaper_rotation_'+widget.conversationId)??0.0;
  final savedDim=p.getDouble('${wallpaperKey}_dim')??p.getDouble('ours_direct_wallpaper_dim_'+widget.conversationId)??.55;
  final savedOffsetX=p.getDouble('${wallpaperKey}_offset_x')??p.getDouble('ours_direct_wallpaper_offset_x_'+widget.conversationId)??0.0;
  final savedOffsetY=p.getDouble('${wallpaperKey}_offset_y')??p.getDouble('ours_direct_wallpaper_offset_y_'+widget.conversationId)??0.0;
  if(mounted)setState((){skin=found.isEmpty?_skins.first:found.first;wallpaperPath=savedWallpaper;wallpaperOpacity=savedOpacity.clamp(.08,.45).toDouble();wallpaperZoom=savedZoom.clamp(1.0,2.5).toDouble();wallpaperRotation=savedRotation;wallpaperDim=savedDim.clamp(0.0,.85).toDouble();wallpaperOffsetX=savedOffsetX;wallpaperOffsetY=savedOffsetY;});
 }
 Future<void> _chooseSkin()async{
  final selected=await showModalBottomSheet<String>(context:context,backgroundColor:const Color(0xFF100D1B),showDragHandle:true,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(14,8,14,18),child:Column(mainAxisSize:MainAxisSize.min,children:[
   Row(children:[Icon(Icons.palette_rounded,color:skin.accent,size:24),const SizedBox(width:9),Expanded(child:Text(t('أجواء OURS','OURS atmospheres'),style:TextStyle(color:skin.accent,fontSize:19,fontWeight:FontWeight.w900))),Text(t('اختر مزاجك','Choose your mood'),style:const TextStyle(color:_lavender,fontSize:10))]),
   const SizedBox(height:12),Container(width:double.infinity,padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:skin.bg,borderRadius:BorderRadius.circular(20),border:Border.all(color:skin.accent.withValues(alpha:.28))),child:Row(children:[Container(width:42,height:42,decoration:BoxDecoration(gradient:LinearGradient(colors:[skin.mine,skin.partner,skin.accent.withValues(alpha:.5)]),borderRadius:BorderRadius.circular(14)),child:Icon(Icons.chat_bubble_rounded,color:skin.accent)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t('معاينة الثيم الحالي','Current theme preview'),style:TextStyle(color:skin.accent,fontWeight:FontWeight.w800)),Text(ar?skin.ar:skin.en,style:const TextStyle(color:Colors.white,fontSize:12))]))])),
   const SizedBox(height:10),Flexible(child:GridView.builder(shrinkWrap:true,physics:const BouncingScrollPhysics(),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,mainAxisSpacing:10,crossAxisSpacing:10,childAspectRatio:1.55),itemCount:_skins.length,itemBuilder:(ctx,i){final x=_skins[i];final active=x.id==skin.id;return InkWell(onTap:()=>Navigator.pop(ctx,x.id),borderRadius:BorderRadius.circular(18),child:Container(clipBehavior:Clip.antiAlias,padding:const EdgeInsets.all(10),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),border:Border.all(color:active?x.accent:Colors.white.withValues(alpha:.14),width:active?2:1)),child:Stack(children:[Positioned.fill(child:CustomPaint(painter:_ChatAtmospherePainter(x))),Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withValues(alpha:.12),Colors.transparent,Colors.black.withValues(alpha:.42)])))),Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Container(width:9,height:9,decoration:BoxDecoration(color:x.accent,shape:BoxShape.circle)),const Spacer(),if(active)Icon(Icons.check_circle_rounded,color:x.accent,size:17)]),const Spacer(),Row(children:[Container(width:23,height:12,decoration:BoxDecoration(color:x.mine,borderRadius:BorderRadius.circular(8))),const SizedBox(width:4),Container(width:20,height:12,decoration:BoxDecoration(color:x.partner,borderRadius:BorderRadius.circular(8))),const Spacer(),Icon(Icons.auto_awesome_rounded,color:x.accent,size:15)]),const SizedBox(height:5),Text(ar?x.ar:x.en,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:11))])])));})),const SizedBox(height:6),Text(t('ألوان وخلفيات مصممة لكل مزاج','A distinct palette and atmosphere for every mood'),style:const TextStyle(color:_lavender,fontSize:10))
  ]))));
  if(selected==null)return;final p=await SharedPreferences.getInstance();await p.setString('ours_direct_skin_'+widget.conversationId,selected);
  if(mounted)setState(()=>skin=_skins.firstWhere((x)=>x.id==selected,orElse:()=>_skins.first));
 }
 Future<void> _startLiveStatus() async{
  try{
   await db.rpc('touch_ours_presence');
   await _loadPartnerLastSeen();
   final liveTopic=widget.spaceId!=null?'duo-space:${widget.spaceId}:live':'ours-direct:${widget.conversationId}:live';
   liveChannel=db.channel(liveTopic,opts:const RealtimeChannelConfig(private:true));
   liveChannel!
    .onPresenceSync((_){
     final state=liveChannel?.presenceState()??<SinglePresenceState>[];
     final online=state.any((client)=>client.presences.any((presence)=>presence.payload['user_id']?.toString()==widget.partnerId));
     if(mounted)setState(()=>partnerOnline=online);
     if(!online)_loadPartnerLastSeen();
    })
    .onBroadcast(event:'typing',callback:(payload){
     final raw=payload['payload']??payload;
     final data=raw is Map?Map<String,dynamic>.from(raw):<String,dynamic>{};
     if(data['user_id']?.toString()==widget.partnerId&&mounted)setState(()=>partnerTyping=data['typing']==true);
    })
    .subscribe((status,error)async{
     if(status==RealtimeSubscribeStatus.subscribed){
      await liveChannel?.track({'user_id':uid,'online_at':DateTime.now().toIso8601String()});
      await db.rpc('touch_ours_presence');
     }
    });
  }catch(_){}
 }
 Future<void> _loadPartnerLastSeen() async{
  try{
   final profile=await db.from('duo_profiles').select('last_seen_at').eq('user_id',widget.partnerId).maybeSingle();
   final seen=DateTime.tryParse(profile?['last_seen_at']?.toString()??'')?.toLocal();
   if(mounted)setState(()=>partnerLastSeen=seen);
  }catch(_){}
 }
 void _handleTyping(String value){
  final live=liveChannel;if(live==null)return;
  if(value.trim().isNotEmpty&&!typingSent){
   typingSent=true;
   unawaited(live.sendBroadcastMessage(event:'typing',payload:{'user_id':uid,'typing':true}).then<void>((_){}));
  }
  typingTimer?.cancel();
  typingTimer=Timer(const Duration(milliseconds:1300),(){
   typingSent=false;
   unawaited(live.sendBroadcastMessage(event:'typing',payload:{'user_id':uid,'typing':false}).then<void>((_){}));
  });
 }
 Future<void> _loadMessageFont() async {final prefs=await SharedPreferences.getInstance();final saved=prefs.getString('ours_message_font_${widget.conversationId}');final value=saved==null||saved=='Roboto'?'System':saved;if(value=='System'&&saved=='Roboto')await prefs.setString('ours_message_font_${widget.conversationId}','System');if(mounted)setState(()=>_messageFontFamily=value);}
 Future<void> _setMessageFont(String value) async {if(value!='System'&&!OursMessageFonts.names.contains(value))return;final prefs=await SharedPreferences.getInstance();await prefs.setString('ours_message_font_${widget.conversationId}',value);if(mounted)setState(()=>_messageFontFamily=value);}
 String _presenceLabel(){
  if(partnerTyping)return t('يكتب الآن…','Typing…');
  if(partnerOnline)return t('متصل الآن','Online now');
  if(partnerLastSeen==null)return t('غير متصل','Offline');
  final now=DateTime.now(),seen=partnerLastSeen!;
  final elapsed=now.difference(seen);
  if(elapsed.inMinutes<1)return t('آخر ظهور للتو','Last seen just now');
  if(elapsed.inMinutes<60)return t('آخر ظهور منذ ${elapsed.inMinutes} دقيقة','Last seen ${elapsed.inMinutes}m ago');
  if(elapsed.inHours<24)return t('آخر ظهور منذ ${elapsed.inHours} ساعة','Last seen ${elapsed.inHours}h ago');
  return t('آخر ظهور ${_oursDate(seen,true,withYear:false)}','Last seen ${_oursDate(seen,false,withYear:false)}');
 }
 Future<void> _chooseWallpaper() async {
  final result=await _openOursWallpaperStudio(
   context:context,
   skin:skin,
   t:t,
   currentPath:wallpaperPath,
   preferenceKey:'ours_direct_wallpaper_${widget.conversationId}',
   filePrefix:'ours_direct_${widget.conversationId}',
   currentOpacity:wallpaperOpacity,
   currentZoom:wallpaperZoom,
   currentRotation:wallpaperRotation,
   currentDim:wallpaperDim,
   currentOffsetX:wallpaperOffsetX,
   currentOffsetY:wallpaperOffsetY,
   previewMessages:messages,
   currentUserId:uid,
   partnerName:localPartnerName??widget.partnerName,
  );
  if(result==null)return;
  if(mounted)setState((){
   wallpaperPath=result['path'] as String?;
   wallpaperOpacity=(result['opacity'] as num).toDouble();
   wallpaperZoom=(result['zoom'] as num).toDouble();
   wallpaperRotation=(result['rotation'] as num).toDouble();
   wallpaperDim=(result['dim'] as num).toDouble();
   wallpaperOffsetX=(result['offset_x'] as num).toDouble();
   wallpaperOffsetY=(result['offset_y'] as num).toDouble();
  });
  try{final event=await _publishSharedWallpaper(result);if(mounted&&!messages.any((m)=>m['id']?.toString()==event['id']?.toString()))setState((){messages.add(event);messages.sort(_compareMessages);});await _persistChatCache();_bottom();}catch(e){_show(t('تعذر مشاركة الخلفية مع الطرف الآخر: $e','Could not share wallpaper: $e'));return;}
 }
 Widget _wallpaperSliderLabel(String label,String value)=>Row(children:[
  Expanded(child:Text(label,style:TextStyle(color:skin.accent,fontWeight:FontWeight.w700))),
  Text(value,style:TextStyle(color:skin.accent)),
 ]);
 String get _chatCacheKey=>'ours_chat_cache_${uid}_${widget.conversationId}';
 String get _outboxKey=>'ours_chat_outbox_${uid}_${widget.conversationId}';
 String get _hiddenCacheKey=>'${_chatCacheKey}_hidden_ids';
 Future<void> _persistChatCache() async{
  try{
   final prefs=await SharedPreferences.getInstance();
   final safe=messages.where((m)=>!['view_once','view_twice'].contains(m['message_type'])).map((m)=>Map<String,dynamic>.from(m)).toList();
   await prefs.setString(_chatCacheKey,jsonEncode(safe));
   await prefs.setString(_hiddenCacheKey,jsonEncode(hiddenIds.toList()));
  }catch(_){}
 }
 Future<List<Map<String,dynamic>>> _readOutbox() async{
  final prefs=await SharedPreferences.getInstance();
  final raw=prefs.getString(_outboxKey);if(raw==null||raw.isEmpty)return [];
  try{return (jsonDecode(raw) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();}
  catch(_){return [];}
 }
 Future<void> _writeOutbox(List<Map<String,dynamic>> items) async{
  final prefs=await SharedPreferences.getInstance();
  if(items.isEmpty){await prefs.remove(_outboxKey);return;}
  await prefs.setString(_outboxKey,jsonEncode(items));
 }
 Future<void> _queueTextMessage(String body,String? replyId,{String? messageId,String? createdAt}) async{
  final random=math.Random.secure();
  final bytes=List<int>.generate(16,(_)=>random.nextInt(256));
  bytes[6]=(bytes[6]&0x0f)|0x40;bytes[8]=(bytes[8]&0x3f)|0x80;
  final hex=bytes.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();
  final generatedId='${hex.substring(0,8)}-${hex.substring(8,12)}-${hex.substring(12,16)}-${hex.substring(16,20)}-${hex.substring(20)}';
  final id=messageId??generatedId;
  final created=createdAt??DateTime.now().toUtc().toIso8601String();
  final row=<String,dynamic>{'id':id,'conversation_id':widget.conversationId,'sender_id':uid,'body':body,'message_type':'text','reply_to':replyId,'created_at':created,'local_pending':true};
  final queue=await _readOutbox();if(!queue.any((item)=>item['id'].toString()==id))queue.add(row);await _writeOutbox(queue);
  if(!mounted)return;
  final existing=messages.indexWhere((m)=>m['id'].toString()==id);
  if(existing>=0){setState(()=>messages[existing]=row);}else{setState(()=>messages.add(row));}
  messages.sort(_compareMessages);await _persistChatCache();_bottom();
 }
 Future<void> _syncPendingText() async{
  if(_syncingOutbox||!mounted||!OursOfflineService.hasNetworkInterface.value)return;
  _syncingOutbox=true;
  try{
   final queue=await _readOutbox();if(queue.isEmpty)return;
   final remaining=<Map<String,dynamic>>[];
   for(var i=0;i<queue.length;i++){
    final item=queue[i];
    try{
     final payload=Map<String,dynamic>.from(item)..remove('local_pending');
     await db.from('duo_direct_messages').upsert(payload,onConflict:'id',ignoreDuplicates:true);
     if(mounted){
      final index=messages.indexWhere((m)=>m['id'].toString()==item['id'].toString());
      if(index>=0){final saved=Map<String,dynamic>.from(item)..remove('local_pending');setState(()=>messages[index]=saved);}
     }
    }catch(_){
     // Keep this message and every later message queued to preserve send order.
     remaining.addAll(queue.skip(i));
     break;
    }
   }
   await _writeOutbox(remaining);await _persistChatCache();
  }finally{_syncingOutbox=false;}
 }
 Future<void> _load() async{
  List<Map<String,dynamic>> cachedRows=<Map<String,dynamic>>[];
  List<Map<String,dynamic>> queued=<Map<String,dynamic>>[];
  List<Map<String,dynamic>> queuedMedia=<Map<String,dynamic>>[];
  try{
   final prefs=await SharedPreferences.getInstance();
   final cached=prefs.getString(_chatCacheKey);
   if(cached!=null){
    try{cachedRows=(jsonDecode(cached) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();}
    catch(_){cachedRows=<Map<String,dynamic>>[];}
   }
   final hiddenCached=prefs.getString(_hiddenCacheKey);
   if(hiddenCached!=null){
    try{hiddenIds..clear()..addAll((jsonDecode(hiddenCached) as List).map((e)=>e.toString()));}
    catch(_){hiddenIds.clear();}
   }
   queued=await _readOutbox();
   queuedMedia=await _readMediaOutbox();
   // With no network interface, render the last complete local snapshot and
   // pending work immediately. Never wait for a database timeout.
   if(!OursOfflineService.hasNetworkInterface.value){
    final fallback=<String,Map<String,dynamic>>{};
    for(final row in cachedRows){if(!hiddenIds.contains(row['id'].toString()))fallback[row['id'].toString()]=row;}
    for(final row in queued){if(!hiddenIds.contains(row['id'].toString()))fallback[row['id'].toString()]=row;}
    for(final item in queuedMedia){
     final id=item['id'].toString(),localPath=item['local_file_path']?.toString()??'';
     if(hiddenIds.contains(id)||localPath.isEmpty||!await File(localPath).exists())continue;
     fallback[id]={...item,'body':localPath,'local_pending':true,'local_pending_media':true};
    }
    if(mounted)setState((){messages..clear()..addAll(fallback.values);messages.sort(_compareMessages);loading=false;});
    _bottom();
    return;
   }

   // Resolve server-side hides before showing a cached row. This prevents a
   // deleted-for-me message from briefly flashing back into the conversation.
   final hidden=await db.from('ours_direct_message_hides').select('message_id').eq('user_id',uid).timeout(const Duration(seconds:6));
   hiddenIds..clear()..addAll(hidden.map((r)=>r['message_id'].toString()));
   await prefs.setString(_hiddenCacheKey,jsonEncode(hiddenIds.toList()));
   final rows=await db.from('duo_direct_messages').select().eq('conversation_id',widget.conversationId).order('created_at',ascending:true).timeout(const Duration(seconds:8));
   final ordered=List<Map<String,dynamic>>.from(rows).where((m)=>!hiddenIds.contains(m['id'].toString())).toList()..sort(_compareMessages);
   final merged=<String,Map<String,dynamic>>{};
   for(final row in ordered){merged[row['id'].toString()]=row;}
   for(final row in queued){if(!hiddenIds.contains(row['id'].toString()))merged[row['id'].toString()]=row;}
   for(final item in queuedMedia){
    final id=item['id'].toString(),localPath=item['local_file_path']?.toString()??'';
    if(hiddenIds.contains(id)||localPath.isEmpty||!await File(localPath).exists())continue;
    merged[id]={...item,'body':localPath,'local_pending':true,'local_pending_media':true};
   }
   if(!mounted)return;
   setState((){messages..clear()..addAll(merged.values);messages.sort(_compareMessages);loading=false;});
   await _persistChatCache();
   await _syncPendingText();
   await _syncPendingMedia();
   await _cacheRecentMedia();
   try{final pins=await db.from('ours_direct_message_pins').select('message_id').eq('user_id',uid).eq('conversation_id',widget.conversationId);if(mounted)setState(()=>pinnedMessageIds..clear()..addAll(pins.map((r)=>r['message_id'].toString())));}catch(_){}
   await _loadReactions();
   try{await db.rpc('mark_ours_direct_messages_read',params:{'p_conversation_id':widget.conversationId});}catch(_){}
   _bottom();
  }catch(_){
   final fallback=<String,Map<String,dynamic>>{};
   for(final row in cachedRows){if(!hiddenIds.contains(row['id'].toString()))fallback[row['id'].toString()]=row;}
   for(final row in queued){if(!hiddenIds.contains(row['id'].toString()))fallback[row['id'].toString()]=row;}
   for(final item in queuedMedia){
    final id=item['id'].toString(),localPath=item['local_file_path']?.toString()??'';
    if(hiddenIds.contains(id)||localPath.isEmpty||!await File(localPath).exists())continue;
    fallback[id]={...item,'body':localPath,'local_pending':true,'local_pending_media':true};
   }
   if(mounted){
    setState((){messages..clear()..addAll(fallback.values);messages.sort(_compareMessages);loading=false;});
    _bottom();
    if(messages.isEmpty)_show(t('لا توجد رسائل محفوظة على هذا الجهاز بعد.','No messages have been saved on this device yet.'));
   }
  }
 }
 Future<void> _refreshMessages() async{
  try{
   final rows=await db.from('duo_direct_messages').select().eq('conversation_id',widget.conversationId).order('created_at',ascending:true).timeout(const Duration(seconds:10));
   if(!mounted)return;
   final merged=<String,Map<String,dynamic>>{for(final row in messages)row['id'].toString():Map<String,dynamic>.from(row)};
   for(final raw in rows){final row=Map<String,dynamic>.from(raw),id=row['id'].toString();if(!hiddenIds.contains(id)){final previous=merged[id];if(previous!=null&&previous['local_file_path']!=null&&previous['local_file_path'].toString().isNotEmpty)row['local_file_path']=previous['local_file_path'];merged[id]=row;}}
   final pending=await _readOutbox();
   for(final row in pending){if(!hiddenIds.contains(row['id'].toString()))merged[row['id'].toString()]=row;}
   if(!mounted)return;
   setState((){messages..clear()..addAll(merged.values)..sort(_compareMessages);});
   await _persistChatCache();
  }catch(_){/* Keep the last known conversation on transient network failures. */}
 }
 void _listen(){
  final filter=PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'conversation_id',value:widget.conversationId);
  channel=db.channel('ours-direct-'+widget.conversationId)
   .onPostgresChanges(event:PostgresChangeEvent.insert,schema:'public',table:'duo_direct_messages',filter:filter,callback:(p){
     final row=Map<String,dynamic>.from(p.newRecord);final id=row['id']?.toString();if(!mounted||id==null||hiddenIds.contains(id))return;final index=messages.indexWhere((m)=>m['id'].toString()==id);setState((){if(index>=0){final previous=messages[index];final merged=<String,dynamic>{...previous,...row};if((row['local_file_path']==null||row['local_file_path'].toString().isEmpty)&&previous['local_file_path']!=null)merged['local_file_path']=previous['local_file_path'];messages[index]=merged;}else{messages.add(row);}messages.sort(_compareMessages);});unawaited(_persistChatCache());_bottom();
     if(row['sender_id']?.toString()!=uid){db.rpc('mark_ours_direct_messages_read',params:{'p_conversation_id':widget.conversationId});}
    })
    .onPostgresChanges(event:PostgresChangeEvent.delete,schema:'public',table:'duo_direct_messages',callback:(p){
    final id=p.oldRecord['id']?.toString();if(!mounted||id==null)return;
    unawaited(db.from('ours_direct_message_pins').delete().eq('message_id',id));
    setState((){messages.removeWhere((m)=>m['id'].toString()==id);pinnedMessageIds.remove(id);});
    _persistChatCache();
   })
   .onPostgresChanges(event:PostgresChangeEvent.update,schema:'public',table:'duo_direct_messages',filter:filter,callback:(p){
     final row=Map<String,dynamic>.from(p.newRecord);if(!mounted)return;final index=messages.indexWhere((m)=>m['id'].toString()==row['id'].toString());if(index>=0)setState((){final previous=messages[index];final merged=<String,dynamic>{...previous,...row};if((row['local_file_path']==null||row['local_file_path'].toString().isEmpty)&&previous['local_file_path']!=null)merged['local_file_path']=previous['local_file_path'];messages[index]=merged;});unawaited(_persistChatCache());
    })
    .onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'ours_direct_message_reactions',filter:filter,callback:(p){unawaited(_loadReactions());})
   .subscribe((status,error){if(status==RealtimeSubscribeStatus.subscribed)unawaited(_refreshMessages());});
 }
 int _compareMessages(Map<String,dynamic> a,Map<String,dynamic> b){
  final at=DateTime.tryParse(a['created_at']?.toString()??'')??DateTime.fromMillisecondsSinceEpoch(0);
  final bt=DateTime.tryParse(b['created_at']?.toString()??'')??DateTime.fromMillisecondsSinceEpoch(0);
  final byTime=at.compareTo(bt);if(byTime!=0)return byTime;
  return (a['id']?.toString()??'').compareTo(b['id']?.toString()??'');
 }
 void _bottom()=>WidgetsBinding.instance.addPostFrameCallback((_){if(scroll.hasClients)scroll.animateTo(scroll.position.maxScrollExtent,duration:const Duration(milliseconds:220),curve:Curves.easeOut);});
 void _show(String s){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}
 Future<void> _sendText() async{
  final text=input.text.trim();if(text.isEmpty||sending)return;
  final replyId=replyTo?['id']?.toString();
  final random=math.Random.secure(),bytes=List<int>.generate(16,(_)=>random.nextInt(256));
  bytes[6]=(bytes[6]&0x0f)|0x40;bytes[8]=(bytes[8]&0x3f)|0x80;
  final hex=bytes.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();
  final id='${hex.substring(0,8)}-${hex.substring(8,12)}-${hex.substring(12,16)}-${hex.substring(16,20)}-${hex.substring(20)}';
  final created=DateTime.now().toUtc().toIso8601String();
  final payload=<String,dynamic>{'id':id,'conversation_id':widget.conversationId,'sender_id':uid,'body':text,'message_type':'text','reply_to':replyId,'created_at':created};
  if(mounted){setState(()=>messages.add({...payload,'local_pending':true}));messages.sort(_compareMessages);_bottom();}
  setState(()=>sending=true);
  try{
   await db.from('duo_direct_messages').upsert(payload,onConflict:'id',ignoreDuplicates:true);
   if(mounted){
    final existing=messages.indexWhere((m)=>m['id'].toString()==id);
    if(existing<0){setState(()=>messages.add(Map<String,dynamic>.from(payload)));}
    else{setState(()=>messages[existing]=Map<String,dynamic>.from(payload));}
    messages.sort(_compareMessages);
    input.clear();setState(()=>replyTo=null);
    await _persistChatCache();_bottom();
   }
  }catch(e){
   try{await _queueTextMessage(text,replyId,messageId:id,createdAt:created);input.clear();if(mounted)setState(()=>replyTo=null);_show(t('حُفظت الرسالة محليًا وستُرسل عند عودة الاتصال','Message saved on this device and will send when connection returns'));}
   catch(_){if(mounted)setState(()=>messages.removeWhere((m)=>m['id'].toString()==id));_show(t('تعذر إرسال الرسالة أو حفظها محليًا','Could not send or save this message locally'));}
  }finally{if(mounted)setState(()=>sending=false);}
 }
 String _mime(String name){
  const types={'jpg':'image/jpeg','jpeg':'image/jpeg','png':'image/png','webp':'image/gif','gif':'image/gif','mp4':'video/mp4','m4v':'video/x-m4v','mov':'video/quicktime','webm':'video/webm','m4a':'audio/mp4','aac':'audio/aac','mp3':'audio/mpeg','ogg':'audio/ogg','pdf':'application/pdf','txt':'text/plain','csv':'text/csv','doc':'application/msword','docx':'application/vnd.openxmlformats-officedocument.wordprocessingml.document','xls':'application/vnd.ms-excel','xlsx':'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet','ppt':'application/vnd.ms-powerpoint','pptx':'application/vnd.openxmlformats-officedocument.presentationml.presentation','zip':'application/zip'};
  return types[name.split('.').last.toLowerCase()]??'';
 }
 String get _mediaOutboxKey=>'ours_chat_media_outbox_${uid}_${widget.conversationId}';
 String get _mediaCacheDirKey=>'ours_chat_media_cache_${uid}_${widget.conversationId}';
 Future<List<Map<String,dynamic>>> _readMediaOutbox() async{
  try{final p=await SharedPreferences.getInstance();final raw=p.getString(_mediaOutboxKey);if(raw==null)return [];return (jsonDecode(raw) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();}catch(_){return [];}
 }
 Future<void> _writeMediaOutbox(List<Map<String,dynamic>> items) async{
  final p=await SharedPreferences.getInstance();if(items.isEmpty){await p.remove(_mediaOutboxKey);return;}await p.setString(_mediaOutboxKey,jsonEncode(items));
 }
 String _newLocalMessageId(){
  final random=math.Random.secure();final b=List<int>.generate(16,(_)=>random.nextInt(256));b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;final h=b.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();return '${h.substring(0,8)}-${h.substring(8,12)}-${h.substring(12,16)}-${h.substring(16,20)}-${h.substring(20)}';
 }
 Future<void> _queueMedia(Uint8List bytes,String name,String type,{int? maxViews,String? messageId,String? createdAt}) async{
  final root=await getApplicationSupportDirectory();final dir=Directory('${root.path}/ours_media_outbox/${widget.conversationId}');
  await dir.create(recursive:true);final id=messageId??_newLocalMessageId();final safe=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');
  final local=File('${dir.path}/${id}_${safe}');await local.writeAsBytes(bytes,flush:true);
  final now=createdAt??DateTime.now().toUtc().toIso8601String();final item=<String,dynamic>{'id':id,'conversation_id':widget.conversationId,'sender_id':uid,'message_type':type,'file_name':name,'file_size':bytes.length,'mime_type':_mime(name),'max_views':maxViews??1,'created_at':now,'local_file_path':local.path};
  final queue=await _readMediaOutbox();queue.removeWhere((entry)=>entry['id'].toString()==id);queue.add(item);await _writeMediaOutbox(queue);
  if(!mounted)return;final row=<String,dynamic>{...item,'body':local.path,'local_pending':true,'local_pending_media':true};final index=messages.indexWhere((m)=>m['id'].toString()==id);setState((){if(index>=0){messages[index]=row;}else{messages.add(row);}});messages.sort(_compareMessages);await _persistChatCache();
  _show(t('حُفظ المرفق وسيُرسل تلقائيًا عند عودة الاتصال','Attachment saved and will send automatically when connection returns'));
 }
 Future<void> _syncPendingMedia() async{
  if(_syncingPendingMedia||!mounted||!OursOfflineService.hasNetworkInterface.value)return;
  _syncingPendingMedia=true;
  try{
  final queue=await _readMediaOutbox();if(queue.isEmpty)return;
  final remaining=<Map<String,dynamic>>[];
  for(var i=0;i<queue.length;i++){
   final item=queue[i];final localPath=item['local_file_path']?.toString()??'';
   try{
    final file=File(localPath);if(!await file.exists())throw Exception('Queued attachment missing');
    final name=(item['file_name']??file.uri.pathSegments.last).toString();final safe=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');
    final remotePath='${widget.conversationId}/${uid}/${item['id']}_${safe}';
    await db.storage.from(_bucket).upload(remotePath,file,fileOptions:FileOptions(contentType:(item['mime_type']??_mime(name)).toString(),upsert:true,cacheControl:'3600'));
    final payload=<String,dynamic>{'id':item['id'],'conversation_id':widget.conversationId,'sender_id':uid,'body':remotePath,'message_type':item['message_type'],'file_name':name,'file_size':item['file_size'],'mime_type':item['mime_type'],'max_views':item['max_views'],'created_at':item['created_at']};
    await db.from('duo_direct_messages').upsert(payload,onConflict:'id',ignoreDuplicates:true);
    final root=await getApplicationSupportDirectory();
    final cacheDir=Directory('${root.path}/ours_media_cache/${widget.conversationId}');
    await cacheDir.create(recursive:true);
    final cached=await file.copy('${cacheDir.path}/${item['id']}_${safe}');
    if(await file.exists())await file.delete();
    final index=messages.indexWhere((m)=>m['id'].toString()==item['id'].toString());
    if(index>=0){final row=<String,dynamic>{...payload,'local_file_path':cached.path};if(mounted)setState(()=>messages[index]=row);}
   }catch(_){remaining.addAll(queue.skip(i));break;}
  }
  await _writeMediaOutbox(remaining);await _persistChatCache();
  }finally{_syncingPendingMedia=false;}
 }
 Future<File?> _cachedMediaFile(String path) async{
  if(path.isEmpty||path=='[viewed]')return null;
  try{
   final root=await getApplicationSupportDirectory();final dir=Directory('${root.path}/ours_media_cache/${widget.conversationId}');await dir.create(recursive:true);
   final safe=path.split('/').last.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');final file=File('${dir.path}/${safe}');
   if(await file.exists()&&await file.length()>0)return file;
   final url=await _signed(path);final client=HttpClient();
   try{final req=await client.getUrl(Uri.parse(url));final res=await req.close();if(res.statusCode<200||res.statusCode>=300)return null;
    final sink=file.openWrite();await res.pipe(sink);await sink.flush();await sink.close();
   }finally{client.close();}
   if(await file.exists()&&await file.length()>0)return file;
  }catch(_){}
  return null;
 }
 Future<void> _uploadVideoFile(File source,String name,String type,{int? maxViews}) async{
  if(!await source.exists()){_show(t('ملف الفيديو غير موجود','Video file is missing'));return;}
  final size=await source.length(),mime=_mime(name);
  if(size<=0||size>100*1024*1024){_show(size<=0?t('ملف الفيديو فارغ','Video file is empty'):t('الحد الأقصى 100 ميجابايت','Maximum size is 100 MB'));return;}
  if(!mime.startsWith('video/')){_show(t('صيغة الفيديو غير مدعومة','Unsupported video format'));return;}
  if(mounted)setState(()=>uploading=true);
  final safe=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_'),id=_newLocalMessageId(),createdAt=DateTime.now().toUtc().toIso8601String();
  final remotePath='${widget.conversationId}/${uid}/${id}_${safe}';
  File? localPreview;var optimisticAdded=false;
  try{
   final root=await getApplicationSupportDirectory(),dir=Directory('${root.path}/ours_media_cache/${widget.conversationId}');
   await dir.create(recursive:true);localPreview=await source.copy('${dir.path}/${id}_${safe}');
   final optimistic=<String,dynamic>{'id':id,'conversation_id':widget.conversationId,'sender_id':uid,'body':remotePath,'message_type':type,'max_views':maxViews??1,'file_name':name,'file_size':size,'mime_type':mime,'created_at':createdAt,'local_file_path':localPreview.path,'local_pending':true};
   if(mounted){setState(()=>messages.add(optimistic));messages.sort(_compareMessages);optimisticAdded=true;_bottom();}
   await db.storage.from(_bucket).upload(remotePath,source,fileOptions:FileOptions(contentType:mime,upsert:false,cacheControl:'3600'));
   final payload=<String,dynamic>{'id':id,'conversation_id':widget.conversationId,'sender_id':uid,'body':remotePath,'message_type':type,'max_views':maxViews??1,'file_name':name,'file_size':size,'mime_type':mime,'created_at':createdAt};
   try{await db.from('duo_direct_messages').insert(payload);}catch(_){await db.storage.from(_bucket).remove([remotePath]);rethrow;}
   if(optimisticAdded&&mounted){final index=messages.indexWhere((m)=>m['id'].toString()==id);if(index>=0){setState(()=>messages[index]={...payload,'local_file_path':localPreview!.path});await _persistChatCache();}}
  }catch(e){
   try{await _queueMedia(await source.readAsBytes(),name,type,maxViews:maxViews,messageId:id,createdAt:createdAt);}catch(queueError){_show(t('تعذر إرسال الفيديو أو حفظه محليًا: $queueError','Could not send or save video locally: $queueError'));}finally{if(localPreview!=null&&await localPreview.exists())await localPreview.delete();}
  }finally{if(mounted)setState(()=>uploading=false);}
 }
 Future<void> _upload(Uint8List bytes,String name,String type,{int? maxViews,bool showUploading=true}) async{
  if(bytes.isEmpty)return;
  if(bytes.length>100*1024*1024){_show(t('الحد الأقصى 100 ميجابايت','Maximum size is 100 MB'));return;}
  final mime=_mime(name);
  if(mime.isEmpty){_show(t('نوع الملف غير مدعوم','Unsupported file type'));return;}
  if(showUploading&&mounted)setState(()=>uploading=true);
  final safe=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');
  final id=_newLocalMessageId();
  final createdAt=DateTime.now().toUtc().toIso8601String();
  final remotePath='${widget.conversationId}/${uid}/${id}_${safe}';
  File? localPreview;
  var optimisticAdded=false;
  try{
   {
    final root=await getApplicationSupportDirectory();
    final dir=Directory('${root.path}/ours_media_cache/${widget.conversationId}');
    await dir.create(recursive:true);
    localPreview=File('${dir.path}/${id}_${safe}');
    await localPreview.writeAsBytes(bytes,flush:true);
    final optimistic=<String,dynamic>{
     'id':id,'conversation_id':widget.conversationId,'sender_id':uid,
     'body':remotePath,'message_type':type,'max_views':maxViews??1,
     'file_name':name,'file_size':bytes.length,'mime_type':mime,
     'created_at':createdAt,'local_file_path':localPreview.path,'local_pending':true,
    };
    if(mounted){setState(()=>messages.add(optimistic));messages.sort(_compareMessages);optimisticAdded=true;_bottom();}
   }
   await db.storage.from(_bucket).uploadBinary(remotePath,bytes,fileOptions:FileOptions(contentType:mime,upsert:false,cacheControl:'3600'));
   final payload=<String,dynamic>{
    'id':id,'conversation_id':widget.conversationId,'sender_id':uid,
    'body':remotePath,'message_type':type,'max_views':maxViews??1,
    'file_name':name,'file_size':bytes.length,'mime_type':mime,'created_at':createdAt,
   };
   try{await db.from('duo_direct_messages').insert(payload);}
   catch(_){await db.storage.from(_bucket).remove([remotePath]);rethrow;}
   if(optimisticAdded&&mounted){
    final index=messages.indexWhere((m)=>m['id'].toString()==id);
    if(index>=0){final delivered=<String,dynamic>{...payload,'local_file_path':localPreview!.path};setState(()=>messages[index]=delivered);await _persistChatCache();}
   }
  }catch(e){
   try{await _queueMedia(bytes,name,type,maxViews:maxViews,messageId:id,createdAt:createdAt);}catch(queueError){_show(t('تعذر حفظ المرفق محليًا: $queueError','Could not save attachment locally: $queueError'));}
  }finally{
   if(mounted&&showUploading)setState(()=>uploading=false);
  }
 }
 Future<Uint8List> _renderEditedImage(Uint8List bytes,int filter,double crop,List<List<Offset>> strokes) async{
  final codec=await ui.instantiateImageCodec(bytes);final frame=await codec.getNextFrame();final source=frame.image;
  final recorder=ui.PictureRecorder();final canvas=Canvas(recorder);
  final w=source.width.toDouble(),h=source.height.toDouble(),sw=w/crop,sh=h/crop;
  final src=Rect.fromLTWH((w-sw)/2,(h-sh)/2,sw,sh),dst=Rect.fromLTWH(0,0,w,h);
  const matrices=<List<double>>[
   <double>[1,0,0,0,0,0,1,0,0,0,0,0,1,0,0,0,0,0,1,0],
   <double>[.393,.769,.189,0,0,.349,.686,.168,0,0,.272,.534,.131,0,0,0,0,0,1,0],
   <double>[.85,0,0,0,18,0,.94,0,0,8,0,0,1.12,0,18,0,0,0,1,0],
   <double>[1.15,0,0,0,8,0,1.15,0,0,8,0,0,1.15,0,8,0,0,0,1,0],
   <double>[1.08,0,0,0,0,0,.92,0,0,4,0,0,.82,0,12,0,0,0,1,0],
   <double>[.9,0,0,0,18,0,.9,0,0,12,0,0,.9,0,6,0,0,0,1,0],
   <double>[1.12,0,0,0,0,0,1.02,0,0,0,0,0,.92,0,0,0,0,0,1,0],
   <double>[.95,.05,0,0,0,.02,1.04,.02,0,0,0,.03,1.1,0,0,0,0,0,1,0],
   <double>[1.08,.02,0,0,8,0,1.02,.01,0,4,0,0,.88,0,8,0,0,0,1,0],
   <double>[.72,.18,.08,0,12,.12,.82,.08,0,8,.04,.08,.72,0,18,0,0,0,1,0],
   <double>[.92,.08,0,0,4,.04,.94,.02,0,2,0,.03,1.08,0,8,0,0,0,1,0],
   <double>[.82,.12,.04,0,0,.08,.9,.06,0,4,.02,.06,1.08,0,10,0,0,0,1,0],
   <double>[.88,.04,.02,0,0,.02,.92,.04,0,8,.02,.04,1.12,0,14,0,0,0,1,0],
   <double>[.72,.12,.08,0,0,.08,.82,.1,0,6,.04,.1,1.02,0,12,0,0,0,1,0],
   <double>[.9,.08,.02,0,10,.02,.88,.04,0,2,.02,.06,.82,0,0,0,0,0,1,0],
  ];
  canvas.drawImageRect(source,src,dst,Paint()..filterQuality=FilterQuality.high..colorFilter=ColorFilter.matrix(matrices[filter.clamp(0,14).toInt()]));
  for(final stroke in strokes){if(stroke.length<2)continue;final path=Path()..moveTo(stroke.first.dx*w,stroke.first.dy*h);for(final point in stroke.skip(1)){path.lineTo(point.dx*w,point.dy*h);}canvas.drawPath(path,Paint()..color=const Color(0xFFFFD66B)..strokeWidth=(w/260).clamp(4,16).toDouble()..strokeCap=StrokeCap.round..style=PaintingStyle.stroke);}
  final picture=recorder.endRecording();final image=await picture.toImage(source.width,source.height);final data=await image.toByteData(format:ui.ImageByteFormat.png);
  source.dispose();image.dispose();picture.dispose();codec.dispose();if(data==null)throw Exception('Image export failed');return data.buffer.asUint8List();
 }
 Future<String?> _previewMedia({required Uint8List bytes,required String name,required bool video}) async{
  var mode='normal',filter=0;var crop=1.0;var drawing=false;var hd=true;var showOriginal=false;var strokes=<List<Offset>>[];var activeStroke=<Offset>[];
  _editedPreviewBytes=null;
  return await showDialog<String>(context:context,barrierDismissible:false,builder:(ctx)=>StatefulBuilder(builder:(ctx,setEditor)=>Dialog(
   backgroundColor:Colors.black,insetPadding:EdgeInsets.zero,child:SizedBox.expand(child:SafeArea(child:Column(children:[
    Padding(padding:const EdgeInsets.fromLTRB(14,8,8,8),child:Row(children:[Icon(Icons.auto_awesome_rounded,color:skin.accent),const SizedBox(width:9),Expanded(child:Text(t('استوديو معاينة الوسائط','Media preview studio'),style:TextStyle(color:skin.accent,fontSize:17,fontWeight:FontWeight.w900))),IconButton(onPressed:()=>Navigator.pop(ctx,null),icon:const Icon(Icons.close,color:Colors.white))])),
    Expanded(child:Center(child:video?Container(width:double.infinity,margin:const EdgeInsets.all(16),decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(22)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(Icons.video_file_rounded,color:skin.accent,size:72),Text(name,style:TextStyle(color:skin.accent),maxLines:2,overflow:TextOverflow.ellipsis)])):LayoutBuilder(builder:(context,constraints)=>GestureDetector(
     onPanStart:drawing?(d)=>setEditor(()=>activeStroke=[Offset((d.localPosition.dx/constraints.maxWidth).clamp(0,1).toDouble(),(d.localPosition.dy/constraints.maxHeight).clamp(0,1).toDouble())]):null,
     onPanUpdate:drawing?(d)=>setEditor(()=>activeStroke.add(Offset((d.localPosition.dx/constraints.maxWidth).clamp(0,1),(d.localPosition.dy/constraints.maxHeight).clamp(0,1)))):null,
     onPanEnd:drawing?(_)=>setEditor((){if(activeStroke.isNotEmpty)strokes.add(List<Offset>.from(activeStroke));activeStroke=[];}):null,
     child:Stack(fit:StackFit.expand,children:[
      Center(child:Transform.scale(scale:crop,child:ColorFiltered(colorFilter:showOriginal?const ColorFilter.mode(Colors.transparent,BlendMode.dst):const [ColorFilter.mode(Colors.transparent,BlendMode.dst),ColorFilter.matrix(<double>[.393,.769,.189,0,0,.349,.686,.168,0,0,.272,.534,.131,0,0,0,0,0,1,0]),ColorFilter.matrix(<double>[.85,0,0,0,18,0,.94,0,0,8,0,0,1.12,0,18,0,0,0,1,0]),ColorFilter.matrix(<double>[1.15,0,0,0,8,0,1.15,0,0,8,0,0,1.15,0,8,0,0,0,1,0]),ColorFilter.matrix(<double>[1.08,0,0,0,0,0,.92,0,0,4,0,0,.82,0,12,0,0,0,1,0]),ColorFilter.matrix(<double>[.9,0,0,0,18,0,.9,0,0,12,0,0,.9,0,6,0,0,0,1,0]),ColorFilter.matrix(<double>[1.12,0,0,0,0,0,1.02,0,0,0,0,0,.92,0,0,0,0,0,1,0]),ColorFilter.matrix(<double>[.95,.05,0,0,0,.02,1.04,.02,0,0,0,.03,1.1,0,0,0,0,0,1,0]),ColorFilter.matrix(<double>[1.08,.02,0,0,8,0,1.02,.01,0,4,0,0,.88,0,8,0,0,0,1,0]),ColorFilter.matrix(<double>[.72,.18,.08,0,12,.12,.82,.08,0,8,.04,.08,.72,0,18,0,0,0,1,0]),ColorFilter.matrix(<double>[.92,.08,0,0,4,.04,.94,.02,0,2,0,.03,1.08,0,8,0,0,0,1,0]),ColorFilter.matrix(<double>[.82,.12,.04,0,0,.08,.9,.06,0,4,.02,.06,1.08,0,10,0,0,0,1,0]),ColorFilter.matrix(<double>[.88,.04,.02,0,0,.02,.92,.04,0,8,.02,.04,1.12,0,14,0,0,0,1,0]),ColorFilter.matrix(<double>[.72,.12,.08,0,0,.08,.82,.1,0,6,.04,.1,1.02,0,12,0,0,0,1,0]),ColorFilter.matrix(<double>[.9,.08,.02,0,10,.02,.88,.04,0,2,.02,.06,.82,0,0,0,0,0,1,0])][filter],child:Image.memory(bytes,fit:BoxFit.contain,width:constraints.maxWidth,height:constraints.maxHeight)))),
      CustomPaint(painter:_PreviewStrokePainter([...strokes,if(activeStroke.isNotEmpty)activeStroke])),
     ])
    )))),
    if(!video)Container(padding:const EdgeInsets.fromLTRB(14,10,14,12),decoration:BoxDecoration(color:const Color(0xFF171326),border:Border(top:BorderSide(color:skin.accent.withValues(alpha:.22)))),child:Column(mainAxisSize:MainAxisSize.min,children:[
     Row(children:[
      _previewTool(t('قص','Crop'),Icons.crop_rounded,crop>1.01,()=>setEditor(()=>crop=crop>=1.8?1.0:crop+.2)),
      _previewTool(t('رسم','Draw'),Icons.draw_rounded,drawing,()=>setEditor(()=>drawing=!drawing)),
      _previewTool(t('الفلاتر','Filters'),Icons.filter_vintage_rounded,filter!=0,()=>setEditor(()=>filter=(filter+1)%15)),
      _previewTool('HD',Icons.hd_rounded,hd,()=>setEditor(()=>hd=!hd))
     ]),
     const SizedBox(height:6),Row(children:[
      Expanded(child:Text(t('المعاينة','Preview'),style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w700))),
      TextButton.icon(onPressed:()=>setEditor(()=>showOriginal=!showOriginal),icon:Icon(showOriginal?Icons.auto_awesome:Icons.compare,color:skin.accent,size:16),label:Text(showOriginal?t('عرض التعديلات','Show edits'):t('قبل / بعد','Before / after'),style:TextStyle(color:skin.accent,fontSize:10))),
      IconButton(onPressed:()=>setEditor(()=>strokes.isEmpty?null:strokes.removeLast()),tooltip:t('تراجع عن آخر خط','Undo last stroke'),icon:Icon(Icons.undo_rounded,color:skin.accent)),
      IconButton(onPressed:()=>setEditor(()=>strokes.clear()),tooltip:t('مسح الرسم','Clear drawing'),icon:Icon(Icons.delete_outline_rounded,color:skin.accent)),
     ]),
     const SizedBox(height:8),Row(children:[Expanded(child:Text(hd?t('الجودة الأصلية · دون ضغط إضافي','Original quality · no extra compression'):t('جودة متوازنة · حجم أقل','Balanced quality · smaller size'),style:TextStyle(color:skin.accent,fontSize:11))),Text(t('فلتر '+(filter+1).toString()+' / 15','Filter '+(filter+1).toString()+' / 15'),style:TextStyle(color:skin.accent,fontSize:10)),IconButton(onPressed:()=>setEditor((){filter=0;crop=1;drawing=false;strokes.clear();activeStroke.clear();}),icon:Icon(Icons.restart_alt_rounded,color:skin.accent))]),
     Wrap(spacing:7,children:[
      ChoiceChip(label:Text(t('عادية','Normal')),selected:mode=='normal',onSelected:(_)=>setEditor(()=>mode='normal')),
      ChoiceChip(label:Text(t('مرة واحدة','Once')),selected:mode=='once',onSelected:(_)=>setEditor(()=>mode='once')),
      ChoiceChip(label:Text(t('مرتين','Twice')),selected:mode=='twice',onSelected:(_)=>setEditor(()=>mode='twice')),
     ])
    ])),
    Padding(padding:const EdgeInsets.fromLTRB(14,8,14,14),child:Row(children:[
     Expanded(child:OutlinedButton(onPressed:()=>Navigator.pop(ctx,null),child:Text(t('إلغاء','Cancel')))),
     const SizedBox(width:10),Expanded(child:FilledButton.icon(onPressed:()async{try{if(!video)_editedPreviewBytes=await _renderEditedImage(bytes,filter,crop,strokes);if(ctx.mounted)Navigator.pop(ctx,mode);}catch(_){_show(t('تعذر تطبيق التعديلات','Could not apply edits'));}},icon:const Icon(Icons.send_rounded),label:Text(t('إرسال','Send'))))
    ]))
   ])))
  )));
 }
 Widget _previewTool(String label,IconData icon,bool active,VoidCallback onTap)=>Expanded(child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(13),child:Container(padding:const EdgeInsets.symmetric(vertical:9,horizontal:3),decoration:BoxDecoration(color:active?skin.accent.withValues(alpha:.17):Colors.white.withValues(alpha:.04),borderRadius:BorderRadius.circular(13),border:Border.all(color:active?skin.accent.withValues(alpha:.6):Colors.white.withValues(alpha:.08))),child:Column(children:[Icon(icon,color:skin.accent,size:21),const SizedBox(height:4),Text(label,style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w700))]))));
 Future<void> _pickImageWithMode() async{
  try{
   final f=await picker.pickImage(source:ImageSource.gallery,imageQuality:100,maxWidth:4096,maxHeight:4096);if(f==null)return;
   final bytes=await f.readAsBytes();final mode=await _previewMedia(bytes:bytes,name:f.name,video:false);if(mode==null)return;final edited=_editedPreviewBytes??bytes;_editedPreviewBytes=null;
   final ext=f.name.split('.').last.toLowerCase();final name=['png','webp'].contains(ext)?f.name:'photo_'+DateTime.now().millisecondsSinceEpoch.toString()+'.jpg';
   await _upload(edited,name,mode=='normal'?'image':mode=='once'?'view_once':'view_twice',maxViews:mode=='twice'?2:1);
  }catch(e){_show(t('تعذر اختيار الصورة: $e','Could not select image: $e'));}
 }
 Future<String?> _previewVideoFile(String path) async{
  final controller=VideoPlayerController.file(File(path));
  try{await controller.initialize().timeout(const Duration(seconds:30));await controller.setVolume(0);await controller.pause();}
  catch(_){await controller.dispose();_show(t('تعذر قراءة الفيديو. جرّب مقطع MP4 أو WebM متوافقًا.','Could not read this video. Try a compatible MP4 or WebM clip.'));return null;}
  var mode='normal',hd=true;
  try{
   final result=await showDialog<String>(context:context,barrierDismissible:false,builder:(ctx)=>StatefulBuilder(builder:(ctx,setEditor)=>Dialog(
    backgroundColor:Colors.black,insetPadding:EdgeInsets.zero,child:SizedBox.expand(child:SafeArea(child:Column(children:[
     Padding(padding:const EdgeInsets.fromLTRB(14,8,8,8),child:Row(children:[Icon(Icons.movie_creation_outlined,color:skin.accent),const SizedBox(width:9),Expanded(child:Text(t('معاينة الفيديو','Video preview'),style:TextStyle(color:skin.accent,fontSize:17,fontWeight:FontWeight.w900))),IconButton(onPressed:()=>Navigator.pop(ctx,null),icon:const Icon(Icons.close,color:Colors.white))])),
     Expanded(child:Center(child:Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),child:AspectRatio(aspectRatio:controller.value.aspectRatio>0?controller.value.aspectRatio:16/9,child:VideoPlayer(controller))))),
     Row(mainAxisAlignment:MainAxisAlignment.center,children:[
      IconButton(onPressed:()=>setEditor(()=>controller.value.isPlaying?controller.pause():controller.play()),icon:Icon(controller.value.isPlaying?Icons.pause_circle_filled:Icons.play_circle_fill,color:skin.accent,size:42)),
      IconButton(onPressed:()=>setEditor(()=>controller.seekTo(Duration.zero)),icon:Icon(Icons.replay_rounded,color:skin.accent,size:28))
     ]),
     Container(width:double.infinity,padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:const Color(0xFF171326),border:Border(top:BorderSide(color:skin.accent.withValues(alpha:.2)))),child:Column(children:[
      Row(children:[Expanded(child:Text(t('جودة الفيديو','Video quality'),style:TextStyle(color:skin.accent,fontWeight:FontWeight.w700))),Switch(value:hd,onChanged:(v)=>setEditor(()=>hd=v),activeThumbColor:skin.accent),Text('HD',style:TextStyle(color:skin.accent,fontWeight:FontWeight.w900))]),
      Wrap(spacing:7,children:[
       ChoiceChip(label:Text(t('عادية','Normal')),selected:mode=='normal',onSelected:(_)=>setEditor(()=>mode='normal')),
       ChoiceChip(label:Text(t('مرة واحدة','Once')),selected:mode=='once',onSelected:(_)=>setEditor(()=>mode='once')),
       ChoiceChip(label:Text(t('مرتين','Twice')),selected:mode=='twice',onSelected:(_)=>setEditor(()=>mode='twice')),
      ]),
      const SizedBox(height:10),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:()=>Navigator.pop(ctx,mode),icon:const Icon(Icons.send_rounded),label:Text(t('إرسال الفيديو','Send video'))))
     ]))
    ])))
   )));
   return result;
  }finally{await controller.dispose();}
 }
 Future<void> _pickVideo() async{
  try{
   final picked=await picker.pickVideo(source:ImageSource.gallery,maxDuration:const Duration(minutes:2));
   if(picked==null)return;
   final file=File(picked.path),name=picked.name.isNotEmpty?picked.name:File(picked.path).uri.pathSegments.last;
   final ext=name.split('.').last.toLowerCase();
   if(!['mp4','m4v','mov','webm'].contains(ext)){_show(t('صيغة الفيديو غير مدعومة','Unsupported video format'));return;}
   if(await file.length()>100*1024*1024){_show(t('الحد الأقصى 100 ميجابايت','Maximum size is 100 MB'));return;}
   final mode=await _previewVideoFile(file.path);if(mode==null)return;
   await _uploadVideoFile(file,name,mode=='normal'?'video':mode=='once'?'view_once':'view_twice',maxViews:mode=='twice'?2:1);
  }catch(e){_show(t('تعذر اختيار الفيديو: $e','Could not select video: $e'));}
 }
 Future<String> _signedSticker(String path){
   return urls.putIfAbsent('sticker:$path',(){
    if(widget.spaceId!=null&&path.startsWith('${widget.spaceId}/'))return db.storage.from('ours-stickers').createSignedUrl(path,900);
    return _signed(path);
   });
  }
  Future<Uint8List> _requestStickerCutout(Uint8List sourceBytes,String fileName)async{
   ui.Image? decodedSource;
   ui.Image? scaledSource;
   ui.Image? resultImage;
   try{
    // Keep ONNX input bounded: large camera photos can exhaust Android memory.
    decodedSource=await _decodeUiImage(sourceBytes);
    final longest=math.max(decodedSource.width,decodedSource.height);
    final scale=longest>1600?1600/longest:1.0;
    Uint8List input=sourceBytes;
    if(scale<1){
     final codec=await ui.instantiateImageCodec(sourceBytes,
      targetWidth:math.max(1,(decodedSource.width*scale).round()),
      targetHeight:math.max(1,(decodedSource.height*scale).round()));
     final frame=await codec.getNextFrame();
     scaledSource=frame.image;
     final encoded=await scaledSource.toByteData(format:ui.ImageByteFormat.png);
     codec.dispose();
     if(encoded==null)throw Exception('Could not resize source image');
     input=encoded.buffer.asUint8List();
    }
    // ONNX session is process-wide; initialize once and do not dispose after
    // every tap, which can race with another editor invocation.
    BackgroundRemover.instance.maxWorkingDimension=1280;
    await _oursStickerModelReady;
    resultImage=await BackgroundRemover.instance.removeBg(
     input,threshold:0.5,smoothMask:true,enhanceEdges:true);
    final data=await resultImage.toByteData(format:ui.ImageByteFormat.png);
    if(data==null)throw Exception('Could not encode transparent image');
    return data.buffer.asUint8List();
   }catch(error){
    throw Exception(t('تعذر القص الذكي على هذا الجهاز. جرّب صورة أصغر أو استخدم القص اليدوي.','Smart cutout failed on this device. Try a smaller image or use manual cutout.'));
   }finally{
    resultImage?.dispose();
    scaledSource?.dispose();
    decodedSource?.dispose();
   }
  }

  Future<void> _createSharedSticker()async{
   if(widget.spaceId==null){_show(t('تعذر تحديد مساحتكما','Could not find your shared space'));return;}
   try{
    final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['png','jpg','jpeg','webp'],withData:true);
    if(result==null||result.files.isEmpty)return;
    final file=result.files.single,sourceBytes=file.bytes??(file.path==null?null:await File(file.path!).readAsBytes());
    if(sourceBytes==null)throw Exception('Sticker data unavailable');
    final editedBytes=await showDialog<Uint8List>(context:context,barrierDismissible:false,builder:(_)=>_StickerMakerDialog(bytes:sourceBytes,sourceName:file.name,onAutoCutout:_requestStickerCutout,skin:skin,ar:Directionality.of(context)==ui.TextDirection.rtl));
    if(editedBytes==null||editedBytes.isEmpty)return;
    final bytes=editedBytes;
    final packController=TextEditingController(text:t('ملصقاتنا','OURS'));
    final nameController=TextEditingController(text:file.name.contains('.')?file.name.substring(0,file.name.lastIndexOf('.')):file.name);
    final authorController=TextEditingController(text:'OURS');
    final details=await showDialog<Map<String,String>>(context:context,builder:(ctx)=>AlertDialog(
     backgroundColor:skin.bg,
     title:Row(children:[Icon(Icons.auto_awesome_rounded,color:skin.accent),const SizedBox(width:8),Expanded(child:Text(t('استوديو إنشاء الملصق','Sticker creation studio'),style:TextStyle(color:skin.accent,fontWeight:FontWeight.w900,fontSize:17)))]),
     content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Container(height:164,decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(16),border:Border.all(color:skin.accent.withValues(alpha:.22))),child:ClipRRect(borderRadius:BorderRadius.circular(16),child:Image.memory(bytes,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Center(child:Icon(Icons.broken_image_outlined,color:skin.accent,size:34))))),
      const SizedBox(height:14),
      TextField(controller:nameController,maxLength:40,decoration:InputDecoration(labelText:t('اسم الملصق','Sticker name'),prefixIcon:Icon(Icons.sticky_note_2_outlined,color:skin.accent))),
      const SizedBox(height:8),
      TextField(controller:packController,maxLength:32,decoration:InputDecoration(labelText:t('اسم الحزمة','Pack name'),prefixIcon:Icon(Icons.folder_open_rounded,color:skin.accent))),
      const SizedBox(height:8),
      TextField(controller:authorController,maxLength:32,decoration:InputDecoration(labelText:t('اسم المؤلف','Author name'),prefixIcon:Icon(Icons.person_outline_rounded,color:skin.accent))),
      const SizedBox(height:4),
      Text(t('سيظهر الملصق في مكتبتكما ويمكن إضافته للمفضلة.','The sticker will appear in your shared library and can be favorited.'),style:TextStyle(color:skin.accent.withValues(alpha:.8),fontSize:11)),
     ])),
     actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),FilledButton.icon(onPressed:()=>Navigator.pop(ctx,{'pack':packController.text.trim(),'name':nameController.text.trim(),'author':authorController.text.trim()}),icon:const Icon(Icons.add_rounded),label:Text(t('إضافة الملصق','Add sticker')))],
    ));
    packController.dispose();nameController.dispose();authorController.dispose();
    final pack=details?['pack']??'',displayName=details?['name']??'',author=details?['author']??'OURS';
    if(pack.isEmpty||displayName.isEmpty)return;
    const mime='image/png';
    final safe=file.name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_').replaceAll(RegExp(r'\.[^.]+$'),'');
    final path='${widget.spaceId}/${uid}/${DateTime.now().microsecondsSinceEpoch}_${safe}.png';
    await db.storage.from('ours-stickers').uploadBinary(path,bytes,fileOptions:FileOptions(contentType:mime,upsert:false,cacheControl:'3600'));
    try{
     await db.from('duo_stickers').insert({'space_id':widget.spaceId,'created_by':uid,'sticker_type':'image','content':'OURS sticker','storage_path':path,'pack_name':pack,'display_name':displayName,'author_name':author.isEmpty?'OURS':author,'pack_cover_path':path,'is_animated':false});
     _show(t('تمت إضافة الملصق إلى الحزمة','Sticker added to the pack'));
    }catch(_){await db.storage.from('ours-stickers').remove([path]);rethrow;}
   }catch(e){_show(t('تعذر إضافة الملصق: $e','Could not add sticker: $e'));}
  }
  
Future<void> _sendAnimatedSticker()async{
   List<Map<String,dynamic>> catalogue;
   try{catalogue=await _loadOursAnimatedStickerCatalog();}
   catch(e){_show(t('تعذر فتح مكتبة الملصقات المتحركة','Could not open animated sticker library'));return;}
   final search=TextEditingController();
   final prefs=await SharedPreferences.getInstance();
   final favoriteKey='ours_animated_sticker_favorites_${uid}';
   final favorites=(prefs.getStringList(favoriteKey)??<String>[]).toSet();
   var selectedPack='all';
   final packs=<String>{'all','favorites',...catalogue.map((x)=>(x['pack_name']??'OURS').toString())}.toList();
   final chosen=await showModalBottomSheet<Map<String,dynamic>>(context:context,backgroundColor:skin.bg,showDragHandle:true,isScrollControlled:true,builder:(ctx)=>StatefulBuilder(builder:(ctx,setModal){
    final query=search.text.trim().toLowerCase();
    final visible=catalogue.where((item){
     final name=(item['name']??'').toString().toLowerCase();
     final pack=(item['pack_name']??'OURS').toString();
     final id=(item['id']??'').toString();
     return (query.isEmpty||name.contains(query)||pack.toLowerCase().contains(query)||id.contains(query))&&(selectedPack=='all'||(selectedPack=='favorites'?favorites.contains(id):pack==selectedPack));
    }).toList(growable:false);
    return SafeArea(child:SizedBox(height:MediaQuery.of(ctx).size.height*.80,child:Column(children:[
     Padding(padding:const EdgeInsets.fromLTRB(14,10,14,7),child:Row(children:[Expanded(child:Text(t('الملصقات المتحركة','Animated stickers'),style:TextStyle(color:skin.accent,fontSize:17,fontWeight:FontWeight.w900))),Icon(Icons.animation_rounded,color:skin.accent,size:21)])),
     Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:5),child:TextField(controller:search,onChanged:(_)=>setModal((){}),decoration:InputDecoration(hintText:t('ابحث عن ملصق أو حزمة','Search stickers or packs'),prefixIcon:Icon(Icons.search,color:skin.accent),filled:true,fillColor:skin.partner,border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none)))),
     SizedBox(height:42,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:12),children:packs.map((pack)=>Padding(padding:const EdgeInsetsDirectional.only(end:7),child:ChoiceChip(label:Text(pack=='all'?t('الكل','All'):pack=='favorites'?t('المفضلة','Favorites'):pack),selected:selectedPack==pack,onSelected:(_)=>setModal(()=>selectedPack=pack),selectedColor:skin.accent,backgroundColor:skin.partner,labelStyle:TextStyle(color:selectedPack==pack?skin.bg:Colors.white,fontSize:10)))).toList())),
     Expanded(child:visible.isEmpty?Center(child:Text(t('لا توجد نتائج','No results'),style:TextStyle(color:skin.accent))):GridView.builder(padding:const EdgeInsets.all(12),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:3,childAspectRatio:.9,crossAxisSpacing:8,mainAxisSpacing:8),itemCount:visible.length,itemBuilder:(ctx,i){
      final item=visible[i],id=item['id'].toString(),favorite=favorites.contains(id);
      return Container(decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(14),border:Border.all(color:skin.accent.withValues(alpha:.16))),child:Stack(children:[
       Positioned.fill(child:InkWell(borderRadius:BorderRadius.circular(14),onTap:()=>Navigator.pop(ctx,item),child:Padding(padding:const EdgeInsets.fromLTRB(5,7,5,25),child:Image.asset(item['asset'].toString(),fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent))))),
       Positioned(left:3,right:3,bottom:3,child:Text((item['name']??'Sticker').toString(),maxLines:1,overflow:TextOverflow.ellipsis,textAlign:TextAlign.center,style:TextStyle(color:skin.accent,fontSize:8))),
       Positioned(top:0,right:0,child:IconButton(padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:26,height:26),onPressed:()async{if(favorite){favorites.remove(id);}else{favorites.add(id);}await prefs.setStringList(favoriteKey,favorites.toList());setModal((){});},icon:Icon(favorite?Icons.star_rounded:Icons.star_border_rounded,color:favorite?const Color(0xFFFFD66B):skin.accent,size:16))),
      ]));
     })),
     Padding(padding:const EdgeInsets.fromLTRB(12,3,12,8),child:Text('Stickers by mssgs-stickers.com',style:TextStyle(color:skin.accent.withValues(alpha:.7),fontSize:10))),
    ])));
   }));
   search.dispose();
   if(chosen==null)return;
   try{await db.from('duo_direct_messages').insert({'conversation_id':widget.conversationId,'sender_id':uid,'body':'mssgs:${chosen['id']}','message_type':'sticker','file_name':chosen['name']??'Animated sticker','mime_type':'image/gif'});}
   catch(e){_show(t('تعذر إرسال الملصق المتحرك: $e','Could not send animated sticker: $e'));}
  }

Future<void> _sendSticker() async{
   if(widget.spaceId==null){
    final recent=messages.where((m)=>m['message_type']=='sticker'&&(m['body']??'').toString().isNotEmpty&&m['body']!='[viewed]').toList().reversed.toList();
    final chosen=await showModalBottomSheet<String>(context:context,backgroundColor:skin.bg,showDragHandle:true,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
     ListTile(leading:Icon(Icons.add_photo_alternate_outlined,color:skin.accent),title:Text(t('إضافة ملصق','Add sticker')),onTap:()=>Navigator.pop(ctx,'__add__')),
     ListTile(leading:Icon(Icons.animation_rounded,color:skin.accent),title:Text(t('الملصقات المتحركة','Animated stickers')),onTap:()=>Navigator.pop(ctx,'__animated__')),
     ...recent.map((m)=>ListTile(leading:Icon(Icons.sticky_note_2_outlined,color:skin.accent),title:Text((m['file_name']??m['body']).toString()),onTap:()=>Navigator.pop(ctx,m['body'].toString())))
    ])));
    if(chosen==null)return;if(chosen=='__animated__'){await _sendAnimatedSticker();return;}if(chosen=='__add__'){await _uploadSelfStickerFallback();return;}
    await db.from('duo_direct_messages').insert({'conversation_id':widget.conversationId,'sender_id':uid,'body':chosen,'message_type':'sticker'});return;
   }
   final searchController=TextEditingController();
   List<Map<String,dynamic>> stickers=[];final favorites=<String>{};
   urls.removeWhere((key,_)=>key.startsWith('sticker:'));
   try{
    final data=await db.from('duo_stickers').select('id,pack_name,display_name,storage_path,is_animated,created_at').eq('space_id',widget.spaceId!).order('created_at',ascending:false);
    stickers=List<Map<String,dynamic>>.from(data);
    final fav=await db.from('duo_sticker_favorites').select('sticker_id').eq('user_id',uid);
    favorites.addAll(List<Map<String,dynamic>>.from(fav).map((x)=>x['sticker_id'].toString()));
   }catch(e){_show(t('تعذر تحميل مكتبة الملصقات','Could not load sticker library'));return;}
   var selectedPack='all';
   final packs=<String>{'all','recent','favorites',...stickers.map((x)=>(x['pack_name']??'OURS').toString())}.toList();
   final chosen=await showModalBottomSheet<String>(context:context,backgroundColor:skin.bg,showDragHandle:true,isScrollControlled:true,builder:(ctx)=>StatefulBuilder(builder:(ctx,setModal){
    final query=searchController.text.trim().toLowerCase();
    final visible=stickers.where((x){
     final name=(x['display_name']??'').toString().toLowerCase();
     final pack=(x['pack_name']??'OURS').toString().toLowerCase();
     final matchesQuery=query.isEmpty||name.contains(query)||pack.contains(query);
     final matchesPack=selectedPack=='all'||(selectedPack=='recent'?true:selectedPack=='favorites'?favorites.contains(x['id'].toString()):pack==selectedPack.toLowerCase());
     return matchesQuery&&matchesPack;
    }).toList();
    return SafeArea(child:SizedBox(height:MediaQuery.of(ctx).size.height*.72,child:Column(children:[
     Padding(padding:const EdgeInsets.fromLTRB(14,12,14,6),child:Row(children:[Expanded(child:Text(t('مكتبة ملصقات OURS','OURS Sticker Library'),style:TextStyle(color:skin.accent,fontSize:17,fontWeight:FontWeight.w900))),IconButton(tooltip:'Animated stickers',onPressed:()=>Navigator.pop(ctx,'__animated__'),icon:Icon(Icons.animation_rounded,color:skin.accent)),IconButton(onPressed:()=>Navigator.pop(ctx,'__add__'),icon:Icon(Icons.add_photo_alternate_outlined,color:skin.accent))])),
      Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:5),child:TextField(controller:searchController,onChanged:(_)=>setModal((){}),decoration:InputDecoration(hintText:t('ابحث عن ملصق أو حزمة','Search stickers or packs'),prefixIcon:Icon(Icons.search,color:skin.accent),filled:true,fillColor:skin.partner,border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none)))),
     SizedBox(height:42,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:12),children:packs.map((pack)=>Padding(padding:const EdgeInsetsDirectional.only(end:7),child:ChoiceChip(label:Text(pack=='all'?t('الكل','All'):pack=='recent'?t('الأحدث','Recent'):pack=='favorites'?t('المفضلة','Favorites'):pack),selected:selectedPack==pack,onSelected:(_)=>setModal(()=>selectedPack=pack),selectedColor:skin.accent,backgroundColor:skin.partner,labelStyle:TextStyle(color:selectedPack==pack?skin.bg:Colors.white,fontSize:11)))).toList())),
     Expanded(child:visible.isEmpty?Center(child:Text(t('لا توجد ملصقات في هذه الحزمة بعد','No stickers in this pack yet'),style:TextStyle(color:skin.accent))):GridView.builder(padding:const EdgeInsets.all(12),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:3,childAspectRatio:.82,crossAxisSpacing:9,mainAxisSpacing:9),itemCount:visible.length,itemBuilder:(ctx,i){
      final item=visible[i],id=item['id'].toString(),path=item['storage_path'].toString(),name=(item['display_name']??'OURS').toString(),favorite=favorites.contains(id);
      return Container(decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(15),border:Border.all(color:skin.accent.withValues(alpha:.18))),child:Stack(children:[
       Positioned.fill(child:InkWell(borderRadius:BorderRadius.circular(15),onTap:()=>Navigator.pop(ctx,'send:$id'),child:Padding(padding:const EdgeInsets.fromLTRB(6,8,6,28),child:FutureBuilder<String>(future:_signedSticker(path),builder:(c,s)=>s.hasData?Image.network(s.data!,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent)):Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:2)))))),
       Positioned(left:3,right:3,bottom:3,child:Text(name,maxLines:1,overflow:TextOverflow.ellipsis,textAlign:TextAlign.center,style:TextStyle(color:skin.accent,fontSize:9))),
       Positioned(top:0,right:0,child:IconButton(padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:28,height:28),onPressed:()async{
        try{if(favorite){await db.from('duo_sticker_favorites').delete().eq('sticker_id',id).eq('user_id',uid);setModal((){favorites.remove(id);});}else{await db.from('duo_sticker_favorites').insert({'sticker_id':id,'user_id':uid});setModal((){favorites.add(id);});}}catch(_){_show(t('تعذر تحديث المفضلة','Could not update favorites'));}
       },icon:Icon(favorite?Icons.star_rounded:Icons.star_border_rounded,color:favorite?const Color(0xFFFFD66B):skin.accent,size:18)))
      ]));
     }))
    ])));
   }));
   searchController.dispose();
   if(chosen==null)return;
   if(chosen=='__animated__'){await _sendAnimatedSticker();return;}
   if(chosen=='__add__'){await _createSharedSticker();return;}
   if(chosen.startsWith('send:')){
    final id=chosen.substring(5),sticker=stickers.firstWhere((x)=>x['id'].toString()==id);
    try{await db.from('duo_direct_messages').insert({'conversation_id':widget.conversationId,'sender_id':uid,'body':sticker['storage_path'],'message_type':'sticker','file_name':sticker['display_name'],'mime_type':sticker['is_animated']==true?'image/gif':'image/png'});}
    catch(e){_show(t('تعذر إرسال الملصق: $e','Could not send sticker: $e'));}
   }
  }
  Future<void> _uploadSelfStickerFallback()async{
   try{final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['png','jpg','jpeg','webp','gif'],withData:true);if(result==null||result.files.isEmpty)return;final file=result.files.single,bytes=file.bytes??(file.path==null?null:await File(file.path!).readAsBytes());if(bytes==null)return;await _upload(bytes,'sticker_'+DateTime.now().millisecondsSinceEpoch.toString()+'.'+file.name.split('.').last.toLowerCase(),'sticker');}
   catch(e){_show(t('تعذر إضافة الملصق: $e','Could not add sticker: $e'));}
  }
 Future<void> _saveVideoLocally(String path,{String? fileName,void Function(double?)? onProgress}) async {
  try {
   if(path.isEmpty||path=='[viewed]')return;
   onProgress?.call(0);
   final url=await _signed(path);
   final client=HttpClient();
   late Uint8List bytes;
   try{
    final request=await client.getUrl(Uri.parse(url));
    final response=await request.close();
    if(response.statusCode<200||response.statusCode>=300)throw Exception('Download failed');
    final builder=BytesBuilder(copy:false);
    final total=response.contentLength;
    var received=0;
    await for(final chunk in response){builder.add(chunk);received+=chunk.length;onProgress?.call(total>0?(received/total).clamp(0.0,1.0):null);}
    bytes=builder.takeBytes();onProgress?.call(1);
   }finally{client.close();}
   if(bytes.isEmpty)throw Exception('Empty video');
   final tempDir=await getTemporaryDirectory();
   final ext=(fileName??path.split('/').last).split('.').last.toLowerCase();
   final safeExt=RegExp(r'^[a-z0-9]{2,5}$').hasMatch(ext)?ext:'mp4';
   final tempFile=File('${tempDir.path}/OURS_video_${DateTime.now().millisecondsSinceEpoch}.$safeExt');
   await tempFile.writeAsBytes(bytes,flush:true);
   try{await Gal.putVideo(tempFile.path);}finally{if(await tempFile.exists())await tempFile.delete();}
   if(!mounted)return;
   _show(t('تم حفظ الفيديو في معرض الجهاز','Video saved to device gallery'));
  }catch(e){
   if(mounted)_show(t('تعذر حفظ الفيديو: $e','Could not save video: $e'));
  }
 }
 Future<void> _playVideo(String path,{String? messageId,File? localFile}) async{
  VideoPlayerController? controller;
  final replyController=TextEditingController();
  final message=messageId==null?null:messages.firstWhere((m)=>m['id'].toString()==messageId,orElse:()=>{});
  try{
   if(localFile==null&&(path.isEmpty||path=='[viewed]'))throw Exception('Video is unavailable');
   controller=localFile!=null?VideoPlayerController.file(localFile):VideoPlayerController.networkUrl(Uri.parse(await _signed(path)));
   await controller.initialize().timeout(const Duration(seconds:35));
   final player=controller;
   if(!mounted){await player.dispose();return;}
   await player.setLooping(false);
   StateSetter? refreshModal;
   void refreshPlayer(){if(mounted&&player.value.isInitialized)refreshModal?.call((){});}
   player.addListener(refreshPlayer);
   try{
    await showDialog<void>(context:context,barrierDismissible:false,barrierColor:Colors.black,builder:(dialogContext)=>StatefulBuilder(builder:(dialogContext,setModal){
     refreshModal=setModal;
     final duration=player.value.duration,current=player.value.position;
     final max=duration.inMilliseconds>0?duration.inMilliseconds.toDouble():1.0;
     final progress=current.inMilliseconds.toDouble().clamp(0.0,max);
     String clock(Duration value)=>'${value.inMinutes.toString().padLeft(2,'0')}:${(value.inSeconds%60).toString().padLeft(2,'0')}';
     void toggle(){setModal((){player.value.isPlaying?player.pause():player.play();});}
      return Dialog.fullscreen(backgroundColor:const Color(0xFF08070D),child:SafeArea(child:Column(children:[
       Expanded(child:LayoutBuilder(builder:(ctx,c){
        final ratio=player.value.aspectRatio>0?player.value.aspectRatio:16/9;
        var width=c.maxWidth,height=width/ratio;
        if(height>c.maxHeight){height=c.maxHeight;width=height*ratio;}
        final duration=player.value.duration,current=player.value.position,max=duration.inMilliseconds>0?duration.inMilliseconds.toDouble():1.0;
        final progress=current.inMilliseconds.toDouble().clamp(0.0,max);
        String clock(Duration value)=>'${value.inMinutes.toString().padLeft(2,'0')}:${(value.inSeconds%60).toString().padLeft(2,'0')}';
        return Stack(fit:StackFit.expand,children:[
         Center(child:SizedBox(width:width,height:height,child:VideoPlayer(player))),
         if(message!=null&&message.isNotEmpty)Positioned(top:0,left:0,right:0,child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withValues(alpha:.72),Colors.transparent])),child:_mediaViewerHeader(dialogContext,message,video:true,close:()=>Navigator.pop(dialogContext)))),
         Positioned(left:12,right:12,bottom:12,child:Container(padding:const EdgeInsets.fromLTRB(12,7,12,7),decoration:BoxDecoration(color:Colors.black.withValues(alpha:.68),borderRadius:BorderRadius.circular(22),border:Border.all(color:skin.accent.withValues(alpha:.25))),child:Column(mainAxisSize:MainAxisSize.min,children:[
          Row(children:[Text(clock(current),style:const TextStyle(color:Colors.white,fontSize:10,fontFeatures:[FontFeature.tabularFigures()])),Expanded(child:Slider(value:progress,min:0,max:max,onChanged:(v)=>setModal(()=>player.seekTo(Duration(milliseconds:v.round()))),activeColor:skin.accent,inactiveColor:Colors.white30)),Text(clock(duration),style:TextStyle(color:Colors.white.withValues(alpha:.72),fontSize:10,fontFeatures:[FontFeature.tabularFigures()]))]),
          Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
           IconButton(onPressed:()=>setModal(()=>player.seekTo(Duration(seconds:(current.inSeconds-10).clamp(0,duration.inSeconds).toInt()))),icon:const Icon(Icons.replay_10_rounded,color:Colors.white,size:23)),
           IconButton(onPressed:()=>setModal(()=>player.seekTo(Duration.zero)),icon:const Icon(Icons.restart_alt_rounded,color:Colors.white70,size:22)),
           InkWell(onTap:toggle,borderRadius:BorderRadius.circular(40),child:Container(width:48,height:48,decoration:BoxDecoration(shape:BoxShape.circle,gradient:LinearGradient(colors:[skin.accent,Color.lerp(skin.accent,skin.partner,.42)!])),child:Icon(player.value.isPlaying?Icons.pause_rounded:Icons.play_arrow_rounded,color:skin.bg,size:29))),
           IconButton(onPressed:()=>setModal(()=>player.seekTo(Duration(seconds:(current.inSeconds+10).clamp(0,duration.inSeconds).toInt()))),icon:const Icon(Icons.forward_10_rounded,color:Colors.white,size:23)),
           PopupMenuButton<double>(color:skin.partner,onSelected:(v)=>setModal(()=>player.setPlaybackSpeed(v)),itemBuilder:(_)=>[.5,.75,1.0,1.25,1.5,2.0].map<PopupMenuEntry<double>>((v)=>PopupMenuItem<double>(value:v,child:Text('${v}x',style:const TextStyle(color:Colors.white)))).toList(),child:Padding(padding:const EdgeInsets.all(8),child:Text('${player.value.playbackSpeed}x',style:TextStyle(color:skin.accent,fontWeight:FontWeight.w800)))),
          ]),
         ]))),
        ]);
       })),
      if(message!=null&&message.isNotEmpty)_mediaReplyComposer(controller:replyController,message:message,onSend:(){final text=replyController.text.trim();if(text.isEmpty||sending)return;Navigator.pop(dialogContext);if(!mounted)return;setState(()=>replyTo=Map<String,dynamic>.from(message));input.text=text;_sendText();}),
     ])));
    }));
   }finally{player.removeListener(refreshPlayer);}
  }catch(e){_show(t('تعذر تشغيل الفيديو. تحقق من الاتصال.','Could not play video. Check your connection.'));}
  finally{await controller?.dispose();replyController.dispose();}
 }


 Future<void> _consumeTemporaryMedia(String messageId) async{
  VideoPlayerController? videoController;
  final replyController=TextEditingController();
  try{
   final media=messages.firstWhere((m)=>m['id'].toString()==messageId,orElse:()=>{});
   if(media.isEmpty)return;
   final isVideo=_oursMessageIsVideo(media);
   final originalPath=(media['body']??'').toString();
   if(originalPath.isEmpty||originalPath=='[viewed]'){_show(t('انتهت مرات مشاهدة هذه الوسائط','No views left for this media'));await _load();return;}
   final localPath=(media['local_file_path']??media['local_path']??'').toString();
   final localFile=localPath.isNotEmpty&&File(localPath).existsSync()?File(localPath):null;
   final url=localFile==null?await _signed(originalPath):'';
   if(isVideo){videoController=localFile!=null?VideoPlayerController.file(localFile):VideoPlayerController.networkUrl(Uri.parse(url));await videoController.initialize().timeout(const Duration(seconds:35));await videoController.setLooping(false);await videoController.setVolume(1.0);}
   final consumedPath=await db.rpc('consume_ours_temporary_media',params:{'p_message_id':messageId}) as String?;
   if(consumedPath==null||consumedPath.isEmpty){await videoController?.dispose();videoController=null;_show(t('انتهت مرات مشاهدة هذه الوسائط','No views left for this media'));await _load();return;}
   final player=videoController;
   if(!mounted)return;
   StateSetter? refreshTemporaryVideo;
   if(isVideo&&player!=null){player.addListener((){if(mounted)refreshTemporaryVideo?.call((){});});await player.play();}
   await showDialog<void>(context:context,barrierColor:Colors.black,builder:(dialogContext)=>StatefulBuilder(builder:(dialogContext,setModal){refreshTemporaryVideo=setModal;return Dialog.fullscreen(
    backgroundColor:const Color(0xFF08070D),
     child:SafeArea(child:Column(children:[
      Expanded(child:LayoutBuilder(builder:(ctx,c){
       if(!isVideo||player==null)return Stack(fit:StackFit.expand,children:[InteractiveViewer(minScale:1,maxScale:5,child:SizedBox(width:c.maxWidth,height:c.maxHeight,child:localFile!=null?Image.file(localFile,fit:BoxFit.contain,filterQuality:FilterQuality.high):Image.network(url,fit:BoxFit.contain,filterQuality:FilterQuality.high,errorBuilder:(_,__,___)=>Center(child:Text(t('تعذر تحميل الصورة','Image failed to load'),style:const TextStyle(color:Colors.white)))))),Positioned(top:0,left:0,right:0,child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withValues(alpha:.72),Colors.transparent])),child:_mediaViewerHeader(dialogContext,media,video:false,url:url,close:()=>Navigator.pop(dialogContext))))]);
       final ratio=player.value.aspectRatio>0?player.value.aspectRatio:16/9;var width=c.maxWidth,height=width/ratio;if(height>c.maxHeight){height=c.maxHeight;width=height*ratio;}
       return Stack(fit:StackFit.expand,children:[
        Center(child:SizedBox(width:width,height:height,child:VideoPlayer(player))),
        Positioned(top:0,left:0,right:0,child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withValues(alpha:.72),Colors.transparent])),child:_mediaViewerHeader(dialogContext,media,video:true,url:url,close:()=>Navigator.pop(dialogContext)))),
        Positioned(left:12,right:12,bottom:12,child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),decoration:BoxDecoration(color:Colors.black.withValues(alpha:.72),borderRadius:BorderRadius.circular(22),border:Border.all(color:skin.accent.withValues(alpha:.24))),child:Column(mainAxisSize:MainAxisSize.min,children:[
         Row(children:[Text('${player.value.position.inMinutes.toString().padLeft(2,'0')}:${(player.value.position.inSeconds%60).toString().padLeft(2,'0')}',style:const TextStyle(color:Colors.white,fontSize:10)),Expanded(child:Slider(value:player.value.duration.inMilliseconds>0?player.value.position.inMilliseconds.toDouble().clamp(0,player.value.duration.inMilliseconds.toDouble()):0,min:0,max:player.value.duration.inMilliseconds>0?player.value.duration.inMilliseconds.toDouble():1,onChanged:(v)=>setModal(()=>player.seekTo(Duration(milliseconds:v.round()))),activeColor:skin.accent,inactiveColor:Colors.white30)),Text('${player.value.duration.inMinutes.toString().padLeft(2,'0')}:${(player.value.duration.inSeconds%60).toString().padLeft(2,'0')}',style:TextStyle(color:Colors.white.withValues(alpha:.72),fontSize:10))]),
         Row(mainAxisAlignment:MainAxisAlignment.center,children:[IconButton(onPressed:()=>setModal(()=>player.seekTo(Duration.zero)),icon:Icon(Icons.replay_rounded,color:skin.accent)),IconButton(onPressed:()=>setModal(()=>player.value.isPlaying?player.pause():player.play()),icon:Icon(player.value.isPlaying?Icons.pause_circle_filled_rounded:Icons.play_circle_fill_rounded,color:skin.accent,size:40))])
        ]))),
       ]);
      })),
     _mediaReplyComposer(controller:replyController,message:media,onSend:(){final text=replyController.text.trim();if(text.isEmpty||sending)return;Navigator.pop(dialogContext);if(!mounted)return;setState(()=>replyTo=Map<String,dynamic>.from(media));input.text=text;_sendText();}),
    ])),
   );}),);
   final row=await db.from('duo_direct_messages').select('view_count,max_views').eq('id',messageId).maybeSingle();
   final count=(row?['view_count'] as num?)?.toInt()??1,limit=(row?['max_views'] as num?)?.toInt()??1;
   if(count>=limit)await db.storage.from(_bucket).remove([consumedPath]);
   if(mounted)await _load();
  }catch(e){_show(t('تعذر فتح الوسائط: $e','Could not open media: $e'));}
  finally{await videoController?.dispose();replyController.dispose();}
 }


 Future<void> _showAttachments() async{
  final choice=await showModalBottomSheet<String>(context:context,backgroundColor:skin.bg,showDragHandle:true,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(18,8,18,22),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text(t('إرسال الوسائط','Share media'),style:TextStyle(color:skin.accent,fontSize:18,fontWeight:FontWeight.w800)),
   const SizedBox(height:5),Text(t('اختر ما تريد مشاركته','Choose what you want to share'),style:TextStyle(color:skin.accent.withValues(alpha:.65),fontSize:12)),
   const SizedBox(height:16),
   Row(children:[
    Expanded(child:_attachmentTile(ctx,'image',Icons.photo_rounded,t('صورة','Photo'),t('إرسال الصور','Send photos'),const Color(0xFF9C83F5))),
    const SizedBox(width:10),Expanded(child:_attachmentTile(ctx,'video',Icons.play_circle_rounded,t('فيديو','Video'),t('إرسال المقاطع','Send videos'),const Color(0xFFDB9D58))),
   ]),
   const SizedBox(height:10),
   Row(children:[
    Expanded(child:_attachmentTile(ctx,'file',Icons.insert_drive_file_rounded,t('ملف','File'),t('مستندات وملفات','Documents'),const Color(0xFF67B9D4))),
    const SizedBox(width:10),Expanded(child:_attachmentTile(ctx,'sticker',Icons.stars_rounded,t('ملصقات','Stickers'),t('ملصقات OURS','OURS stickers'),const Color(0xFFE58BB7))),
   ])
  ]))));
  if(choice==null)return;
  switch(choice){case 'image':await _pickImageWithMode();break;case 'video':await _pickVideo();break;case 'file':await _pickFile();break;case 'sticker':await _sendSticker();break;}
 }
 Widget _attachmentTile(BuildContext ctx,String value,IconData icon,String title,String subtitle,Color color){
  return InkWell(onTap:()=>Navigator.pop(ctx,value),borderRadius:BorderRadius.circular(18),child:Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:color.withValues(alpha:.11),border:Border.all(color:color.withValues(alpha:.27)),borderRadius:BorderRadius.circular(18)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Container(width:44,height:44,decoration:BoxDecoration(color:color.withValues(alpha:.2),borderRadius:BorderRadius.circular(14)),child:Icon(icon,color:color,size:24)),const SizedBox(height:11),Text(title,style:TextStyle(color:skin.accent,fontWeight:FontWeight.w800)),const SizedBox(height:4),Text(subtitle,style:TextStyle(color:skin.accent.withValues(alpha:.65),fontSize:11))])));
 }
 Future<void> _pickFile() async{
  try{
   final result=await FilePicker.platform.pickFiles(withData:false);
   if(result==null||result.files.isEmpty)return;
   final file=result.files.single,mime=_mime(file.name);
   if(mime.startsWith('video/')&&file.path!=null){await _uploadVideoFile(File(file.path!),file.name,'file');return;}
   final bytes=file.bytes??(file.path==null?null:await File(file.path!).readAsBytes());
   if(bytes==null)throw Exception('No file data');
   await _upload(bytes,file.name,'file');
  }catch(e){_show(t('تعذر اختيار الملف: $e','Could not select file: $e'));}
 }
 Future<void> _startRecording() async{
  final r=recorder??=AudioRecorder();
  try{if(!await r.hasPermission()){_show(t('اسمح باستخدام الميكروفون أولًا','Allow microphone access first'));return;}
   final d=await getTemporaryDirectory();final p=d.path+'/ours_'+DateTime.now().microsecondsSinceEpoch.toString()+'.m4a';
   await r.start(const RecordConfig(encoder:AudioEncoder.aacLc,bitRate:96000,sampleRate:44100,numChannels:1,echoCancel:true,noiseSuppress:true),path:p);
   if(mounted){recordingTimer?.cancel();recordingStartedAt=DateTime.now();recordingElapsed=Duration.zero;_recordingClock.value=Duration.zero;setState((){recordingPath=p;recording=true;});recordingTimer=Timer.periodic(const Duration(seconds:1),(_){if(!mounted||recordingStartedAt==null)return;final elapsed=DateTime.now().difference(recordingStartedAt!);_recordingClock.value=elapsed;setState(()=>recordingElapsed=elapsed);});}
  }catch(e){_show(t('تعذر بدء التسجيل: $e','Could not start recording: $e'));}
 }
 Future<void> _cancelRecording() async{
  recordingTimer?.cancel();recordingStartedAt=null;recordingElapsed=Duration.zero;_recordingClock.value=Duration.zero;
  final p=recordingPath;try{await recorder?.cancel();if(p!=null&&await File(p).exists())await File(p).delete();}catch(_){}
  if(mounted)setState((){recording=false;recordingPath=null;});
 }
 Future<void> _sendRecording() async{
  final r=recorder;if(r==null||!recording)return;recordingTimer?.cancel();recordingStartedAt=null;recordingElapsed=Duration.zero;_recordingClock.value=Duration.zero;setState((){sending=true;recording=false;});String? p;
  try{p=await r.stop();if(p==null)throw Exception('Recording unavailable');final f=File(p);if(!await f.exists())throw Exception('Recording not found');
   await _upload(await f.readAsBytes(),'voice_'+DateTime.now().millisecondsSinceEpoch.toString()+'.m4a','audio',showUploading:false);
  }catch(e){_show(t('تعذر إرسال التسجيل: $e','Could not send recording: $e'));}
  finally{recordingTimer?.cancel();recordingStartedAt=null;recordingElapsed=Duration.zero;_recordingClock.value=Duration.zero;if(p!=null&&await File(p).exists())await File(p).delete();if(mounted)setState((){sending=false;recordingPath=null;});}
 }
 Future<String> _signed(String path){
  final old=urls[path];if(old!=null)return old;final f=db.storage.from(_bucket).createSignedUrl(path,900);urls[path]=f;
  f.then((_){Future<void>.delayed(const Duration(minutes:10),(){if(identical(urls[path],f)){urls.remove(path);if(mounted)setState((){});}});},onError:(_){if(identical(urls[path],f))urls.remove(path);});return f;
 }
 Future<void> _openFile(String path) async{
  try{final url=await _signed(path);if(!await launchUrl(Uri.parse(url),mode:LaunchMode.externalApplication))_show(t('تعذر فتح الملف','Could not open file'));}
  catch(e){_show(t('تعذر فتح الملف: $e','Could not open file: $e'));}
 }
 Future<void> _downloadFile(String path,{String? name})async{
  HttpClient? client;
  try{
   final url=await _signed(path);client=HttpClient();
   final request=await client.getUrl(Uri.parse(url));final response=await request.close();
   if(response.statusCode<200||response.statusCode>=300)throw Exception('Download failed');
   final total=response.contentLength;var received=0;final bytes=BytesBuilder(copy:false);
   if(mounted)setState((){downloadProgress=total>0?0.0:null;downloading=true;});
   await for(final chunk in response){
    bytes.add(chunk);received+=chunk.length;
    if(mounted)setState(()=>downloadProgress=total>0?(received/total).clamp(0.0,1.0):null);
   }
   final fileName=(name?.trim().isNotEmpty==true?name!:path.split('/').last);
   final saved=await PublicFileSaver().save(bytes:bytes.takeBytes(),fileName:fileName);
   if(saved?.isSuccess==true){_show(t('تم حفظ الملف في التنزيلات','File saved to Downloads'));}
  }catch(e){_show(t('تعذر تحميل الملف. حاول مجددًا.','Could not download file. Try again.'));}
  finally{client?.close(force:true);if(mounted)setState((){downloadProgress=null;downloading=false;});}
 }
String _time(dynamic v){final d=DateTime.tryParse(v?.toString()??'')?.toLocal();return d==null?'':_oursMessageTimestamp(d,ar);}
 String _dateLabel(DateTime date){
  final today=DateUtils.dateOnly(DateTime.now()),day=DateUtils.dateOnly(date);
  if(day==today)return t('اليوم','Today');
  if(day==today.subtract(const Duration(days:1)))return t('أمس','Yesterday');
  return _oursDate(day,ar);
 }
 Future<void> _callInfo(bool video) async{
  await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:const Color(0xFF29213D),icon:Icon(video?Icons.videocam_outlined:Icons.call_outlined,color:_gold),
   title:Text(t('المكالمات قيد التجهيز','Calls are being prepared')),
   content:Text(t('تشغيل المكالمات يحتاج ربط خدمة اتصال آمنة وإعداد مفاتيحها على الخادم. لن نعرض اتصالًا وهميًا.','Real calls require a secure calling provider and server-side credentials. We will not simulate a fake call.')),
   actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('حسنًا','OK')))]));
 }

 Future<void> _loadReactions() async{
  try{
   final rows=await db.from('ours_direct_message_reactions').select('message_id,user_id,emoji').eq('conversation_id',widget.conversationId).timeout(const Duration(seconds:7));
   final grouped=<String,List<Map<String,dynamic>>>{};
   for(final row in rows){grouped.putIfAbsent(row['message_id'].toString(),()=>[]).add(Map<String,dynamic>.from(row));}
   if(mounted)setState(()=>messageReactions..clear()..addAll(grouped));
  }catch(_){}
 }
 Future<void> _toggleReaction(Map<String,dynamic> message,String emoji) async{
  final id=message['id']?.toString()??'';
  if(id.isEmpty||message['local_pending']==true||_reactionBusyIds.contains(id))return;
  _reactionBusyIds.add(id);
  final previous=List<Map<String,dynamic>>.from(messageReactions[id]??const []);
  final mine=previous.where((r)=>r['user_id'].toString()==uid).toList();
  final existing=mine.isEmpty?null:mine.first;
  final remove=existing!=null&&existing['emoji']==emoji;
  final optimistic=previous.where((r)=>r['user_id'].toString()!=uid).toList();
  if(!remove)optimistic.add({'message_id':id,'conversation_id':widget.conversationId,'user_id':uid,'emoji':emoji});
  if(mounted)setState(()=>messageReactions[id]=optimistic);
  HapticFeedback.selectionClick();
  try{
   if(remove){
    await db.from('ours_direct_message_reactions').delete().eq('message_id',id).eq('user_id',uid);
   }else{
    await db.from('ours_direct_message_reactions').upsert({'message_id':id,'conversation_id':widget.conversationId,'user_id':uid,'emoji':emoji},onConflict:'message_id,user_id');
   }
  }catch(_){
   if(mounted)setState(()=>messageReactions[id]=previous);
   _show(t('تعذر حفظ التفاعل. تحقق من الاتصال وحاول مجددًا.','Could not save reaction. Check your connection and try again.'));
  }finally{
   _reactionBusyIds.remove(id);
  }
 }
 Widget _reactionBadges(String messageId){
  final rows=messageReactions[messageId]??const <Map<String,dynamic>>[];
  if(rows.isEmpty)return const SizedBox.shrink();
  final grouped=<String,List<Map<String,dynamic>>>{};
  for(final row in rows){grouped.putIfAbsent(row['emoji'].toString(),()=>[]).add(row);}
  return Wrap(spacing:5,runSpacing:4,children:grouped.entries.map((entry){
   final selected=entry.value.any((r)=>r['user_id'].toString()==uid);
   return InkWell(
    onTap:()=>_toggleReaction({'id':messageId},entry.key),
    borderRadius:BorderRadius.circular(16),
    child:Container(
     padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
     decoration:BoxDecoration(
      color:selected?skin.accent.withValues(alpha:.20):skin.partner.withValues(alpha:.92),
      borderRadius:BorderRadius.circular(16),
      border:Border.all(color:skin.accent.withValues(alpha:selected ? .62 : .22),width:selected?1.1:.7),
      boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:.12),blurRadius:7,offset:const Offset(0,2))],
     ),
     child:Row(mainAxisSize:MainAxisSize.min,children:[
      Text(entry.key,style:const TextStyle(fontSize:13)),
      if(entry.value.length>1) ...[const SizedBox(width:4),Text('${entry.value.length}',style:TextStyle(color:Colors.white.withValues(alpha:.88),fontSize:10,fontWeight:FontWeight.w800))],
     ]),
    ),
   );
  }).toList());
 }
 Future<void> _showFullEmojiPicker(Map<String,dynamic> message) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => SafeArea(
      child: Container(
        height: MediaQuery.of(sheetContext).size.height * .62,
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        decoration: BoxDecoration(
          color: skin.partner,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: skin.accent.withValues(alpha: .28)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(child: Text(t('كل الإيموجيات', 'All emojis'), style: TextStyle(color: skin.accent, fontWeight: FontWeight.w900, fontSize: 15))),
                  IconButton(onPressed: () => Navigator.pop(sheetContext), icon: Icon(Icons.close_rounded, color: skin.accent)),
                ],
              ),
            ),
            Expanded(
              child: emoji.EmojiPicker(
                onEmojiSelected: (category, selectedEmoji) {
                  Navigator.pop(sheetContext);
                  unawaited(_toggleReaction(message, selectedEmoji.emoji));
                },
                config: emoji.Config(
                  height: 280,
                  emojiViewConfig: emoji.EmojiViewConfig(emojiSizeMax: 28, backgroundColor: skin.partner),
                  categoryViewConfig: emoji.CategoryViewConfig(
                    backgroundColor: skin.partner,
                    iconColor: skin.accent,
                    iconColorSelected: skin.accent,
                    indicatorColor: skin.accent,
                  ),
                  bottomActionBarConfig: emoji.BottomActionBarConfig(
                    backgroundColor: skin.partner,
                    buttonIconColor: skin.accent,
                  ),
                  searchViewConfig: emoji.SearchViewConfig(
                    backgroundColor: skin.partner,
                    hintText: t('بحث عن إيموجي', 'Search emoji'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
 }
 Future<void> _showReactionPicker(BuildContext anchorContext,Map<String,dynamic> message,bool mine,String type,String body) async{
  if(message['local_pending']==true)return;
  final media=MediaQuery.of(context);
  final screen=media.size;
  final safeTop=media.padding.top;
  final safeBottom=media.padding.bottom;
  final availableHeight=screen.height-safeTop-safeBottom;
  final width=math.min(screen.width-24,300.0).toDouble();
  final menuWidth=math.min(screen.width-24,198.0).toDouble();
  final messageId=message['id'].toString();
  final sentAt=DateTime.tryParse(message['created_at']?.toString()??'')?.toLocal();
  final actionItems=<Map<String,dynamic>>[
   {'id':'copy','label':t('نسخ','Copy'),'icon':Icons.copy_rounded,'color':skin.accent},
   {'id':'pin','label':pinnedMessageIds.contains(messageId)?t('إلغاء التثبيت','Unpin'):t('تثبيت','Pin'),'icon':pinnedMessageIds.contains(messageId)?Icons.push_pin_outlined:Icons.push_pin_rounded,'color':skin.accent},
   {'id':'reply','label':t('رد','Reply'),'icon':Icons.reply_rounded,'color':skin.accent},
   if(type=='sticker'&&widget.spaceId!=null){'id':'favorite','label':t('إضافة إلى المفضلة','Add to favorites'),'icon':Icons.star_rounded,'color':const Color(0xFFFFD66B)},
   if(mine&&type=='text'){'id':'edit','label':t('تعديل','Edit'),'icon':Icons.edit_rounded,'color':skin.accent},
   {'id':'local','label':t('حذف لديك','Delete for me'),'icon':Icons.delete_outline_rounded,'color':Colors.orangeAccent},
   if(mine){'id':'everyone','label':t('حذف لدى الجميع','Delete for everyone'),'icon':Icons.delete_forever_rounded,'color':Colors.redAccent},
  ];
  const reactionHeight=54.0;
  final menuHeight=36.0+actionItems.length*43.0+13.0;
  RenderBox? anchor=anchorContext.findRenderObject() as RenderBox?;
  if(anchor==null||!anchor.hasSize)return;
  Offset origin=anchor.localToGlobal(Offset.zero);
  double anchorTop=(origin.dy-safeTop).toDouble();
  // Keep the reaction strip and action list attached to the selected bubble.
  // When space is tight, center the complete three-part group in the visible viewport.
  final groupHeight=reactionHeight+6+anchor.size.height+6+menuHeight;
  if(anchorTop<reactionHeight+8||anchorTop+anchor.size.height+6+menuHeight>availableHeight-8){
   final desiredTop=((availableHeight-groupHeight)/2+reactionHeight+6)
       .clamp(8.0,math.max(8.0,availableHeight-anchor.size.height-menuHeight-8));
   final alignment=(desiredTop/math.max(1.0,availableHeight-anchor.size.height)).clamp(0.0,1.0);
   await Scrollable.ensureVisible(anchorContext,alignment:alignment,duration:const Duration(milliseconds:190),curve:Curves.easeOutCubic);
   if(!mounted)return;
   anchor=anchorContext.findRenderObject() as RenderBox?;
   if(anchor==null||!anchor.hasSize)return;
   origin=anchor.localToGlobal(Offset.zero);
   anchorTop=(origin.dy-safeTop).toDouble();
  }
  final reactionTop=anchorTop-reactionHeight-6;
  final menuTop=anchorTop+anchor.size.height+6;
  final isRtl=Directionality.of(context)==ui.TextDirection.rtl;
  final placeRight=mine==isRtl;
  // Center the reaction strip over the selected bubble; keep the narrower
  // action list edge-aligned to the same side for a clean vertical grouping.
  final reactionLeft=(origin.dx+(anchor.size.width-width)/2)
   .clamp(8.0,screen.width-width-8).toDouble();
  final menuLeft=placeRight
   ?(origin.dx+anchor.size.width-menuWidth).clamp(8.0,screen.width-menuWidth-8).toDouble()
   :origin.dx.clamp(8.0,screen.width-menuWidth-8).toDouble();
  if(mounted)setState((){highlightedMessageId=messageId;_messageActionFocusActive=true;});
  await showGeneralDialog<void>(
   context:context,
   barrierDismissible:true,
   barrierLabel:t('إغلاق','Close'),
   // Keep the route barrier transparent so the selected message is never dimmed.
   barrierColor:Colors.transparent,
   transitionDuration:const Duration(milliseconds:140),
   pageBuilder:(dialogContext,animation,secondary)=>SafeArea(child:Stack(clipBehavior:Clip.hardEdge,children:[
    Positioned.fill(child:GestureDetector(behavior:HitTestBehavior.opaque,onTap:()=>Navigator.pop(dialogContext))),
    Positioned(left:reactionLeft,top:reactionTop,width:width,child:Material(
     color:Colors.transparent,
     child:Container(
      padding:const EdgeInsets.all(8),
      decoration:BoxDecoration(
       color:const Color(0xFF211B31),
       borderRadius:BorderRadius.circular(20),
       border:Border.all(color:skin.accent.withValues(alpha:.55)),
       boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:.34),blurRadius:20,offset:const Offset(0,8))],
      ),
      child:Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
       for(final value in const ['❤️','😂','😮','😢','🔥','👍'])
        InkWell(
         onTap:(){Navigator.pop(dialogContext);unawaited(_toggleReaction(message,value));},
         borderRadius:BorderRadius.circular(13),
         child:Container(width:34,height:38,alignment:Alignment.center,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.07),borderRadius:BorderRadius.circular(12)),child:Text(value,style:const TextStyle(fontSize:19))),
        ),
       InkWell(
        onTap:(){Navigator.pop(dialogContext);unawaited(_showFullEmojiPicker(message));},
        borderRadius:BorderRadius.circular(12),
        child:Container(width:34,height:38,alignment:Alignment.center,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.16),borderRadius:BorderRadius.circular(12)),child:Icon(Icons.add_rounded,color:skin.accent,size:22)),
       ),
      ]),
     ),
    )),
    Positioned(left:menuLeft,top:menuTop,width:menuWidth,child:Material(
     color:Colors.transparent,
     child:Container(
      padding:const EdgeInsets.symmetric(vertical:5,horizontal:6),
      decoration:BoxDecoration(
       color:const Color(0xFF211B31),
       borderRadius:BorderRadius.circular(17),
       border:Border.all(color:skin.accent.withValues(alpha:.55)),
       boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:.34),blurRadius:20,offset:const Offset(0,8))],
      ),
      child:Column(
       mainAxisSize:MainAxisSize.min,
       crossAxisAlignment:CrossAxisAlignment.stretch,
       children:[
        SizedBox(height:36,child:Padding(
         padding:const EdgeInsets.symmetric(horizontal:8),
         child:Row(children:[
          Icon(Icons.schedule_rounded,color:skin.accent.withValues(alpha:.9),size:15),
          const SizedBox(width:7),
          Expanded(child:Text(
           sentAt==null?'—':_oursMessageTimestamp(sentAt,Directionality.of(context)==ui.TextDirection.rtl),
           maxLines:1,overflow:TextOverflow.ellipsis,
           style:TextStyle(color:skin.accent,fontSize:10.5,fontWeight:FontWeight.w700),
          )),
         ]),
        )),
        Divider(height:1,color:skin.accent.withValues(alpha:.16)),
        ...actionItems.map((action){
        final color=action['color'] as Color;
        return InkWell(
         onTap:(){
          Navigator.pop(dialogContext);
          unawaited(_messageActions(anchorContext,message,mine,type,body,presetChoice:action['id'] as String));
         },
         borderRadius:BorderRadius.circular(10),
         child:Container(
          height:43,
          padding:const EdgeInsets.symmetric(horizontal:12),
          alignment:Alignment.center,
          child:Row(children:[
           Icon(action['icon'] as IconData,color:color,size:18),
           const SizedBox(width:11),
           Expanded(child:Text(action['label'] as String,textAlign:TextAlign.start,style:TextStyle(color:color,fontSize:13,fontWeight:FontWeight.w700))),
          ]),
         ),
        );
       }),
       ],
      ),
     ),
    )),
   ])),
  );
  if(mounted&&highlightedMessageId==messageId)setState(()=>highlightedMessageId=null);
  if(mounted)setState(()=>_messageActionFocusActive=false);
 }

 Future<void> _messageActions(BuildContext anchorContext,Map<String,dynamic> message,bool mine,String type,String body,{String? presetChoice}) async{
  final id=message['id'].toString();
  final isPinned=pinnedMessageIds.contains(id);
  String? choice=presetChoice;
  if(choice==null){
  final anchor=anchorContext.findRenderObject() as RenderBox?;
  final overlay=Overlay.of(context).context.findRenderObject() as RenderBox?;
  if(anchor==null||overlay==null)return;
  final topLeft=anchor.localToGlobal(Offset.zero,ancestor:overlay);
  final bottomRight=anchor.localToGlobal(anchor.size.bottomRight(Offset.zero),ancestor:overlay);
  final rect=Rect.fromPoints(topLeft,bottomRight);
  final screen=MediaQuery.of(context).size;
  final menuWidth=math.min(158.0,screen.width*.44);
  final right=screen.width-rect.right;
  final menuLeft=right>=menuWidth+10?rect.right+6:math.max(6.0,rect.left-menuWidth-6);
  final itemCount=4+(type=='sticker'&&widget.spaceId!=null?1:0)+(mine&&type=='text'?1:0)+(mine?1:0);
  final menuHeight=itemCount*37.0+8;
  final menuTop=(rect.center.dy-menuHeight/2).clamp(8.0,screen.height-menuHeight-8);
  final position=RelativeRect.fromLTRB(menuLeft,menuTop,screen.width-menuLeft-menuWidth,screen.height-menuTop-1);
  choice=await showMenu<String>(
   context:context,
   position:position,
   elevation:12,
   color:skin.partner,
   shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12),side:BorderSide(color:skin.accent.withValues(alpha:.20),width:.7)),
   constraints:BoxConstraints.tightFor(width:menuWidth),
   items:[
    _messageMenuItem('copy',t('نسخ','Copy'),Icons.copy_rounded),
    _messageMenuItem('pin',isPinned?t('إلغاء التثبيت','Unpin'):t('تثبيت','Pin'),isPinned?Icons.push_pin_outlined:Icons.push_pin_rounded),
    _messageMenuItem('reply',t('رد','Reply'),Icons.reply_rounded),
    if(type=='sticker'&&widget.spaceId!=null)_messageMenuItem('favorite',t('إضافة إلى المفضلة','Add to favorites'),Icons.star_rounded,color:const Color(0xFFFFD66B)),
    if(mine&&type=='text')_messageMenuItem('edit',t('تعديل','Edit'),Icons.edit_rounded),
    _messageMenuItem('local',t('حذف لديك','Delete for me'),Icons.delete_outline_rounded,color:Colors.orangeAccent),
    if(mine)_messageMenuItem('everyone',t('حذف لدى الجميع','Delete for everyone'),Icons.delete_forever_rounded,color:Colors.redAccent),
   ],
  );
  }
  if(choice==null)return;
  if(choice=='copy'){await Clipboard.setData(ClipboardData(text:type=='text'?body:(message['file_name']??body.split('/').last).toString()));_show(t('تم النسخ','Copied'));return;}
  if(choice=='reply'){setState(()=>replyTo=message);return;}
  if(choice=='favorite'){
   try{
    final sticker=await db.from('duo_stickers').select('id').eq('space_id',widget.spaceId!).eq('storage_path',body).maybeSingle();
    if(sticker==null)throw StateError('Sticker is not in the shared library');
    await db.from('duo_sticker_favorites').upsert({'sticker_id':sticker['id'],'user_id':uid},onConflict:'sticker_id,user_id',ignoreDuplicates:true);
    _show(t('أُضيف الملصق إلى المفضلة','Sticker added to favorites'));
   }catch(_){_show(t('تعذر إضافة الملصق للمفضلة؛ تأكد أنه من مكتبة OURS','Could not favorite this sticker; make sure it is from the OURS library'));}
   return;
  }
  if(choice=='pin'){
   try{
    if(isPinned){await db.from('ours_direct_message_pins').delete().eq('message_id',id).eq('user_id',uid);if(mounted)setState(()=>pinnedMessageIds.remove(id));_show(t('تم إلغاء تثبيت الرسالة','Message unpinned'));}
    else{
     // Replace the current pin for this user in this conversation before adding the new one.
     await db.from('ours_direct_message_pins').delete().eq('conversation_id',widget.conversationId).eq('user_id',uid);
     await db.from('ours_direct_message_pins').insert({'message_id':id,'conversation_id':widget.conversationId,'user_id':uid});
     if(mounted)setState(()=>pinnedMessageIds..clear()..add(id));
     _show(t('تم تثبيت الرسالة','Message pinned'));
    }
   }catch(e){_show(t('تعذر تثبيت الرسالة. تأكد من تطبيق تحديث قاعدة البيانات.','Could not pin message. Make sure the database migration is applied.'));}
   return;
  }
  if(choice=='edit'){
   final controller=TextEditingController(text:body);
   final edited=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:skin.partner,title:Text(t('تعديل الرسالة','Edit message'),style:TextStyle(color:skin.accent)),content:TextField(controller:controller,autofocus:true,maxLines:5,minLines:1,decoration:InputDecoration(hintText:t('اكتب التعديل','Edit your message'))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(t('حفظ','Save')))]));
   controller.dispose();if(edited==null||edited.isEmpty||edited==body)return;
   try{final editedAt=DateTime.now().toUtc().toIso8601String();final saved=await db.from('duo_direct_messages').update({'body':edited,'edited_at':editedAt}).eq('id',id).eq('sender_id',uid).select('id,body,edited_at').maybeSingle();if(saved==null)throw StateError('Message was not updated. Check update permissions.');if(mounted){final index=messages.indexWhere((m)=>m['id'].toString()==id);if(index>=0)setState((){messages[index]['body']=saved['body'];messages[index]['edited_at']=saved['edited_at'];});}_show(t('تم تعديل الرسالة','Message edited'));}catch(e){_show(t('تعذر تعديل الرسالة: $e','Could not edit message: $e'));}
   return;
  }
  try{
   if(choice=='local'){
    await db.from('ours_direct_message_hides').insert({'message_id':id,'user_id':uid});
    await db.from('ours_direct_message_pins').delete().eq('message_id',id).eq('user_id',uid);
    hiddenIds.add(id);
    if(mounted)setState((){messages.removeWhere((m)=>m['id'].toString()==id);pinnedMessageIds.remove(id);});
    await _persistChatCache();
   }else{
    await db.from('duo_direct_messages').delete().eq('id',id).eq('sender_id',uid);
    // Remove any pin referencing this message for both participants.
    await db.from('ours_direct_message_pins').delete().eq('message_id',id);
    if(['image','view_once','view_twice','video','audio','file'].contains(type)){try{await db.storage.from(_bucket).remove([body]);}catch(_){}}
    if(mounted)setState((){messages.removeWhere((m)=>m['id'].toString()==id);pinnedMessageIds.remove(id);});
    await _persistChatCache();
   }
  }catch(e){_show(t('تعذر حذف الرسالة: $e','Could not delete message: $e'));}
 }
 PopupMenuItem<String> _messageMenuItem(String value,String label,IconData icon,{Color? color})=>PopupMenuItem<String>(
  value:value,
  height:37,
  padding:const EdgeInsets.symmetric(horizontal:10),
  child:Row(children:[
   Icon(icon,size:15,color:color??skin.accent),
   const SizedBox(width:9),
   Expanded(child:Text(label,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:color??Colors.white,fontSize:12,fontWeight:FontWeight.w600))),
  ]),
 );
 void _jumpToMessage(String id){
  final index=messages.indexWhere((m)=>m['id'].toString()==id);
  if(index<0||!scroll.hasClients)return;
  final target=(index*150.0).clamp(0.0,scroll.position.maxScrollExtent);
  scroll.animateTo(target,duration:const Duration(milliseconds:320),curve:Curves.easeOutCubic);
  setState(()=>highlightedMessageId=id);
  Future<void>.delayed(const Duration(seconds:2),(){if(mounted&&highlightedMessageId==id)setState(()=>highlightedMessageId=null);});
 }
 Future<void> _searchMessages() async{
  final controller=TextEditingController();
  final query=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:const Color(0xFF211D30),title:Text(t('البحث في المحادثة','Search chat')),content:TextField(controller:controller,autofocus:true,decoration:InputDecoration(hintText:t('اكتب كلمة للبحث','Search for a word'))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(t('بحث','Search')))]));
  controller.dispose();if(query==null||query.isEmpty)return;
  final found=messages.where((m)=>(m['message_type']=='text'||m['message_type']=='sticker')&&(m['body']??'').toString().toLowerCase().contains(query.toLowerCase())).toList();
  if(!mounted)return;
  await showModalBottomSheet<void>(context:context,isScrollControlled:true,backgroundColor:const Color(0xFF211D30),builder:(ctx)=>SafeArea(child:SizedBox(height:MediaQuery.of(ctx).size.height*.65,child:Column(children:[
   Padding(padding:const EdgeInsets.all(16),child:Text(t('نتائج البحث','Search results')+' ('+found.length.toString()+')',style:const TextStyle(color:_gold,fontWeight:FontWeight.bold))),
   Expanded(child:found.isEmpty?Center(child:Text(t('لا توجد نتائج','No results'))):ListView(children:found.map((m)=>ListTile(title:Text(m['body'].toString(),maxLines:2,overflow:TextOverflow.ellipsis),subtitle:Text(_time(m['created_at'])),onTap:(){Navigator.pop(ctx);_jumpToMessage(m['id'].toString());})).toList()))
  ]))));
 }
 Future<void> _cacheRecentMedia() async{
  final candidates=messages.where((m)=>['image','video','audio','file','sticker'].contains(m['message_type'])&&!['view_once','view_twice'].contains(m['message_type'])&&(m['body']??'').toString().isNotEmpty&&(m['local_file_path']==null)).toList().reversed.take(24).toList();
  var changed=false;
  for(final row in candidates){
   final file=await _cachedMediaFile(row['body'].toString());
   if(file!=null){row['local_file_path']=file.path;changed=true;}
  }
  if(changed){await _persistChatCache();if(mounted)setState((){});}
 }
 Widget _mediaReplyComposer({required TextEditingController controller,required Map<String,dynamic> message,required VoidCallback onSend}) {
  return StatefulBuilder(builder:(composerContext,refreshComposer)=>SafeArea(top:false,child:Container(
   margin:const EdgeInsets.fromLTRB(10,4,10,6),padding:const EdgeInsets.fromLTRB(9,8,9,7),
   decoration:_oursGlassPanelDecoration(skin),
   child:Row(crossAxisAlignment:CrossAxisAlignment.center,children:[
    if(recording)IconButton(constraints:const BoxConstraints.tightFor(width:38,height:42),padding:EdgeInsets.zero,onPressed:()async{await _cancelRecording();refreshComposer((){});},tooltip:t('إلغاء التسجيل','Cancel recording'),icon:Icon(Icons.close_rounded,color:skin.accent,size:20)),
    if(!recording)IconButton(constraints:const BoxConstraints.tightFor(width:40,height:42),padding:EdgeInsets.zero,onPressed:uploading||sending?null:(){setState(()=>replyTo=message);_showAttachments();},tooltip:t('إرفاق صورة أو فيديو أو ملف أو ملصق','Attach photo, video, file or sticker'),icon:Icon(Icons.add_circle_outline_rounded,color:skin.accent,size:22)),
    Expanded(child:recording
     ?Container(padding:const EdgeInsets.symmetric(horizontal:14,vertical:11),decoration:BoxDecoration(gradient:LinearGradient(begin:AlignmentDirectional.centerStart,end:AlignmentDirectional.centerEnd,colors:[skin.partner.withValues(alpha:.92),skin.partner.withValues(alpha:.58)]),borderRadius:BorderRadius.circular(20),border:Border.all(color:skin.accent.withValues(alpha:.22))),child:Row(children:[
       Icon(Icons.graphic_eq_rounded,color:skin.accent,size:22),const SizedBox(width:10),Expanded(child:Text(t('تسجيل صوتي','Recording audio'),style:TextStyle(color:skin.accent,fontSize:12,fontWeight:FontWeight.w700))),
       Container(padding:const EdgeInsets.symmetric(horizontal:11,vertical:6),decoration:BoxDecoration(color:skin.bg.withValues(alpha:.48),borderRadius:BorderRadius.circular(12),border:Border.all(color:skin.accent.withValues(alpha:.16))),child:ValueListenableBuilder<Duration>(valueListenable:_recordingClock,builder:(context,elapsed,_)=>Text('${elapsed.inMinutes.toString().padLeft(2,'0')}:${(elapsed.inSeconds%60).toString().padLeft(2,'0')}',style:TextStyle(color:skin.accent,fontSize:15,fontWeight:FontWeight.w800,fontFeatures:const [FontFeature.tabularFigures()])))),
      ]))
     :TextField(controller:controller,minLines:1,maxLines:5,textInputAction:TextInputAction.send,textDirection:Directionality.of(context),style:const TextStyle(fontSize:14,height:1.25),textAlignVertical:TextAlignVertical.center,onSubmitted:(_)=>onSend(),decoration:InputDecoration(isDense:true,hintText:t('اكتب رسالة…','Write a message…'),hintStyle:const TextStyle(fontSize:13,height:1.25),filled:true,fillColor:skin.partner.withValues(alpha:.94),border:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.10),width:.7)),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.10),width:.7)),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.48),width:1.1)),contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:12)))),
    if(!recording)IconButton(constraints:const BoxConstraints.tightFor(width:40,height:42),padding:EdgeInsets.zero,onPressed:sending?null:()async{await _startRecording();refreshComposer((){});},tooltip:t('تسجيل صوتي','Record audio'),icon:Icon(Icons.mic_none_rounded,color:skin.accent,size:21)),
    IconButton(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,visualDensity:VisualDensity.standard,onPressed:sending?null:recording?()async{await _sendRecording();refreshComposer((){});}:onSend,style:IconButton.styleFrom(backgroundColor:skin.accent,foregroundColor:skin.bg),icon:const Icon(Icons.send_rounded,size:20),tooltip:t('إرسال','Send')),
   ]),
  )));
 }

 String _mediaSentAt(Map<String,dynamic> message){
  final sent=DateTime.tryParse(message['created_at']?.toString()??'')?.toLocal();
  if(sent==null)return '';
  final today=DateUtils.dateOnly(DateTime.now()),day=DateUtils.dateOnly(sent);
  final days=today.difference(day).inDays;
  final clock=DateFormat('h:mm a',ar?'ar':'en').format(sent);
  if(days<=0)return clock;
  if(days==1)return '${t('أمس','Yesterday')} · $clock';
  if(days<7)return '${DateFormat('EEEE',ar?'ar':'en').format(sent)} · $clock';
  return DateFormat(ar?'d MMM y':'MMM d, y',ar?'ar':'en').format(sent);
 }
 String _mediaSenderName(Map<String,dynamic> message)=>message['sender_id']==uid?t('أنت','You'):(localPartnerName??widget.partnerName);

 Future<void> _mediaViewerAction(String action,Map<String,dynamic> message,{required bool video,String? url,File? localFile,required VoidCallback close})async{
  final id=message['id']?.toString()??'',path=(message['body']??'').toString();
  final type=(message['message_type']??(video?'video':'image')).toString(),mine=message['sender_id']==uid;
  try{
   if(action=='save'){
    if(video){
     if(localFile!=null){final bytes=await localFile.readAsBytes();final ext=(message['file_name']?.toString().split('.').last??'mp4');final tempDir=await getTemporaryDirectory();final temp=File('${tempDir.path}/OURS_video_${DateTime.now().millisecondsSinceEpoch}.$ext');await temp.writeAsBytes(bytes,flush:true);try{await Gal.putVideo(temp.path);}finally{if(await temp.exists())await temp.delete();}_show(t('تم حفظ الفيديو في معرض الجهاز','Video saved to device gallery'));}
     else{await _saveVideoLocally(path,fileName:message['file_name']?.toString());}
    }else if(localFile!=null){final bytes=await localFile.readAsBytes();final ext=(message['file_name']?.toString().split('.').last??'jpg');await Gal.putImageBytes(bytes,name:'OURS_image_${DateTime.now().millisecondsSinceEpoch}');_show(t('تم حفظ الصورة في معرض الجهاز','Image saved to device gallery'));}
    else if(url!=null){await _saveImageLocally(url);}
    return;
   }
   if(action=='chat'){close();if(id.isNotEmpty)_jumpToMessage(id);return;}
   if(action=='reply'){close();if(mounted)setState(()=>replyTo=Map<String,dynamic>.from(message));_bottom();return;}
   if(action=='sticker'&&!video){
    final bytes=localFile!=null?await localFile.readAsBytes():await _downloadImage(url!);
    final sticker=await showDialog<Uint8List>(context:context,barrierDismissible:false,builder:(_)=>_StickerMakerDialog(bytes:bytes,skin:skin,ar:Directionality.of(context)==ui.TextDirection.rtl));
    if(sticker!=null&&sticker.isNotEmpty){
     await _upload(sticker,'OURS_sticker_${DateTime.now().millisecondsSinceEpoch}.png','sticker');
     if(mounted)_show(t('تم إنشاء الملصق وإرساله بخلفية شفافة وبدون إطار','Sticker created and sent with a transparent background and no border'));
    }
    return;
   }
   if(action=='delete'){close();await _messageActions(context,message,mine,type,path,presetChoice:mine?'everyone':'local');}
  }catch(e){if(mounted)_show(t('تعذر تنفيذ الخيار: $e','Could not complete this action: $e'));}
 }

 Widget _mediaViewerHeader(BuildContext dialogContext,Map<String,dynamic> message,{required bool video,String? url,File? localFile,required VoidCallback close}){
  final temporary=['view_once','view_twice'].contains(message['message_type']?.toString());
  final items=<PopupMenuEntry<String>>[
   if(!temporary)PopupMenuItem(value:'save',child:Row(children:[Icon(Icons.download_rounded,color:skin.accent,size:18),const SizedBox(width:10),Text(t('حفظ','Save'),style:const TextStyle(color:Colors.white))])),
   PopupMenuItem(value:'chat',child:Row(children:[Icon(Icons.chat_bubble_outline_rounded,color:skin.accent,size:18),const SizedBox(width:10),Text(t('إظهار في المحادثة','Show in chat'),style:const TextStyle(color:Colors.white))])),
   if(!video&&!temporary)PopupMenuItem(value:'sticker',child:Row(children:[Icon(Icons.sticky_note_2_outlined,color:skin.accent,size:18),const SizedBox(width:10),Text(t('إنشاء ملصق','Create sticker'),style:const TextStyle(color:Colors.white))])),
   PopupMenuItem(value:'reply',child:Row(children:[Icon(Icons.reply_rounded,color:skin.accent,size:18),const SizedBox(width:10),Text(t('رد','Reply'),style:const TextStyle(color:Colors.white))])),
   PopupMenuItem(value:'delete',child:Row(children:[Icon(Icons.delete_outline_rounded,color:Colors.redAccent,size:18),const SizedBox(width:10),Text(t('حذف','Delete'),style:const TextStyle(color:Colors.redAccent))])),
  ];
  return Padding(padding:const EdgeInsets.fromLTRB(8,4,8,5),child:Row(textDirection:Directionality.of(context),children:[
   IconButton(tooltip:t('رجوع','Back'),onPressed:close,padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:40,height:42),icon:const Icon(Icons.arrow_back_ios_new_rounded,color:Colors.white,size:21)),
   const SizedBox(width:7),
   Expanded(child:Directionality(textDirection:Directionality.of(context),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(_mediaSenderName(message),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:14,fontWeight:FontWeight.w800)),
    const SizedBox(height:2),Text(_mediaSentAt(message),maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white.withValues(alpha:.64),fontSize:10.5,fontWeight:FontWeight.w500)),
   ]))),
   if(!video&&!temporary)IconButton(tooltip:t('التعديل والرسم','Edit and draw'),onPressed:()async{try{final bytes=localFile!=null?await localFile.readAsBytes():await _downloadImage(url!);if(!dialogContext.mounted)return;Navigator.pop(dialogContext);await showDialog<void>(context:context,builder:(_)=>_ImageMarkupDialog(bytes:bytes,skin:skin,ar:ar));}catch(_){_show(t('تعذر فتح أدوات التعديل','Could not open image editor'));}},padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:42,height:42),icon:Icon(Icons.draw_rounded,color:skin.accent,size:22)),
   PopupMenuButton<String>(tooltip:t('المزيد','More'),color:skin.partner,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(17),side:BorderSide(color:skin.accent.withValues(alpha:.24))),icon:const Icon(Icons.more_vert_rounded,color:Colors.white,size:24),onSelected:(value)=>unawaited(_mediaViewerAction(value,message,video:video,url:url,localFile:localFile,close:close)),itemBuilder:(_)=>items),
  ]));
 }

 Future<void> _openImageActions(String url,{String? messageId,File? localFile}) async{
  if(!mounted)return;
  final message=messageId==null?null:messages.firstWhere((m)=>m['id'].toString()==messageId,orElse:()=>{});
  if(message==null||message.isEmpty){_show(t('تعذر العثور على الصورة','Image message not found'));return;}
  final replyController=TextEditingController();
  await showDialog<void>(context:context,barrierColor:Colors.black,builder:(dialogContext)=>Dialog.fullscreen(backgroundColor:const Color(0xFF08070D),child:SafeArea(child:Column(children:[
   _mediaViewerHeader(dialogContext,message,video:false,url:url,localFile:localFile,close:()=>Navigator.pop(dialogContext)),
   Expanded(child:LayoutBuilder(builder:(ctx,c)=>InteractiveViewer(minScale:1,maxScale:5,panEnabled:true,child:SizedBox(width:c.maxWidth,height:c.maxHeight,child:localFile!=null?Image.file(localFile,fit:BoxFit.contain,filterQuality:FilterQuality.high,errorBuilder:(_,__,___)=>Center(child:Text(t('تعذر تحميل الصورة','Image failed to load'),style:const TextStyle(color:Colors.white)))):Image.network(url,fit:BoxFit.contain,filterQuality:FilterQuality.high,errorBuilder:(_,__,___)=>Center(child:Text(t('تعذر تحميل الصورة','Image failed to load'),style:const TextStyle(color:Colors.white)))))))),
   _mediaReplyComposer(controller:replyController,message:message,onSend:(){final text=replyController.text.trim();if(text.isEmpty||sending)return;Navigator.pop(dialogContext);if(!mounted)return;setState(()=>replyTo=Map<String,dynamic>.from(message));input.text=text;_sendText();}),
  ]))));
  replyController.dispose();
 }


 Future<Uint8List> _downloadImage(String url)async{
  final client=HttpClient();try{final request=await client.getUrl(Uri.parse(url));final response=await request.close();if(response.statusCode<200||response.statusCode>=300)throw Exception('download');final chunks=<int>[];await for(final chunk in response)chunks.addAll(chunk);return Uint8List.fromList(chunks);}finally{client.close();}
 }
 Future<void> _saveImageLocally(String url)async{
  try{final bytes=await _downloadImage(url);await Gal.putImageBytes(bytes,name:'OURS_image_${DateTime.now().millisecondsSinceEpoch}');if(mounted)_show(t('تم حفظ الصورة في معرض الجهاز','Image saved to device gallery'));}
  catch(_){if(mounted)_show(t('تعذر حفظ الصورة، تحقق من الإذن أو مساحة التخزين','Could not save image. Check permission or storage'));}
 }
 Widget _wallpaperStudioAction(BuildContext ctx,{required IconData icon,required String title,required String subtitle,required Color accent,required VoidCallback onTap,bool danger=false}) {
  return Material(color:Colors.transparent,child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(17),child:Container(
   padding:const EdgeInsets.symmetric(horizontal:13,vertical:12),
   decoration:BoxDecoration(color:accent.withValues(alpha:.075),borderRadius:BorderRadius.circular(17),border:Border.all(color:accent.withValues(alpha:.18))),
   child:Row(children:[Container(width:38,height:38,decoration:BoxDecoration(color:accent.withValues(alpha:.13),borderRadius:BorderRadius.circular(12)),child:Icon(icon,color:accent,size:20)),const SizedBox(width:11),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:TextStyle(color:danger?accent:Colors.white,fontWeight:FontWeight.w800,fontSize:12)),const SizedBox(height:3),Text(subtitle,style:TextStyle(color:Colors.white.withValues(alpha:.55),fontSize:10))])),Icon(Icons.chevron_right_rounded,color:accent.withValues(alpha:.7))])
  )));
 }
 Future<void> _openLibraryItem(Map<String,dynamic> message) async{
  final type=message['message_type']?.toString()??'';
  final path=message['body']?.toString()??'';
  if(type=='view_once'||type=='view_twice'){await _consumeTemporaryMedia(message['id'].toString());return;}
  if(type=='image'){
   try{final local=message['local_file_path']?.toString();if(local!=null&&await File(local).exists()){await _openImageActions('',messageId:message['id'].toString(),localFile:File(local));}else{final cached=await _cachedMediaFile(path);if(cached!=null){message['local_file_path']=cached.path;await _persistChatCache();await _openImageActions('',messageId:message['id'].toString(),localFile:cached);}else{final url=await _signed(path);await _openImageActions(url,messageId:message['id'].toString());}}}
   catch(_){_show(t('تعذر فتح الصورة. تحقق من الاتصال.','Could not open image. Check your connection.'));}
   return;
  }
  if(type=='video'||message['mime_type']?.toString().startsWith('video/')==true){final local=message['local_file_path']?.toString();if(local!=null&&await File(local).exists()){await _playVideo(path,messageId:message['id'].toString(),localFile:File(local));}else{await _playVideo(path,messageId:message['id'].toString());}return;}
  await _openFile(path);
 }
 Future<void> _showChatLibrary(String kind) async{
  final found=messages.where((m){final type=m['message_type']?.toString()??'';final video=m['mime_type']?.toString().startsWith('video/')==true||type=='video';return kind=='media'?(['image','view_once','view_twice'].contains(type)||video):(!video&&['file','audio'].contains(type));}).toList().reversed.toList();
  await showModalBottomSheet<void>(context:context,isScrollControlled:true,backgroundColor:Colors.transparent,builder:(ctx)=>SafeArea(child:Container(
   height:MediaQuery.of(ctx).size.height*.80,margin:const EdgeInsets.fromLTRB(8,0,8,8),
   decoration:BoxDecoration(color:const Color(0xFF211D30),borderRadius:BorderRadius.circular(26),border:Border.all(color:skin.accent.withValues(alpha:.22))),
   child:Column(children:[
    Padding(padding:const EdgeInsets.fromLTRB(18,13,14,12),child:Row(children:[
     Container(width:40,height:40,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.12),borderRadius:BorderRadius.circular(13)),child:Icon(kind=='media'?Icons.photo_library_rounded:Icons.folder_rounded,color:skin.accent)),
     const SizedBox(width:11),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(kind=='media'?t('الوسائط المرسلة','Shared media'):t('الملفات','Files'),style:TextStyle(color:skin.accent,fontWeight:FontWeight.w900,fontSize:16)),
      Text('${found.length} ${t('عنصر','items')}',style:TextStyle(color:Colors.white.withValues(alpha:.55),fontSize:10))
     ])),
     IconButton(onPressed:()=>Navigator.pop(ctx),icon:Icon(Icons.close_rounded,color:skin.accent))
    ])),
    Divider(height:1,color:skin.accent.withValues(alpha:.12)),
    Expanded(child:found.isEmpty?Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
     Icon(kind=='media'?Icons.photo_library_outlined:Icons.folder_open_rounded,size:42,color:skin.accent.withValues(alpha:.5)),
     const SizedBox(height:10),Text(t('لا توجد عناصر بعد','Nothing shared yet'),style:TextStyle(color:Colors.white.withValues(alpha:.65)))
    ])):kind=='media'?GridView.builder(
     padding:const EdgeInsets.all(12),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:3,crossAxisSpacing:9,mainAxisSpacing:9,childAspectRatio:.88),
     itemCount:found.length,itemBuilder:(context,index){
      final m=found[index],type=(m['message_type']??'').toString(),path=(m['body']??'').toString();
      final temporary=type=='view_once'||type=='view_twice';
      final video=type=='video'||m['mime_type']?.toString().startsWith('video/')==true;
      return Material(color:const Color(0xFF302A40),borderRadius:BorderRadius.circular(15),clipBehavior:Clip.antiAlias,child:InkWell(
       onTap:(){Navigator.pop(ctx);_openLibraryItem(m);},
       child:Stack(fit:StackFit.expand,children:[
        if(type=='image'&&!temporary&&path.isNotEmpty)FutureBuilder<String>(future:_signed(path),builder:(context,snapshot)=>snapshot.hasData?Image.network(snapshot.data!,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Container(color:skin.partner,child:Icon(Icons.broken_image_outlined,color:skin.accent))):Container(color:skin.partner,child:Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:1.8))))
        else if(video&&!temporary&&path.isNotEmpty)FutureBuilder<String>(future:_signed(path),builder:(context,snapshot)=>snapshot.hasData?_LibraryVideoPreview(url:snapshot.data!,accent:skin.accent,maxWidth:(MediaQuery.of(context).size.width-42)/3,maxHeight:105):Container(color:skin.partner,child:Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:1.8))))
        else DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[skin.partner,skin.bg,skin.accent.withValues(alpha:.22)])),child:Center(child:Icon(temporary?Icons.timer_outlined:(video?Icons.play_circle_fill_rounded:Icons.insert_drive_file_rounded),color:Colors.white.withValues(alpha:.9),size:35))),
        DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.transparent,Colors.black.withValues(alpha:.68)]))),
        PositionedDirectional(start:7,end:7,bottom:7,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         if(video)Row(children:[const Icon(Icons.play_arrow_rounded,color:Colors.white,size:13),Text(t('فيديو','Video'),style:const TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.w700))])
         else if(temporary)Text(t('مؤقتة','Temporary'),style:const TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.w700)),
         Text(_time(m['created_at']),maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white.withValues(alpha:.85),fontSize:9))
        ]))
       ])
      ));
     }
    ):ListView.separated(
     padding:const EdgeInsets.all(12),itemCount:found.length,separatorBuilder:(_,__)=>Divider(color:skin.accent.withValues(alpha:.10)),
     itemBuilder:(context,index){final m=found[index];return ListTile(
      contentPadding:const EdgeInsets.symmetric(horizontal:8,vertical:3),
      leading:Container(width:44,height:44,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.12),borderRadius:BorderRadius.circular(13)),child:Icon(m['message_type']=='audio'?Icons.audio_file_rounded:Icons.insert_drive_file_outlined,color:skin.accent)),
      title:Text((m['file_name']??(m['body']??'').toString().split('/').last).toString(),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700)),
      subtitle:Text(_time(m['created_at']),style:TextStyle(color:skin.accent.withValues(alpha:.75),fontSize:10)),
      trailing:Icon(Icons.open_in_new_rounded,color:skin.accent,size:18),
      onTap:(){Navigator.pop(ctx);_openLibraryItem(m);}
     );}
    ))
   ])
  )));
 }
   @override void dispose(){_outboxTimer?.cancel();typingTimer?.cancel();recordingTimer?.cancel();if(typingSent&&liveChannel!=null)unawaited(liveChannel!.sendBroadcastMessage(event:'typing',payload:{'user_id':uid,'typing':false}).then<void>((_){}));if(liveChannel!=null){unawaited(liveChannel!.untrack().then<void>((_){}));db.removeChannel(liveChannel!);}input.dispose();scroll.dispose();recorder?.dispose();_recordingClock.dispose();if(channel!=null)db.removeChannel(channel!);if(wallpaperChannel!=null)db.removeChannel(wallpaperChannel!);super.dispose();}
 @override Widget build(BuildContext context){
  final me=db.auth.currentUser!.id;
  return Scaffold(backgroundColor:skin.bg,appBar:AppBar(backgroundColor:Colors.transparent,flexibleSpace:AnimatedOpacity(opacity:_messageActionFocusActive ? 0.16 : 1.0,duration:const Duration(milliseconds:150),child:Padding(padding:const EdgeInsets.fromLTRB(10,4,10,6),child:DecoratedBox(decoration:_oursGlassPanelDecoration(skin)))), elevation:0, scrolledUnderElevation:0, toolbarHeight:66, centerTitle:true, surfaceTintColor:Colors.transparent, 
   leadingWidth:48,
   leading:AnimatedOpacity(opacity:_messageActionFocusActive ? 0.16 : 1.0,duration:const Duration(milliseconds:150),child:Padding(padding:const EdgeInsetsDirectional.only(start:5),child:IconButton(tooltip:t('رجوع','Back'),onPressed:()=>Navigator.maybePop(context),padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:36,height:36),icon:Icon(Icons.arrow_back_ios_new_rounded,color:skin.accent,size:19)))),
   titleSpacing:0,
   title:AnimatedOpacity(opacity:_messageActionFocusActive ? 0.16 : 1.0,duration:const Duration(milliseconds:150),child:InkWell(
    borderRadius:BorderRadius.circular(16),
    onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>OursProfilePage(userId:widget.partnerId))),
    child:Row(children:[
     FutureBuilder<Map<String,dynamic>?>(
      future:db.from('duo_profiles').select('*').eq('user_id',widget.partnerId).maybeSingle(),
      builder:(context,snapshot){
       final profile=snapshot.data??<String,dynamic>{};
       final raw=(profile['avatar_url']??profile['photo_url']??profile['avatar']??profile['profile_image']??'').toString();
       return Stack(clipBehavior:Clip.none,children:[
        CircleAvatar(
         radius:22,
         backgroundColor:skin.partner,
         backgroundImage:raw.startsWith('http')?NetworkImage(raw):null,
         child:raw.startsWith('http')?null:Icon(Icons.person_rounded,color:skin.accent,size:23),
        ),
        PositionedDirectional(end:-1,bottom:-1,child:Container(
         width:11,height:11,
         decoration:BoxDecoration(color:partnerOnline?const Color(0xFF55D98B):const Color(0xFF858594),shape:BoxShape.circle,border:Border.all(color:skin.bg,width:2)),
        )),
       ]);
      }),
     const SizedBox(width:11),
     Expanded(child:Column(
      mainAxisSize:MainAxisSize.min,
      crossAxisAlignment:CrossAxisAlignment.start,
      children:[
       Text(localPartnerName??widget.partnerName,maxLines:1,overflow:TextOverflow.ellipsis,
        style:TextStyle(color:skin.accent,fontSize:15,fontWeight:FontWeight.w800)),
       const SizedBox(height:3),
       Text(_presenceLabel(),maxLines:1,overflow:TextOverflow.ellipsis,
        style:TextStyle(color:skin.accent.withValues(alpha:.72),fontSize:10.5,fontWeight:FontWeight.w500)),
      ],
     )),
    ]),
   )),
   actions:[AnimatedOpacity(opacity:_messageActionFocusActive ? 0.16 : 1.0,duration:const Duration(milliseconds:150),child:Row(mainAxisSize:MainAxisSize.min,children:[
    _oursHeaderCircleButton(icon:Icons.call_outlined,accent:skin.accent,tooltip:t('اتصال صوتي','Voice call'),onPressed:()=>_callInfo(false)),
    _oursHeaderCircleButton(icon:Icons.videocam_outlined,accent:skin.accent,tooltip:t('اتصال مرئي','Video call'),onPressed:()=>_callInfo(true),iconSize:20),
    _oursHeaderCircleButton(icon:Icons.more_vert_rounded,accent:skin.accent,tooltip:t('تفاصيل المحادثة','Chat details'),onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>StatefulBuilder(builder:(detailsContext,refreshDetails)=>_ChatDetailsPage(
     partnerId:widget.partnerId,partnerName:localPartnerName??widget.partnerName,skin:skin,conversationId:widget.conversationId,messageFontFamily:_messageFontFamily,onMessageFontChanged:_setMessageFont,
     profile:()=>OursProfilePage(userId:widget.partnerId),nickname:_changeLocalNickname,
     search:_searchMessages,media:()=>_showChatLibrary('media'),files:()=>_showChatLibrary('files'),
     themes:()async{await _chooseSkin();refreshDetails((){});},wallpaper:_chooseWallpaper)))),iconSize:20),
   ])),],
  ),
  body:Stack(children:[
    if(wallpaperPath==null)Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_ChatAtmospherePainter(skin)))),
    if(wallpaperPath!=null)Positioned.fill(child:IgnorePointer(child:ClipRect(child:Transform.translate(offset:Offset(wallpaperOffsetX,wallpaperOffsetY),child:Transform.rotate(angle:wallpaperRotation,child:Transform.scale(scale:wallpaperZoom,child:Opacity(opacity:(.55+wallpaperOpacity).clamp(.55,1.0),child:Image.file(File(wallpaperPath!),fit:BoxFit.cover,errorBuilder:(_,__,___)=>CustomPaint(painter:_ChatAtmospherePainter(skin)))))))))),
    if(wallpaperPath!=null)Positioned.fill(child:IgnorePointer(child:ColoredBox(color:skin.bg.withValues(alpha:wallpaperDim)))),
    Positioned.fill(child:IgnorePointer(child:_oursAtmosphereDepth(skin))),
    Column(children:[
    if(pinnedMessageIds.isNotEmpty)Padding(padding:const EdgeInsets.fromLTRB(10,6,10,2),child:InkWell(onTap:(){final pinned=messages.where((m)=>pinnedMessageIds.contains(m['id'].toString())).toList();if(pinned.isNotEmpty)_jumpToMessage(pinned.last['id'].toString());},borderRadius:BorderRadius.circular(13),child:Container(width:double.infinity,padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),decoration:BoxDecoration(color:skin.partner.withValues(alpha:.96),borderRadius:BorderRadius.circular(13),border:Border.all(color:skin.accent.withValues(alpha:.28))),child:Row(children:[Icon(Icons.push_pin_rounded,color:skin.accent,size:16),const SizedBox(width:7),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[Text(t('رسالة مثبتة','Pinned message'),style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w800)),Builder(builder:(ctx){final pinned=messages.firstWhere((m)=>pinnedMessageIds.contains(m['id'].toString()),orElse:()=>{});final type=(pinned['message_type']??'text').toString();final mime=(pinned['mime_type']??'').toString().toLowerCase();final media=(type=='view_once'||type=='view_twice')?type:(type=='image'?'image':(type=='video'||(type=='file'&&mime.startsWith('video/')))?'video':(type=='audio'||(type=='file'&&mime.startsWith('audio/')))?'audio':type=='sticker'?'sticker':'text');final label=media=='image'?t('صورة','Photo'):media=='video'?t('مقطع فيديو','Video'):media=='audio'?t('رسالة صوتية','Voice message'):media=='sticker'?t('ملصق','Sticker'):(pinned['file_name']??pinned['body']??'').toString();return _OursMessageMiniPreview(message:pinned,mediaType:media,label:label,signedUrl:media=='image'||media=='video'||(media=='sticker'&&!((pinned['body']??'').toString().startsWith('mssgs:')))||media=='view_once'||media=='view_twice'?_signed((pinned['body']??'').toString()):null,accent:skin.accent);} )])),Icon(Icons.keyboard_arrow_down_rounded,color:skin.accent)])))),
    Expanded(child:loading?Center(child:CircularProgressIndicator(color:skin.accent)):messages.isEmpty
     ?Center(child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
      Icon(Icons.forum_outlined,color:skin.accent,size:52),const SizedBox(height:12),Text(t('ابدأ محادثتكما الخاصة','Start your private conversation'),style:const TextStyle(fontSize:19)),
      const SizedBox(height:7),Text(t('رسائل وصور وملفات وتسجيلات صوتية في مكان واحد.','Messages, photos, files and voice notes in one place.'),textAlign:TextAlign.center,style:TextStyle(color:skin.accent))
     ])))
     :ListView.builder(controller:scroll,padding:const EdgeInsets.all(12),itemCount:messages.length,itemBuilder:(ctx,i){
      final m=messages[i];final mine=m['sender_id']==me;final isRtl=Directionality.of(ctx)==ui.TextDirection.rtl;final swipeSign=mine?(isRtl?1.0:-1.0):(isRtl?-1.0:1.0);final type=m['message_type']?.toString()??'text';final path=m['body']?.toString()??'';final localImagePath=m['local_file_path']?.toString();final isVideoMessage=type=='video'||(type=='file'&&m['mime_type']?.toString().startsWith('video/')==true);final isStickerMessage=type=='sticker';final isVisualMessage=type=='image'||isVideoMessage||isStickerMessage||type=='view_once'||type=='view_twice';final isReplySwipeable=type=='text'||type=='image'||isVideoMessage||type=='sticker'||type=='audio'||type=='view_once'||type=='view_twice';final isOutlinedMedia=type=='image'||isVideoMessage||type=='view_once'||type=='view_twice';
      final createdAt=DateTime.tryParse(m['created_at']?.toString()??'')?.toLocal();
      final previousAt=i>0?DateTime.tryParse(messages[i-1]['created_at']?.toString()??'')?.toLocal():null;
      final showDate=createdAt!=null&&(previousAt==null||DateUtils.dateOnly(createdAt)!=DateUtils.dateOnly(previousAt));
      final showTimeGap=createdAt!=null&&previousAt!=null&&!showDate&&createdAt.difference(previousAt)>const Duration(minutes:5);
      if(type=='wallpaper_event'){final eventBody=(m['body']??'').toString().split('|');final changed=eventBody.length>1?eventBody[1]:t('أحد الطرفين','One of you');final removed=(m['body']??'').toString().startsWith('WALLPAPER_REMOVED');return AnimatedOpacity(opacity:_messageActionFocusActive ? .16 : 1.0,duration:const Duration(milliseconds:150),child:Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Center(child:Container(padding:const EdgeInsets.symmetric(horizontal:14,vertical:8),decoration:BoxDecoration(color:skin.partner.withValues(alpha:.78),borderRadius:BorderRadius.circular(18),border:Border.all(color:skin.accent.withValues(alpha:.2))),child:Text(removed?t('أزال $changed الخلفية المشتركة',' $changed removed the shared wallpaper'):t('غيّر $changed الخلفية المشتركة',' $changed changed the shared wallpaper'),textAlign:TextAlign.center,style:TextStyle(color:skin.accent,fontSize:11,fontWeight:FontWeight.w700))))));}
      return AnimatedOpacity(
       opacity:_messageActionFocusActive&&highlightedMessageId!=m['id'].toString()? .16:1.0,
       duration:const Duration(milliseconds:150),
       curve:Curves.easeOut,
       child:Column(mainAxisSize:MainAxisSize.min,children:[
       if(showDate)Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Center(child:Container(padding:const EdgeInsets.symmetric(horizontal:13,vertical:6),decoration:BoxDecoration(color:skin.partner.withValues(alpha:.82),borderRadius:BorderRadius.circular(18),border:Border.all(color:skin.accent.withValues(alpha:.18))),child:Text(_dateLabel(createdAt),style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w700))))),
       if(showTimeGap)_oursTimeGapPill(_time(createdAt),skin),
       if(m['edited_at']!=null||pinnedMessageIds.contains(m['id'].toString()))Padding(padding:const EdgeInsets.only(bottom:3),child:Align(alignment:mine?AlignmentDirectional.centerEnd:AlignmentDirectional.centerStart,child:Row(mainAxisSize:MainAxisSize.min,children:[if(pinnedMessageIds.contains(m['id'].toString()))Icon(Icons.push_pin_rounded,size:10,color:skin.accent),if(pinnedMessageIds.contains(m['id'].toString()))const SizedBox(width:3),if(pinnedMessageIds.contains(m['id'].toString()))Text(t('مثبّتة','Pinned'),style:TextStyle(color:skin.accent,fontSize:9,fontWeight:FontWeight.w800)),if(pinnedMessageIds.contains(m['id'].toString())&&m['edited_at']!=null)const SizedBox(width:5),if(m['edited_at']!=null)Text(t('تم التعديل','Edited'),style:TextStyle(color:skin.accent.withValues(alpha:.8),fontSize:9,fontWeight:FontWeight.w600))]))),
       Builder(builder:(messageContext)=>GestureDetector(
        onLongPress:()=>_showReactionPicker(messageContext,m,mine,type,path),
        onDoubleTap:()=>_toggleReaction(m,'❤️'),
        onHorizontalDragStart:isReplySwipeable?(_){setState((){_draggingReplyMessageId=m['id'].toString();_replyDragOffset=0;});}:null,
        onHorizontalDragUpdate:isReplySwipeable?(details){
         // Own messages: right in Arabic, left in English. Partner messages: the opposite.
         final delta=(details.primaryDelta??0)*swipeSign;
         if(_draggingReplyMessageId==m['id'].toString()){
          setState(()=>_replyDragOffset=(_replyDragOffset+delta).clamp(0.0,76.0).toDouble());
         }
        }:null,
        onHorizontalDragEnd:isReplySwipeable?(details){
         final velocity=(details.primaryVelocity??0)*swipeSign;
         final shouldReply=_draggingReplyMessageId==m['id'].toString()&&(_replyDragOffset>=58||(_replyDragOffset>=22&&velocity>520));
         setState((){_draggingReplyMessageId=null;_replyDragOffset=0;if(shouldReply)replyTo=m;});
        }:null,
        onHorizontalDragCancel:isReplySwipeable?(){if(_draggingReplyMessageId==m['id'].toString())setState((){_draggingReplyMessageId=null;_replyDragOffset=0;});}:null,
        child:Stack(clipBehavior:Clip.none,alignment:AlignmentDirectional.centerStart,children:[
         if(isReplySwipeable&&_draggingReplyMessageId==m['id'].toString())
          Positioned(left:swipeSign>0?5:null,right:swipeSign<0?5:null,child:Opacity(opacity:(_replyDragOffset/58).clamp(0.0,1.0).toDouble(),child:Transform.scale(scale:(.72+(_replyDragOffset/58).clamp(0.0,1.0).toDouble()*.28),child:Icon(Icons.reply_rounded,color:skin.accent,size:22)))),
         Transform.translate(offset:Offset((_draggingReplyMessageId==m['id'].toString()?_replyDragOffset*swipeSign:0),0),child:Padding(padding:const EdgeInsets.fromLTRB(0,3,0,5),child:Align(alignment:mine?AlignmentDirectional.centerEnd:AlignmentDirectional.centerStart,child:Row(mainAxisSize:MainAxisSize.max,mainAxisAlignment:mine?MainAxisAlignment.end:MainAxisAlignment.start,crossAxisAlignment:CrossAxisAlignment.center,children:[if(mine && m['local_pending']==true && type!='audio')SizedBox(width:11,height:11,child:CircularProgressIndicator(strokeWidth:1.6,color:skin.accent)),const SizedBox(width:5),Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:mine?CrossAxisAlignment.end:CrossAxisAlignment.start,children:[if(m['reply_to']!=null&&messages.any((r)=>r['id'].toString()==m['reply_to'].toString()))Builder(builder:(context){final original=messages.firstWhere((r)=>r['id'].toString()==m['reply_to'].toString());final originalType=(original['message_type']??'text').toString();
         final originalMime=(original['mime_type']??'').toString().toLowerCase();
         
         final originalMedia=originalType=='image'||originalType=='view_once'||originalType=='view_twice'?'image':(originalType=='video'||(originalType=='file'&&originalMime.startsWith('video/')))?'video':(originalType=='audio'||(originalType=='file'&&originalMime.startsWith('audio/')))?'audio':originalType=='sticker'?'sticker':'text';
         final originalPreviewType=(originalType=='view_once'||originalType=='view_twice')?originalType:originalMedia;
         final originalText=originalMedia=='image'?t('صورة','Photo'):originalMedia=='video'?t('مقطع فيديو','Video'):originalMedia=='audio'?t('رسالة صوتية','Voice message'):originalMedia=='sticker'?t('ملصق','Sticker'):(original['file_name']??original['body']??'').toString();
         return InkWell(onTap:()=>_jumpToMessage(original['id'].toString()),borderRadius:BorderRadius.circular(10),child:Container(constraints:BoxConstraints(maxWidth:MediaQuery.of(ctx).size.width*.70),margin:const EdgeInsets.only(bottom:4),padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),decoration:BoxDecoration(color:skin.bg.withValues(alpha:.68),borderRadius:BorderRadius.circular(10),border:Border.all(color:skin.accent.withValues(alpha:.3))),child:Row(mainAxisSize:MainAxisSize.min,children:[Text(original['sender_id']==uid?t('أنت','You'):(localPartnerName??widget.partnerName),style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w800)),const SizedBox(width:6),_OursMessageMiniPreview(message:original,mediaType:originalPreviewType,label:originalText,signedUrl:originalMedia=='image'||originalMedia=='video'||(originalMedia=='sticker'&&!original['body'].toString().startsWith('mssgs:'))?_signed(original['body'].toString()):null,accent:skin.accent)])));}),PhysicalShape(clipper:isOutlinedMedia?_RoundedMediaMessageClipper():(isVisualMessage?_MediaMessageClipper():_MessageBubbleClipper()),color:isOutlinedMedia||isVisualMessage?Colors.transparent:(mine?skin.mine:skin.partner),elevation:isOutlinedMedia||isVisualMessage?0:2.5,shadowColor:Colors.black.withValues(alpha:.22),clipBehavior:Clip.antiAlias,child:Container(
         constraints:BoxConstraints(minWidth:0,maxWidth:MediaQuery.of(context).size.width*.78),padding:isOutlinedMedia||isStickerMessage?EdgeInsets.zero:(isVisualMessage?const EdgeInsets.all(2):const EdgeInsets.symmetric(horizontal:12,vertical:8)),
         decoration:isStickerMessage?null:BoxDecoration(color:isVisualMessage?Colors.transparent:(highlightedMessageId==m['id'].toString()?Color.lerp(skin.accent,skin.mine,.55):(mine?skin.mine:skin.partner)),border:Border.all(color:highlightedMessageId==m['id'].toString()?skin.accent:(isOutlinedMedia?const Color(0xFFB9B4C6).withValues(alpha:.58):(mine?skin.accent.withValues(alpha:.20):_lavender.withValues(alpha:.14))),width:highlightedMessageId==m['id'].toString()?1.5:(isOutlinedMedia ? .8 : (isVisualMessage ? 0 : .55))),borderRadius:isOutlinedMedia?BorderRadius.circular(18):(isVisualMessage?BorderRadius.circular(15):null)),
         child:IntrinsicWidth(child:Column(crossAxisAlignment:CrossAxisAlignment.center,mainAxisSize:MainAxisSize.min,children:[



          if(type=='sticker'&&path.startsWith('mssgs:'))Center(child:Image.asset('assets/ours_stickers/animated/${path.substring(6)}.gif',width:108,height:108,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent,size:42)))
          else if(type=='sticker'&&localImagePath!=null&&File(localImagePath).existsSync())Center(child:Image.file(File(localImagePath),width:108,height:108,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent,size:42)))
          else if(type=='sticker')FutureBuilder<String>(future:_signedSticker(path),builder:(c,s)=>s.hasData?Center(child:Image.network(s.data!,width:108,height:108,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent,size:42))):SizedBox(width:110,height:90,child:Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:2))))
          else if(type=='view_once'||type=='view_twice')
            ((m['view_count'] as num?)?.toInt()??0)>=((m['max_views'] as num?)?.toInt()??1)||m['viewed_at']!=null
             ?Container(
              padding:const EdgeInsets.symmetric(horizontal:13,vertical:9),
              decoration:BoxDecoration(color:skin.accent.withValues(alpha:.10),borderRadius:BorderRadius.circular(15),border:Border.all(color:skin.accent.withValues(alpha:.34),width:1)),
              child:Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.visibility_off_outlined,color:skin.accent,size:16),const SizedBox(width:7),Text(t('تمت المشاهدة','Viewed'),style:TextStyle(color:skin.accent,fontSize:12,fontWeight:FontWeight.w800))]),
             )
             :localImagePath!=null&&File(localImagePath).existsSync()
              ?InkWell(
               onTap:m['local_pending']==true?null:()=>_consumeTemporaryMedia(m['id'].toString()),
               borderRadius:BorderRadius.circular(16),
               child:ConstrainedBox(
                constraints:const BoxConstraints(maxWidth:178,maxHeight:220),
                child:ClipRRect(
                 borderRadius:BorderRadius.circular(16),
                 child:Stack(children:[
                  if(_oursMessageIsVideo(m))
                   _TemporaryVideoAspectPreview(url:'',accent:skin.accent,file:File(localImagePath))
                  else
                   ImageFiltered(imageFilter:ImageFilter.blur(sigmaX:30,sigmaY:30),child:Image.file(File(localImagePath),fit:BoxFit.contain)),
                  Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(colors:[skin.bg.withValues(alpha:.28),skin.accent.withValues(alpha:.14),skin.partner.withValues(alpha:.40)])))),
                  Positioned.fill(child:Center(child:Padding(padding:const EdgeInsets.all(12),child:Column(mainAxisSize:MainAxisSize.min,mainAxisAlignment:MainAxisAlignment.center,children:[
                   Icon(_oursMessageIsVideo(m)?Icons.play_circle_fill_rounded:Icons.visibility_rounded,color:Colors.white,size:34),
                   const SizedBox(height:8),
                   Text(_oursMessageIsVideo(m)?t('اضغط لمشاهدة الفيديو','Tap to view video'):((m['max_views']==2)?t('اضغط لفتح · مرتين','Tap to open · twice'):t('اضغط لفتح الصورة','Tap to open image')),style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800),textAlign:TextAlign.center)
                  ])))),
                  
                 ]),
                ),
               ),
              )
              :FutureBuilder<String>(future:_signed(path),builder:(c,s)=>s.hasData
               ?InkWell(onTap:()=>_consumeTemporaryMedia(m['id'].toString()),borderRadius:BorderRadius.circular(16),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:178,maxHeight:220),child:ClipRRect(borderRadius:BorderRadius.circular(16),child:Stack(children:[
                if(m['mime_type']?.toString().startsWith('video/')==true)
                 _TemporaryVideoAspectPreview(url:s.data!,accent:skin.accent)
                else
                 ImageFiltered(imageFilter:ImageFilter.blur(sigmaX:30,sigmaY:30),child:Image.network(s.data!,fit:BoxFit.contain,color:skin.accent.withValues(alpha:.16),colorBlendMode:BlendMode.overlay)),
                Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(colors:[skin.bg.withValues(alpha:.28),skin.accent.withValues(alpha:.14),skin.partner.withValues(alpha:.40)])))),
                Positioned.fill(child:Center(child:Padding(padding:const EdgeInsets.all(12),child:Column(mainAxisSize:MainAxisSize.min,mainAxisAlignment:MainAxisAlignment.center,children:[
                 Icon(m['mime_type']?.toString().startsWith('video/')==true?Icons.play_circle_fill_rounded:Icons.visibility_rounded,color:Colors.white,size:34),
                 const SizedBox(height:8),
                 Text(m['mime_type']?.toString().startsWith('video/')==true?t('اضغط لمشاهدة الفيديو','Tap to view video'):((m['max_views']==2)?t('اضغط لفتح · مرتين','Tap to open · twice'):t('اضغط لفتح الصورة','Tap to open image')),style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800),textAlign:TextAlign.center)
                ]))))
               ]))))
               :SizedBox(width:160,height:110,child:Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:2))))
           else if(isVideoMessage&&localImagePath!=null&&File(localImagePath).existsSync())InkWell(onTap:()=>_playVideo(path,messageId:m['id'].toString(),localFile:File(localImagePath)),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:178,maxHeight:220),child:_LibraryVideoPreview(url:'',file:File(localImagePath),accent:skin.accent,maxWidth:178,maxHeight:220)))
          else if(isVideoMessage)FutureBuilder<String>(future:_signed(path),builder:(c,s){
           if(s.hasError)return InkWell(onTap:()=>_playVideo(path,messageId:m['id'].toString()),child:Container(width:180,height:102,decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(16)),child:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.play_circle_fill_rounded,color:skin.accent,size:38),const SizedBox(height:5),Text(t('تشغيل الفيديو','Play video'),style:TextStyle(color:skin.accent,fontSize:11,fontWeight:FontWeight.w700))]))));
           if(!s.hasData)return Container(width:180,height:102,decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(16)),child:Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:2)));
           return InkWell(onTap:()=>_playVideo(path,messageId:m['id'].toString()),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:178,maxHeight:220),child:_LibraryVideoPreview(url:s.data!,accent:skin.accent,maxWidth:178,maxHeight:220)));
          })
          else if(type=='image'&&localImagePath!=null&&File(localImagePath).existsSync())
            GestureDetector(
             onTap:()=>_openImageActions('',messageId:m['id'].toString(),localFile:File(localImagePath)),
             child:ClipRRect(
              borderRadius:BorderRadius.circular(18),
              child:ConstrainedBox(
               constraints:const BoxConstraints(maxWidth:178,maxHeight:220),
               child:Image.file(
                File(localImagePath),fit:BoxFit.contain,
                errorBuilder:(_,__,___)=>Padding(padding:const EdgeInsets.all(18),child:Text(t('تعذر عرض الصورة','Could not load image'),style:TextStyle(color:skin.accent))),
               ),
              ),
             ),
            )
           else if(type=='image')FutureBuilder<String>(future:_signed(path),builder:(c,s){
            if(s.hasError)return Padding(padding:const EdgeInsets.all(18),child:Text(t('تعذر تحميل الصورة','Could not load image'),style:TextStyle(color:skin.accent)));
            if(!s.hasData)return ClipRRect(borderRadius:BorderRadius.circular(18),child:Container(width:160,height:106,decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[skin.partner,skin.bg,skin.accent.withValues(alpha:.12)])),child:Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:2))));
            final url=s.data!;
            return GestureDetector(
             onTap:()=>_openImageActions(url,messageId:m['id'].toString()),
             child:ClipRRect(
              borderRadius:BorderRadius.circular(18),
              child:ConstrainedBox(
               constraints:const BoxConstraints(maxWidth:178,maxHeight:220),
               child:Image.network(
                url,fit:BoxFit.contain,
                loadingBuilder:(context,child,progress){
                 if(progress==null)return child;
                 return SizedBox(width:160,height:106,child:Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:2)));
                },
                errorBuilder:(_,__,___)=>Padding(padding:const EdgeInsets.all(18),child:Text(t('تعذر عرض الصورة','Image unavailable'),style:TextStyle(color:skin.accent))),
               ),
              ),
             ),
             );
           })
           else if(type=='file')InkWell(onTap:m['local_pending']==true?null:()=>_downloadFile(path,name:m['file_name']?.toString()),child:Row(mainAxisSize:MainAxisSize.min,children:[
           Icon(Icons.insert_drive_file_outlined,color:skin.accent,size:30),const SizedBox(width:8),
           Flexible(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text((m['file_name']??path.split('/').last.replaceFirst(RegExp(r'^\d+_'),'' )).toString(),maxLines:2,overflow:TextOverflow.ellipsis),
            Text('${((m['file_size'] as num?)?.toInt()??0)/1024>=1024?(((m['file_size'] as num?)?.toInt()??0)/1048576).toStringAsFixed(1)+' MB':(((m['file_size'] as num?)?.toInt()??0)/1024).toStringAsFixed(0)+' KB'} · ${(m['mime_type']??'').toString().split('/').last}',style:TextStyle(color:skin.accent,fontSize:10)),
            Text(t('اضغط لفتح الملف','Tap to open file'),style:TextStyle(color:skin.accent,fontSize:10))
           ]))
          ]))
          else if(type=='audio'&&m['local_pending']==true)Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.graphic_eq_rounded,color:skin.accent,size:26),const SizedBox(width:9),Text(t('جارٍ إرسال التسجيل','Sending voice message'),style:TextStyle(color:skin.accent,fontSize:11,fontWeight:FontWeight.w700))])
          else if(type=='audio')_DirectAudioBubble(path:path,skin:skin,signed:_signed,cache:_cachedMediaFile,ar:ar)
          else if(type=='text')Text(path,textAlign:TextAlign.start,textDirection:_oursMessageTextDirection(path,Directionality.of(ctx)),softWrap:true,style:_messageFontFamily=='System'?const TextStyle(color:Colors.white,fontSize:16.5,fontWeight:FontWeight.w500,height:1.32):GoogleFonts.getFont(_messageFontFamily,color:Colors.white,fontSize:16.5,fontWeight:FontWeight.w500,height:1.32))
          else Center(child:Text(path,textAlign:TextAlign.center,style:const TextStyle(color:Colors.white,fontSize:14,height:1.35))),
         ]))
        ))])])))),
         if(mine && m['read_at']!=null)
          PositionedDirectional(end:0,bottom:-15,child:Text(t('تمت المشاهدة','Seen'),style:TextStyle(color:skin.accent.withValues(alpha:.88),fontSize:9,fontWeight:FontWeight.w700))),
       ]),
      )),
      if((messageReactions[m['id'].toString()]??const <Map<String,dynamic>>[]).isNotEmpty)
       Padding(padding:const EdgeInsetsDirectional.only(top:1,bottom:4),child:Align(alignment:mine?AlignmentDirectional.centerEnd:AlignmentDirectional.centerStart,child:Padding(padding:EdgeInsetsDirectional.only(start:mine?0:10,end:mine?10:0),child:_reactionBadges(m['id'].toString())))),
       ]),
      );
     })),
     AnimatedOpacity(
      opacity:_messageActionFocusActive ? 0.16 : 1.0,
      duration:const Duration(milliseconds:150),
      child:OursMusicMiniBar(compact:true,backgroundColor:skin.partner.withValues(alpha:.96),accentColor:skin.accent,secondaryColor:skin.accent.withValues(alpha:.78)),
     ),
     if(replyTo != null && !recording)
      AnimatedOpacity(opacity:_messageActionFocusActive ? 0.16 : 1.0,duration:const Duration(milliseconds:150),child:Padding(padding:const EdgeInsets.fromLTRB(12,0,12,3),child:Container(
       padding:const EdgeInsetsDirectional.fromSTEB(10,6,6,6),decoration:_oursGlassPanelDecoration(skin,radius:15),
       child:Row(children:[
        Container(width:28,height:28,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.13),shape:BoxShape.circle,border:Border.all(color:skin.accent.withValues(alpha:.24))),child:Icon(Icons.reply_rounded,color:skin.accent,size:15)),
        const SizedBox(width:7),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
         Text(t('الرد على رسالة','Replying to message'),style:TextStyle(color:skin.accent,fontSize:9,fontWeight:FontWeight.w800)),
         const SizedBox(height:1),
         Builder(builder:(ctx){
           final replyType=(replyTo!['message_type']??'text').toString();
           final replyBody=(replyTo!['body']??'').toString();
           final isReplyImage=replyType=='image'||replyType=='view_once'||replyType=='view_twice';
           final replyLabel=replyType=='audio'?t('رسالة صوتية','Voice message')
            :isReplyImage?t('صورة','Photo')
            :(replyType=='video'||(replyType=='file'&&(replyTo!['mime_type']??'').toString().startsWith('video/')))?t('مقطع فيديو','Video')
            :replyType=='sticker'?t('ملصق','Sticker')
            :replyType=='file'?(replyTo!['file_name']??t('ملف مرفق','Attachment')).toString()
            :replyBody;
           return Row(mainAxisSize:MainAxisSize.min,children:[
            if(isReplyImage&&replyBody.isNotEmpty)FutureBuilder<String>(future:_signed(replyBody),builder:(ctx,s)=>Container(width:42,height:42,margin:const EdgeInsetsDirectional.only(end:8),decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(8)),clipBehavior:Clip.antiAlias,child:s.hasData?Image.network(s.data!,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Icon(Icons.image_outlined,color:skin.accent,size:18)):Icon(Icons.image_outlined,color:skin.accent,size:18))),
             if((replyType=='video'||(replyType=='file'&&(replyTo!['mime_type']??'').toString().startsWith('video/')))&&replyBody.isNotEmpty)FutureBuilder<String>(future:_signed(replyBody),builder:(ctx,s)=>Container(width:54,height:42,margin:const EdgeInsetsDirectional.only(end:8),clipBehavior:Clip.antiAlias,decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(8)),child:s.hasData?_LibraryVideoPreview(url:s.data!,accent:skin.accent,maxWidth:54,maxHeight:42):Center(child:Icon(Icons.play_circle_outline_rounded,color:skin.accent,size:19)))),
            if(replyType=='audio')Padding(padding:const EdgeInsetsDirectional.only(end:8),child:Icon(Icons.graphic_eq_rounded,color:skin.accent,size:20)),
            if(replyType=='video'||(replyType=='file'&&(replyTo!['mime_type']??'').toString().startsWith('video/')))Padding(padding:const EdgeInsetsDirectional.only(end:8),child:Icon(Icons.play_circle_outline_rounded,color:skin.accent,size:20)),
            Expanded(child:Text(replyLabel,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white.withValues(alpha:.9),fontSize:11,height:1.15)))
           ]);
          }),
        ])),
        IconButton(constraints:const BoxConstraints.tightFor(width:28,height:28),padding:EdgeInsets.zero,onPressed:()=>setState(()=>replyTo=null),icon:Icon(Icons.close_rounded,color:skin.accent,size:15)),
       ]),
      ))),
    AnimatedOpacity(opacity:_messageActionFocusActive ? 0.16 : 1.0,duration:const Duration(milliseconds:150),child:SafeArea(top:false,child:Container(margin:const EdgeInsets.fromLTRB(10,4,10,6),padding:const EdgeInsets.fromLTRB(9,8,9,7),decoration:_oursGlassPanelDecoration(skin),
     child:recording?Row(children:[
      IconButton(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,onPressed:sending?null:_cancelRecording,tooltip:t('إلغاء التسجيل','Cancel recording'),icon:Icon(Icons.close_rounded,color:skin.accent.withValues(alpha:.82),size:21)),
      Expanded(child:Container(padding:const EdgeInsets.symmetric(horizontal:14,vertical:11),decoration:BoxDecoration(gradient:LinearGradient(begin:AlignmentDirectional.centerStart,end:AlignmentDirectional.centerEnd,colors:[skin.partner.withValues(alpha:.92),skin.partner.withValues(alpha:.58)]),borderRadius:BorderRadius.circular(20),border:Border.all(color:skin.accent.withValues(alpha:.22))),child:Row(children:[
       Icon(Icons.graphic_eq_rounded,color:skin.accent,size:22),const SizedBox(width:10),
       Expanded(child:Text(t('تسجيل صوتي','Recording audio'),style:TextStyle(color:skin.accent,fontSize:12,fontWeight:FontWeight.w700))),
       Container(padding:const EdgeInsets.symmetric(horizontal:11,vertical:6),decoration:BoxDecoration(color:skin.bg.withValues(alpha:.48),borderRadius:BorderRadius.circular(12),border:Border.all(color:skin.accent.withValues(alpha:.16))),child:Text('${recordingElapsed.inMinutes.toString().padLeft(2,'0')}:${(recordingElapsed.inSeconds%60).toString().padLeft(2,'0')}',style:TextStyle(color:skin.accent,fontSize:15,fontWeight:FontWeight.w800,fontFeatures:const [FontFeature.tabularFigures()]))),
      ]))),
      IconButton(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,onPressed:sending?null:_sendRecording,tooltip:t('إيقاف وإرسال التسجيل','Stop and send recording'),icon:Icon(Icons.send_rounded,color:skin.accent))
     ]):Column(mainAxisSize:MainAxisSize.min,children:[
      if(downloading)Padding(padding:const EdgeInsets.symmetric(horizontal:14,vertical:4),child:LinearProgressIndicator(value:downloadProgress,color:skin.accent,minHeight:2)),
      if(partnerTyping)Padding(padding:const EdgeInsetsDirectional.fromSTEB(16,0,16,6),child:Align(alignment:AlignmentDirectional.centerStart,child:Text(t('يكتب الآن…','Typing…'),style:TextStyle(color:skin.accent,fontSize:11,fontStyle:FontStyle.italic)))),
       Row(crossAxisAlignment:CrossAxisAlignment.center,children:[
      if(recording)IconButton(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,onPressed:_cancelRecording,tooltip:t('إلغاء التسجيل','Cancel recording'),icon:Icon(Icons.delete_outline_rounded,color:skin.accent,size:22)),
      if(recording)Expanded(child:Container(
       padding:const EdgeInsets.symmetric(horizontal:12,vertical:9),
       decoration:BoxDecoration(color:skin.partner.withValues(alpha:.72),borderRadius:BorderRadius.circular(22),border:Border.all(color:skin.accent.withValues(alpha:.25))),
       child:Column(mainAxisSize:MainAxisSize.min,children:[
        Row(children:[
         Container(width:9,height:9,decoration:const BoxDecoration(color:Colors.redAccent,shape:BoxShape.circle)),
         const SizedBox(width:8),
         Expanded(child:Text(t('تسجيل صوتي','Audio recording'),style:TextStyle(color:skin.accent,fontSize:12,fontWeight:FontWeight.w700))),
         Text('${recordingElapsed.inMinutes.toString().padLeft(2,'0')}:${(recordingElapsed.inSeconds%60).toString().padLeft(2,'0')}',style:TextStyle(color:skin.accent,fontSize:15,fontWeight:FontWeight.w900,fontFeatures:const [FontFeature.tabularFigures()])),
        ]),
        const SizedBox(height:7),
        ClipRRect(borderRadius:BorderRadius.circular(5),child:LinearProgressIndicator(value:null,minHeight:3,backgroundColor:skin.accent.withValues(alpha:.18),color:Colors.redAccent))
       ])
      )),
      if(!recording)IconButton(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,visualDensity:VisualDensity.standard,onPressed:uploading||sending?null:_showAttachments,tooltip:t('إرفاق صورة أو ملف أو ملصق','Attach photo, file or sticker'),icon:Icon(Icons.add_circle_outline_rounded,color:skin.accent,size:22)),
      if(!recording)Expanded(child:TextField(controller:input,minLines:1,maxLines:5,textInputAction:TextInputAction.send,textDirection:Directionality.of(context),style:const TextStyle(fontSize:14,height:1.25),textAlignVertical:TextAlignVertical.center,onChanged:_handleTyping,onSubmitted:(_)=>_sendText(),decoration:InputDecoration(isDense:true,hintText:t('اكتب رسالة…','Write a message…'),hintStyle:const TextStyle(fontSize:13,height:1.25),filled:true,fillColor:skin.partner.withValues(alpha:.94),border:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.10),width:.7)),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.10),width:.7)),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.48),width:1.1)),contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:12)))),
      if(!recording)IconButton(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,visualDensity:VisualDensity.standard,onPressed:uploading||sending?null:_startRecording,tooltip:t('تسجيل صوتي','Record audio'),icon:Icon(Icons.mic_none_rounded,color:skin.accent,size:22)),
      IconButton.filled(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,visualDensity:VisualDensity.standard,onPressed:recording?_sendRecording:(sending||uploading?null:_sendText),style:IconButton.styleFrom(backgroundColor:skin.accent,foregroundColor:skin.bg),icon:sending?const SizedBox(width:17,height:17,child:CircularProgressIndicator(strokeWidth:2)):Icon(recording?Icons.send_rounded:Icons.send_rounded,size:20))
     ])]))))
   ]),
  ]));
 }
}

class OursAiPage extends StatefulWidget{
 final String spaceId;const OursAiPage({super.key,required this.spaceId});
 @override State<OursAiPage> createState()=>_OursAiPageState();
}
class _OursAiPageState extends State<OursAiPage>{
 final db=Supabase.instance.client,input=TextEditingController(),scroll=ScrollController();
 final messages=<Map<String,String>>[];
 Map<String,String>? replyToMessage;
 bool sending=false,includeContext=false;String? wallpaperPath;double wallpaperOpacity=.22,wallpaperZoom=1,wallpaperRotation=0,wallpaperDim=.55,wallpaperOffsetX=0,wallpaperOffsetY=0;_ChatSkin skin=_skins.first;
 bool get ar=>Localizations.localeOf(context).languageCode=='ar';String t(String a,String e)=>ar?a:e;
 @override void initState(){super.initState();_restore();_loadAppearance();}
 Future<void> _loadAppearance()async{
  final p=await SharedPreferences.getInstance(),id=_normalizeOursSkinId(p.getString('ours_ai_skin')??'ours');
  final found=_skins.where((x)=>x.id==id);
  if(mounted)setState((){skin=found.isEmpty?_skins.first:found.first;wallpaperPath=p.getString('ours_ai_wallpaper');wallpaperOpacity=p.getDouble('ours_ai_wallpaper_opacity')??.22;wallpaperZoom=p.getDouble('ours_ai_wallpaper_zoom')??1;wallpaperRotation=p.getDouble('ours_ai_wallpaper_rotation')??0;wallpaperDim=p.getDouble('ours_ai_wallpaper_dim')??.55;wallpaperOffsetX=p.getDouble('ours_ai_wallpaper_offset_x')??0;wallpaperOffsetY=p.getDouble('ours_ai_wallpaper_offset_y')??0;});
 }
 Future<void> _chooseTheme()async{
  final selected=await showModalBottomSheet<String>(context:context,backgroundColor:const Color(0xFF100D1B),showDragHandle:true,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(14,8,14,18),child:Column(mainAxisSize:MainAxisSize.min,children:[
   Row(children:[Icon(Icons.palette_rounded,color:skin.accent,size:24),const SizedBox(width:9),Expanded(child:Text(t('أجواء OURS','OURS atmospheres'),style:TextStyle(color:skin.accent,fontSize:19,fontWeight:FontWeight.w900))),Text(t('اختر مزاجك','Choose your mood'),style:const TextStyle(color:_lavender,fontSize:10))]),
   const SizedBox(height:12),Container(width:double.infinity,padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:skin.bg,borderRadius:BorderRadius.circular(20),border:Border.all(color:skin.accent.withValues(alpha:.28))),child:Row(children:[Container(width:42,height:42,decoration:BoxDecoration(gradient:LinearGradient(colors:[skin.mine,skin.partner,skin.accent.withValues(alpha:.5)]),borderRadius:BorderRadius.circular(14)),child:Icon(Icons.chat_bubble_rounded,color:skin.accent)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t('معاينة الثيم الحالي','Current theme preview'),style:TextStyle(color:skin.accent,fontWeight:FontWeight.w800)),Text(ar?skin.ar:skin.en,style:const TextStyle(color:Colors.white,fontSize:12))]))])),
   const SizedBox(height:10),Flexible(child:GridView.builder(shrinkWrap:true,physics:const BouncingScrollPhysics(),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,mainAxisSpacing:10,crossAxisSpacing:10,childAspectRatio:1.55),itemCount:_skins.length,itemBuilder:(ctx,i){final x=_skins[i];final active=x.id==skin.id;return InkWell(onTap:()=>Navigator.pop(ctx,x.id),borderRadius:BorderRadius.circular(18),child:Container(clipBehavior:Clip.antiAlias,padding:const EdgeInsets.all(10),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),border:Border.all(color:active?x.accent:Colors.white.withValues(alpha:.14),width:active?2:1)),child:Stack(children:[Positioned.fill(child:CustomPaint(painter:_ChatAtmospherePainter(x))),Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withValues(alpha:.12),Colors.transparent,Colors.black.withValues(alpha:.42)])))),Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Container(width:9,height:9,decoration:BoxDecoration(color:x.accent,shape:BoxShape.circle)),const Spacer(),if(active)Icon(Icons.check_circle_rounded,color:x.accent,size:17)]),const Spacer(),Row(children:[Container(width:23,height:12,decoration:BoxDecoration(color:x.mine,borderRadius:BorderRadius.circular(8))),const SizedBox(width:4),Container(width:20,height:12,decoration:BoxDecoration(color:x.partner,borderRadius:BorderRadius.circular(8))),const Spacer(),Icon(Icons.auto_awesome_rounded,color:x.accent,size:15)]),const SizedBox(height:5),Text(ar?x.ar:x.en,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:11))])])));})),const SizedBox(height:6),Text(t('ألوان وخلفيات مصممة لكل مزاج','A distinct palette and atmosphere for every mood'),style:const TextStyle(color:_lavender,fontSize:10))
  ]))));
  if(selected==null)return;final p=await SharedPreferences.getInstance();await p.setString('ours_ai_skin',selected);
  if(mounted)setState(()=>skin=_skins.firstWhere((x)=>x.id==selected,orElse:()=>_skins.first));
 }
 Future<void> _chooseWallpaper()async{
  final result=await _openOursWallpaperStudio(context:context,skin:skin,t:t,currentPath:wallpaperPath,preferenceKey:'ours_ai_wallpaper',filePrefix:'ours_ai',currentOpacity:wallpaperOpacity,currentZoom:wallpaperZoom,currentRotation:wallpaperRotation,currentDim:wallpaperDim,currentOffsetX:wallpaperOffsetX,currentOffsetY:wallpaperOffsetY,previewMessages:[{'sender_id':db.auth.currentUser!.id,'message_type':'text','body':t('مرحبًا، كيف أقدر أساعدك؟','Hello, how can I help?')},{'sender_id':'ours-ai','message_type':'text','body':t('هذه معاينة لمحادثة OURS AI','Preview of OURS AI chat')}],currentUserId:db.auth.currentUser!.id,partnerName:'OURS AI');
  if(result==null)return;
  if(mounted)setState((){
   wallpaperPath=result['path'] as String?;
   wallpaperOpacity=(result['opacity'] as num).toDouble();wallpaperZoom=(result['zoom'] as num).toDouble();wallpaperRotation=(result['rotation'] as num).toDouble();wallpaperDim=(result['dim'] as num).toDouble();wallpaperOffsetX=(result['offset_x'] as num).toDouble();wallpaperOffsetY=(result['offset_y'] as num).toDouble();
  });
 }
 Future<List<Map<String,String>>> _context() async{
  final rows=await db.from('duo_messages').select('body,sender_id').eq('space_id',widget.spaceId).eq('message_type','text').isFilter('deleted_at',null).order('created_at',ascending:false).limit(20);
  return List<Map<String,dynamic>>.from(rows).reversed.map((r)=>{'sender':r['sender_id']==db.auth.currentUser!.id?(ar?'أنا':'Me'):(ar?'الشريك':'Partner'),'text':r['body'].toString()}).toList();
 }
 Future<void> _aiMessageActions(Map<String,String> message)async{
  final choice=await showModalBottomSheet<String>(context:context,backgroundColor:const Color(0xFF211B31),showDragHandle:true,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
   ListTile(leading:Icon(Icons.copy_rounded,color:skin.accent),title:Text(t('نسخ','Copy'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'copy')),
   ListTile(leading:Icon(Icons.reply_rounded,color:skin.accent),title:Text(t('رد','Reply'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'reply')),
   if(message['role']=='user')ListTile(leading:Icon(Icons.edit_rounded,color:skin.accent),title:Text(t('تعديل','Edit'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'edit')),
   ListTile(leading:const Icon(Icons.delete_outline_rounded,color:Colors.redAccent),title:Text(t('حذف','Delete'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'delete'))
  ])));
  if(choice=='copy'){await Clipboard.setData(ClipboardData(text:message['content']??''));ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تم النسخ','Copied'))));return;}
  if(choice=='reply'){setState(()=>replyToMessage=Map<String,String>.from(message));return;}
  if(choice=='delete'){setState(()=>messages.remove(message));await _persist();return;}
  if(choice=='edit'){
   final controller=TextEditingController(text:message['content']??'');
   final edited=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:skin.bg,title:Text(t('تعديل الرسالة','Edit message')),content:TextField(controller:controller,maxLines:5,autofocus:true),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(t('حفظ','Save')))]));
   controller.dispose();if(edited==null||edited.isEmpty)return;
   setState(()=>message['content']=edited);await _persist();
  }
 }
 Future<void> _send({String? preset,String task='chat'}) async{
  final text=(preset??input.text).trim();if(text.isEmpty||sending)return;
  final reply = replyToMessage;
  setState(() {
   sending = true;
   messages.add({
    'role': 'user',
    'content': text,
    'created_at': DateTime.now().toIso8601String(),
    if (reply != null) 'reply_to': reply['content'] ?? '',
    if (reply != null) 'reply_role': reply['role'] ?? 'assistant',
   });
   replyToMessage = null;
  });
  input.clear();_persist();_bottom();
  try{
   final ctx=includeContext?await _context():<Map<String,String>>[];
   final history=(messages.length>12?messages.sublist(messages.length-12):messages).map((m)=>({
    'role':m['role']??'user',
    'content':((m['reply_to']?.isNotEmpty==true)?'Replying to: ${m['reply_to']}\\n\\n':'')+(m['content']??'')
   })).toList();
   final r=await db.functions.invoke('ours-ai',body:{'space_id':widget.spaceId,'task':task,'messages':history,'context':ctx});
   final data=r.data is Map?Map<String,dynamic>.from(r.data):<String,dynamic>{};
   if(r.status!=200){final e=data['error']?.toString()??'';if(e=='GEMINI_SETUP_REQUIRED')throw Exception(t('مفتاح الذكاء الاصطناعي غير مضبوط على الخادم.','AI provider key is not configured on the server.'));
    if(e=='AI_LIMIT_REACHED')throw Exception(t('وصلنا لحد الاستخدام الحالي، حاول لاحقًا.','Usage limit reached. Try later.'));if(r.status==403)throw Exception(t('لا تملك صلاحية هذه المحادثة.','Conversation access denied.'));throw Exception(t('تعذر الاتصال بمساعد OURS.','Could not reach OURS AI.'));
   }
   final answer=data['answer']?.toString()??'';if(answer.isEmpty)throw Exception('Empty response');
   if(mounted){messages.add({'role':'assistant','content':answer,'created_at':DateTime.now().toIso8601String()});await _persist();}_bottom();
  }catch(e){
   if(mounted){final raw=e.toString().toLowerCase();final friendly=raw.contains('socket')||raw.contains('network')||raw.contains('connection')||raw.contains('timeout')?t('تعذر الاتصال بمساعد OURS. تحقق من الإنترنت وحاول مجددًا.','Could not reach OURS AI. Check your connection and retry.'):raw.contains('limit')?t('وصلنا إلى حد الاستخدام الحالي. حاول لاحقًا.','Usage limit reached. Please try later.'):t('تعذر إكمال الطلب الآن. حاول مرة أخرى.','Could not complete the request. Please retry.');messages.add({'role':'assistant','content':friendly,'created_at':DateTime.now().toIso8601String()});await _persist();}_bottom();
  }finally{if(mounted)setState(()=>sending=false);}
 }
 void _bottom()=>WidgetsBinding.instance.addPostFrameCallback((_){if(scroll.hasClients)scroll.animateTo(scroll.position.maxScrollExtent,duration:const Duration(milliseconds:220),curve:Curves.easeOut);});
 String _time(String? value){final date=DateTime.tryParse(value??'')?.toLocal();return date==null?'':_oursMessageTimestamp(date,ar);}
 String _dateLabel(DateTime date){final today=DateUtils.dateOnly(DateTime.now()),day=DateUtils.dateOnly(date);if(day==today)return t('اليوم','Today');if(day==today.subtract(const Duration(days:1)))return t('أمس','Yesterday');return _oursDate(day,ar);}
 void _jumpToMessage(int index){if(!scroll.hasClients)return;scroll.animateTo((index*155.0).clamp(0.0,scroll.position.maxScrollExtent),duration:const Duration(milliseconds:320),curve:Curves.easeOutCubic);}
 Future<void> _search()async{
  final controller=TextEditingController();
  final query=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:skin.bg,title:Text(t('البحث في محادثة AI','Search AI chat')),content:TextField(controller:controller,autofocus:true,decoration:InputDecoration(hintText:t('اكتب كلمة للبحث','Search for a word'))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(t('بحث','Search')))]));
  controller.dispose();if(query==null||query.isEmpty)return;
  final found=<int>[];for(var i=0;i<messages.length;i++){if((messages[i]['content']??'').toLowerCase().contains(query.toLowerCase()))found.add(i);}
  if(!mounted)return;
  await showModalBottomSheet<void>(context:context,backgroundColor:skin.bg,isScrollControlled:true,builder:(ctx)=>SafeArea(child:SizedBox(height:MediaQuery.of(ctx).size.height*.6,child:ListView(children:found.reversed.map((i)=>ListTile(title:Text(messages[i]['content']??'',maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white)),subtitle:Text(_time(messages[i]['created_at']),style:TextStyle(color:skin.accent)),onTap:(){Navigator.pop(ctx);_jumpToMessage(i);})).toList()))));
 }

 Future<void> _restore() async{try{final p=await SharedPreferences.getInstance();final raw=p.getString('ours_ai_history_'+db.auth.currentUser!.id);if(raw!=null){final decoded=(jsonDecode(raw) as List).map((e)=>Map<String,String>.from(e)).toList();if(mounted)setState(()=>messages.addAll(decoded));}}catch(_){} }
 Future<void> _persist() async{try{final p=await SharedPreferences.getInstance();await p.setString('ours_ai_history_'+db.auth.currentUser!.id,jsonEncode(messages.take(100).toList()));}catch(_){} }
 @override void dispose(){input.dispose();scroll.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:skin.bg,appBar:AppBar(backgroundColor:Colors.transparent,flexibleSpace:Padding(padding:const EdgeInsets.fromLTRB(10,5,10,8),child:DecoratedBox(decoration:_oursGlassPanelDecoration(skin))),elevation:0,scrolledUnderElevation:0,toolbarHeight:66,centerTitle:false,titleSpacing:0,surfaceTintColor:Colors.transparent,leadingWidth:48,leading:Padding(padding:const EdgeInsetsDirectional.only(start:5),child:IconButton(tooltip:t('رجوع','Back'),onPressed:()=>Navigator.maybePop(context),padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:36,height:36),icon:Icon(Icons.arrow_back_ios_new_rounded,color:skin.accent,size:19))),title:Row(mainAxisSize:MainAxisSize.min,children:[Container(width:40,height:40,decoration:BoxDecoration(color:skin.partner,border:Border.all(color:skin.accent.withValues(alpha:.35)),shape:BoxShape.circle),child:Icon(Icons.auto_awesome_rounded,color:skin.accent,size:20)),const SizedBox(width:9),Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('OURS AI',style:TextStyle(color:skin.accent,letterSpacing:1.3,fontWeight:FontWeight.w800,fontSize:14)),Text(t('مساعدك الذكي','Your private assistant'),style:TextStyle(color:skin.accent.withValues(alpha:.75),fontSize:10))])]),actions:[
  _oursHeaderCircleButton(icon:Icons.search,accent:skin.accent,onPressed:_search),
  _oursHeaderCircleButton(icon:Icons.palette_outlined,accent:skin.accent,onPressed:_chooseTheme),
  _oursHeaderCircleButton(icon:Icons.wallpaper_outlined,accent:skin.accent,onPressed:_chooseWallpaper)
 ]),
  body:Stack(children:[
   if(wallpaperPath==null)Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_ChatAtmospherePainter(skin)))),
   if(wallpaperPath!=null)Positioned.fill(child:IgnorePointer(child:ClipRect(child:Transform.translate(offset:Offset(wallpaperOffsetX,wallpaperOffsetY),child:Transform.rotate(angle:wallpaperRotation,child:Transform.scale(scale:wallpaperZoom,child:Opacity(opacity:(.55+wallpaperOpacity).clamp(.55,1.0),child:Image.file(File(wallpaperPath!),fit:BoxFit.cover,errorBuilder:(_,__,___)=>CustomPaint(painter:_ChatAtmospherePainter(skin)))))))))),
   if(wallpaperPath!=null)Positioned.fill(child:IgnorePointer(child:ColoredBox(color:skin.bg.withValues(alpha:wallpaperDim)))),
    Positioned.fill(child:IgnorePointer(child:_oursAtmosphereDepth(skin))),
   SafeArea(child:Column(children:[
    Container(margin:const EdgeInsets.fromLTRB(12,8,12,4),padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(15)),child:Row(children:[Icon(Icons.lock_outline_rounded,color:skin.accent,size:19),const SizedBox(width:9),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t('سياق المحادثة','Chat context'),style:const TextStyle(fontWeight:FontWeight.w700,fontSize:12,color:Colors.white)),Text(t('اختياري · مغلق افتراضيًا','Optional · off by default'),style:TextStyle(color:skin.accent,fontSize:10))])),Switch(value:includeContext,onChanged:(v)=>setState(()=>includeContext=v),activeColor:skin.accent)])),
    SizedBox(height:40,child:SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(mainAxisSize:MainAxisSize.min,children:[
     ActionChip(label:Text(t('أفكار لنا','Ideas for us')),onPressed:sending?null:()=>_send(preset:t('اقترح أنشطة مناسبة لشخصين.','Suggest activities for two people.'),task:'ideas')),
     ActionChip(label:Text(t('تلخيص المحادثة','Summarize chat')),onPressed:sending||!includeContext?null:()=>_send(preset:t('لخّص آخر محادثاتنا.','Summarize our recent chat.'),task:'summary')),
     ActionChip(label:Text(t('خطط وأهداف','Plans')),onPressed:sending?null:()=>_send(preset:t('ساعدني أضع خطة عملية لأهدافي مع خطوات صغيرة قابلة للتنفيذ.','Help me create a practical plan with small actionable steps.'),task:'organize')),
     ActionChip(label:Text(t('مساعدة دراسية','Study help')),onPressed:sending?null:()=>_send(preset:t('ساعدني أذاكر موضوعًا بطريقة مبسطة مع أسئلة تدريبية.','Help me study a topic simply with practice questions.'),task:'study')),
     ActionChip(label:Text(t('أفكار إبداعية','Brainstorm')),onPressed:sending?null:()=>_send(preset:t('اعطني أفكارًا إبداعية ومختلفة لمشاريع وأنشطة ممتعة.','Give me creative and unusual project and activity ideas.'),task:'brainstorm')),
     ActionChip(label:Text(t('فضفضة وكتابة','Journal')),onPressed:sending?null:()=>_send(preset:t('ساعدني أرتب أفكاري وأكتب ما أشعر به بطريقة واضحة.','Help me organize my thoughts and journal clearly.'),task:'journal'))
    ]))),
    Padding(padding:const EdgeInsets.all(10),child:Text(t('قد تتم معالجة سؤالك عبر مزوّد ذكاء اصطناعي خارجي. لا تفعّل سياق المحادثة إلا إذا رغبت بإرسال الرسائل الأخيرة.','Your prompt may be processed by an external AI provider. Enable chat context only if you want recent messages shared.'),textAlign:TextAlign.center,style:TextStyle(color:skin.accent,fontSize:10))),
    Divider(color:skin.accent.withValues(alpha:.2)),
    Expanded(child:ListView.builder(controller:scroll,padding:const EdgeInsets.all(14),itemCount:messages.length,itemBuilder:(c,i){
     final m=messages[i],mine=m['role']=='user',date=DateTime.tryParse(m['created_at']??'')?.toLocal(),previous=i>0?DateTime.tryParse(messages[i-1]['created_at']??'')?.toLocal():null;
     final showDate=date!=null&&(previous==null||DateUtils.dateOnly(date)!=DateUtils.dateOnly(previous));
     final showTimeGap=date!=null&&previous!=null&&!showDate&&date.difference(previous)>const Duration(minutes:5);
     final aiReplySwipeSign=mine?(Directionality.of(c)==ui.TextDirection.rtl?1.0:-1.0):(Directionality.of(c)==ui.TextDirection.rtl?-1.0:1.0);
     return Column(children:[
      if(showDate)Padding(padding:const EdgeInsets.symmetric(vertical:9),child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:5),decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(14)),child:Text(_dateLabel(date),style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w700)))),
      if(showTimeGap)_oursTimeGapPill(_time(m['created_at']),skin,vertical:8),
      Align(
       alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
       child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
         if (m['reply_to']?.isNotEmpty == true)
          Container(
           constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .72),
           margin: const EdgeInsets.only(bottom: 5),
           padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
           decoration: BoxDecoration(color: skin.partner.withValues(alpha: .82), borderRadius: BorderRadius.circular(13), border: Border.all(color: skin.accent.withValues(alpha: .30), width: .8)),
           child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(t('الرسالة الأصلية', 'Original message'), style: TextStyle(color: skin.accent, fontSize: 9, fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(m['reply_to']!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: .86), fontSize: 11)),
           ]),
          ),
         Stack(
          clipBehavior: Clip.none,
          children: [
           GestureDetector(
            onLongPress: () => _aiMessageActions(m),
            onHorizontalDragEnd: (details) {
             final velocity=(details.primaryVelocity??0)*aiReplySwipeSign;
             if(velocity>350)setState(()=>replyToMessage=Map<String,String>.from(m));
            },
            child: _OursUnifiedMessageSurface(
             skin: skin,
             isMine: mine,
             child: Text(m['content'] ?? '', textAlign: TextAlign.start, textDirection: _oursMessageTextDirection((m['content'] ?? '').toString(), Directionality.of(context)), style: const TextStyle(height: 1.32, fontSize: 14.5, color: Colors.white)),
            ),
           ),
           if (sending && mine && i == messages.length - 1)
            PositionedDirectional(start:-16,top:0,bottom:0,child:Center(child:SizedBox(width:11,height:11,child:CircularProgressIndicator(strokeWidth:1.6,color:skin.accent)))),
          ],
         ),
        ],
       ),
      )
     ]);
    })),
    
    // Keep the music player as its own chat-level row, never inside the reply/composer surface.
    Padding(padding:const EdgeInsets.fromLTRB(0,4,0,7),child:OursMusicMiniBar(compact:true,backgroundColor:skin.partner.withValues(alpha:.96),accentColor:skin.accent,secondaryColor:skin.accent.withValues(alpha:.78))),
      if(replyToMessage!=null)
       Padding(padding:const EdgeInsets.fromLTRB(4,0,4,5),child:Row(children:[
        Container(width:28,height:28,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.13),shape:BoxShape.circle,border:Border.all(color:skin.accent.withValues(alpha:.24))),child:Icon(Icons.reply_rounded,color:skin.accent,size:15)),
        const SizedBox(width:7),
        Expanded(child:Container(padding:const EdgeInsetsDirectional.fromSTEB(9,3,3,3),decoration:BoxDecoration(color:skin.bg.withValues(alpha:.72),borderRadius:BorderRadius.circular(10),border:Border.all(color:skin.accent.withValues(alpha:.22))),child:Row(children:[
         Expanded(child:Text(replyToMessage!['content']??'',maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:skin.accent,fontSize:11,height:1.15))),
         IconButton(constraints:const BoxConstraints.tightFor(width:26,height:26),padding:EdgeInsets.zero,onPressed:()=>setState(()=>replyToMessage=null),icon:Icon(Icons.close,color:skin.accent,size:14)),
        ])))
       ])),
    SafeArea(top:false,child:Container(
     margin:const EdgeInsets.fromLTRB(10,4,10,6),
     padding:const EdgeInsets.fromLTRB(9,8,9,7),
     decoration:_oursGlassPanelDecoration(skin),
     child:Column(mainAxisSize:MainAxisSize.min,children:[
      Row(children:[
      Expanded(child:TextField(controller:input,minLines:1,maxLines:4,textInputAction:TextInputAction.send,onSubmitted:(_)=>_send(),decoration:InputDecoration(isDense:true,hintText:t('اسأل OURS AI…','Ask OURS AI…'),filled:true,fillColor:skin.partner.withValues(alpha:.94),border:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.10),width:.7)),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.10),width:.7)),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.48),width:1.1)),contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:12)))),
      const SizedBox(width:5),IconButton.filled(constraints:const BoxConstraints.tightFor(width:42,height:42),onPressed:sending?null:()=>_send(),style:IconButton.styleFrom(backgroundColor:skin.accent,foregroundColor:skin.bg),icon:sending?const SizedBox(width:17,height:17,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.send_rounded))
      ])
     ])))
   ]))
  ]));
}

class _DirectAudioBubble extends StatefulWidget{
 final String path;final _ChatSkin skin;final Future<String> Function(String) signed;final Future<File?> Function(String) cache;final bool ar;
 const _DirectAudioBubble({required this.path,required this.skin,required this.signed,required this.cache,required this.ar});
 @override State<_DirectAudioBubble> createState()=>_DirectAudioBubbleState();
}
class _DirectAudioBubbleState extends State<_DirectAudioBubble>{
 final player=AudioPlayer();bool loading=false,sourceReady=false;Duration totalDuration=Duration.zero;String? cachedSourcePath;
 String _time(Duration d)=>'${d.inMinutes.toString().padLeft(2,'0')}:${(d.inSeconds%60).toString().padLeft(2,'0')}';
 @override void initState(){super.initState();player.onDurationChanged.listen((duration){if(mounted&&duration>Duration.zero)setState(()=>totalDuration=duration);});_prepareSource();}
 Future<bool> _prepareSource() async{
  try{
   final cached=await widget.cache(widget.path);
   if(cached!=null){
    cachedSourcePath=cached.path;
    await player.setSource(DeviceFileSource(cached.path));
   }else{
    final url=await widget.signed(widget.path);
    await player.setSource(UrlSource(url));
   }
   var duration=await player.getDuration();
   if(duration==null||duration==Duration.zero){await Future<void>.delayed(const Duration(milliseconds:250));duration=await player.getDuration();}
   if(mounted&&duration!=null&&duration>Duration.zero)setState(()=>totalDuration=duration!);
   sourceReady=true;return true;
  }catch(_){sourceReady=false;return false;}
 }
 Future<void> _toggle() async{
  if(player.state==PlayerState.playing){await player.pause();return;}
  if(loading)return;
  setState(()=>loading=true);
  try{
   if(!sourceReady)await _prepareSource();
   if(player.state==PlayerState.paused){
    await player.resume();
   }else{
    // Starting from stopped/completed must call play with a fresh source;
    // resume() only resumes a paused player and can silently do nothing otherwise.
    await player.stop();
    if(cachedSourcePath!=null){
     await player.play(DeviceFileSource(cachedSourcePath!));
    }else{
     final freshUrl=await widget.signed(widget.path);
     await player.play(UrlSource(freshUrl));
    }
    sourceReady=true;
   }
  }catch(_){sourceReady=false;if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.ar?'تعذر تشغيل الصوت، تحقق من الاتصال':'Audio could not play')));}
  finally{if(mounted)setState(()=>loading=false);}
 }
 @override void didUpdateWidget(covariant _DirectAudioBubble oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.path!=widget.path){sourceReady=false;cachedSourcePath=null;totalDuration=Duration.zero;unawaited(() async {await player.stop();await _prepareSource();}());}}
 @override void dispose(){player.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>StreamBuilder<PlayerState>(
  stream:player.onPlayerStateChanged,initialData:player.state,builder:(c,state){
   final playing=state.data==PlayerState.playing;
   return SizedBox(width:194,child:Row(mainAxisSize:MainAxisSize.min,children:[
    StreamBuilder<Duration>(stream:player.onDurationChanged,initialData:Duration.zero,builder:(c,d){
     final streamedDuration=d.data??Duration.zero;
     final duration=streamedDuration>Duration.zero?streamedDuration:totalDuration;
     return StreamBuilder<Duration>(stream:player.onPositionChanged,initialData:Duration.zero,builder:(c,p){
      final position=p.data??Duration.zero;
      return Text(_time(playing?position:duration),style:TextStyle(color:widget.skin.accent,fontSize:9,fontWeight:FontWeight.w700,fontFeatures:const [FontFeature.tabularFigures()]));
     });
    }),
    const SizedBox(width:7),
    Expanded(child:StreamBuilder<Duration>(stream:player.onDurationChanged,initialData:Duration.zero,builder:(c,d){
     final streamedDuration=d.data??Duration.zero;
     final duration=streamedDuration>Duration.zero?streamedDuration:totalDuration;
     return StreamBuilder<Duration>(stream:player.onPositionChanged,initialData:Duration.zero,builder:(c,p){
      final position=p.data??Duration.zero;
      final progress=duration.inMilliseconds==0?0.0:(position.inMilliseconds/duration.inMilliseconds).clamp(0.0,1.0);
      return LayoutBuilder(builder:(ctx,limits)=>GestureDetector(behavior:HitTestBehavior.opaque,onTapDown:(e){final x=(e.localPosition.dx/limits.maxWidth).clamp(0.0,1.0);if(duration>Duration.zero)player.seek(Duration(milliseconds:(duration.inMilliseconds*x).round()));},child:SizedBox(height:20,width:limits.maxWidth,child:CustomPaint(painter:_VoiceWavePainter(widget.skin.accent,progress)))));
     });
    })),
    const SizedBox(width:7),
    Material(color:widget.skin.accent.withValues(alpha:.14),shape:CircleBorder(side:BorderSide(color:widget.skin.accent.withValues(alpha:.30),width:.8)),child:InkWell(customBorder:const CircleBorder(),onTap:loading?null:_toggle,child:SizedBox(width:31,height:31,child:Center(child:loading?SizedBox(width:14,height:14,child:CircularProgressIndicator(strokeWidth:1.7,color:widget.skin.accent)):Icon(playing?Icons.pause_rounded:Icons.play_arrow_rounded,color:widget.skin.accent,size:19))))),
   ]));
  },
 );
}

class _VoiceWavePainter extends CustomPainter{
 final Color accent;final double progress;const _VoiceWavePainter(this.accent,this.progress);
 @override void paint(Canvas canvas,Size size){
  const count=30;const gap=1.65;
  final barWidth=(size.width-gap*(count-1))/count;
  for(var i=0;i<count;i++){
   final value=(math.sin(i*.67).abs()*.48+math.cos(i*.23).abs()*.38+(i%7)*.025).clamp(.16,.94);
   final h=size.height*value;
   final rect=Rect.fromLTWH(i*(barWidth+gap),(size.height-h)/2,barWidth,h);
   canvas.drawRRect(
    RRect.fromRectAndRadius(rect, Radius.circular(barWidth)),
    Paint()..color = (i / count < progress ? accent : accent.withValues(alpha: .30)),
   );
  }
 }
 @override bool shouldRepaint(covariant _VoiceWavePainter old)=>old.progress!=progress||old.accent!=accent;
}

class OursSelfChatPage extends StatefulWidget{
 const OursSelfChatPage({super.key});
 @override State<OursSelfChatPage> createState()=>_OursSelfChatPageState();
}
class _OursSelfChatPageState extends State<OursSelfChatPage>{
 Timer? _selfOutboxTimer;bool _syncingSelfOutbox=false;
 final db=Supabase.instance.client,input=TextEditingController(),scroll=ScrollController(),picker=ImagePicker();
 final Map<String,Future<String>> urls={};final List<Map<String,dynamic>> rows=[];
 RealtimeChannel? channel;AudioRecorder? recorder;Timer? recordingTimer;DateTime? recordingStartedAt;Duration recordingElapsed=Duration.zero;String? recordingPath,wallpaperPath;double wallpaperOpacity=.22,wallpaperZoom=1,wallpaperRotation=0,wallpaperDim=.55,wallpaperOffsetX=0,wallpaperOffsetY=0;
 Map<String,dynamic>? replyTo;_ChatSkin skin=_skins.first;
 bool loading=true,sending=false,uploading=false,recording=false;
 bool get ar=>Localizations.localeOf(context).languageCode=='ar';
 String t(String a,String e)=>ar?a:e;
 String get uid=>db.auth.currentUser!.id;
 @override void initState(){super.initState();_loadSelfSkin();_load();_listen();_selfOutboxTimer=Timer.periodic(const Duration(seconds:15),(_)=>_syncSelfOutbox());}
 Future<void> _loadSelfSkin()async{
  final p=await SharedPreferences.getInstance();
  final id=_normalizeOursSkinId(p.getString('ours_self_skin')??'ours');
  final found=_skins.where((x)=>x.id==id);
  if(mounted)setState((){skin=found.isEmpty?_skins.first:found.first;wallpaperPath=p.getString('ours_self_wallpaper');wallpaperOpacity=p.getDouble('ours_self_wallpaper_opacity')??.22;wallpaperZoom=p.getDouble('ours_self_wallpaper_zoom')??1;wallpaperRotation=p.getDouble('ours_self_wallpaper_rotation')??0;wallpaperDim=p.getDouble('ours_self_wallpaper_dim')??.55;wallpaperOffsetX=p.getDouble('ours_self_wallpaper_offset_x')??0;wallpaperOffsetY=p.getDouble('ours_self_wallpaper_offset_y')??0;});
 }
 Future<void> _chooseTheme()async{
  final selected=await showModalBottomSheet<String>(context:context,backgroundColor:const Color(0xFF100D1B),showDragHandle:true,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(14,8,14,18),child:Column(mainAxisSize:MainAxisSize.min,children:[
   Row(children:[Icon(Icons.palette_rounded,color:skin.accent,size:24),const SizedBox(width:9),Expanded(child:Text(t('أجواء OURS','OURS atmospheres'),style:TextStyle(color:skin.accent,fontSize:19,fontWeight:FontWeight.w900))),Text(t('اختر مزاجك','Choose your mood'),style:const TextStyle(color:_lavender,fontSize:10))]),
   const SizedBox(height:12),Container(width:double.infinity,padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:skin.bg,borderRadius:BorderRadius.circular(20),border:Border.all(color:skin.accent.withValues(alpha:.28))),child:Row(children:[Container(width:42,height:42,decoration:BoxDecoration(gradient:LinearGradient(colors:[skin.mine,skin.partner,skin.accent.withValues(alpha:.5)]),borderRadius:BorderRadius.circular(14)),child:Icon(Icons.chat_bubble_rounded,color:skin.accent)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t('معاينة الثيم الحالي','Current theme preview'),style:TextStyle(color:skin.accent,fontWeight:FontWeight.w800)),Text(ar?skin.ar:skin.en,style:const TextStyle(color:Colors.white,fontSize:12))]))])),
   const SizedBox(height:10),Flexible(child:GridView.builder(shrinkWrap:true,physics:const BouncingScrollPhysics(),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,mainAxisSpacing:10,crossAxisSpacing:10,childAspectRatio:1.55),itemCount:_skins.length,itemBuilder:(ctx,i){final x=_skins[i];final active=x.id==skin.id;return InkWell(onTap:()=>Navigator.pop(ctx,x.id),borderRadius:BorderRadius.circular(18),child:Container(clipBehavior:Clip.antiAlias,padding:const EdgeInsets.all(10),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),border:Border.all(color:active?x.accent:Colors.white.withValues(alpha:.14),width:active?2:1)),child:Stack(children:[Positioned.fill(child:CustomPaint(painter:_ChatAtmospherePainter(x))),Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withValues(alpha:.12),Colors.transparent,Colors.black.withValues(alpha:.42)])))),Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Container(width:9,height:9,decoration:BoxDecoration(color:x.accent,shape:BoxShape.circle)),const Spacer(),if(active)Icon(Icons.check_circle_rounded,color:x.accent,size:17)]),const Spacer(),Row(children:[Container(width:23,height:12,decoration:BoxDecoration(color:x.mine,borderRadius:BorderRadius.circular(8))),const SizedBox(width:4),Container(width:20,height:12,decoration:BoxDecoration(color:x.partner,borderRadius:BorderRadius.circular(8))),const Spacer(),Icon(Icons.auto_awesome_rounded,color:x.accent,size:15)]),const SizedBox(height:5),Text(ar?x.ar:x.en,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:11))])])));})),const SizedBox(height:6),Text(t('ألوان وخلفيات مصممة لكل مزاج','A distinct palette and atmosphere for every mood'),style:const TextStyle(color:_lavender,fontSize:10))
  ]))));
  if(selected==null)return;final p=await SharedPreferences.getInstance();await p.setString('ours_self_skin',selected);
  if(mounted)setState(()=>skin=_skins.firstWhere((x)=>x.id==selected,orElse:()=>_skins.first));
 }
 Future<void> _chooseWallpaper()async{
  final result=await _openOursWallpaperStudio(context:context,skin:skin,t:t,currentPath:wallpaperPath,preferenceKey:'ours_self_wallpaper',filePrefix:'ours_self',currentOpacity:wallpaperOpacity,currentZoom:wallpaperZoom,currentRotation:wallpaperRotation,currentDim:wallpaperDim,currentOffsetX:wallpaperOffsetX,currentOffsetY:wallpaperOffsetY,previewMessages:[{'sender_id':uid,'message_type':'text','body':t('هذه معاينة لمراسلة نفسك','Preview of Saved messages')},{'sender_id':uid,'message_type':'text','body':t('الخلفية تظهر خلف الرسائل تمامًا','Wallpaper preview behind your notes')}],currentUserId:uid,partnerName:t('مراسلة نفسي','Saved messages'));
  if(result==null)return;
  if(mounted)setState((){
   wallpaperPath=result['path'] as String?;
   wallpaperOpacity=(result['opacity'] as num).toDouble();wallpaperZoom=(result['zoom'] as num).toDouble();wallpaperRotation=(result['rotation'] as num).toDouble();wallpaperDim=(result['dim'] as num).toDouble();wallpaperOffsetX=(result['offset_x'] as num).toDouble();wallpaperOffsetY=(result['offset_y'] as num).toDouble();
  });
 }
 String get _selfCacheKey=>'ours_self_cache_$uid';
 String get _selfOutboxKey=>'ours_self_outbox_$uid';
 String _newSelfMessageId(){
  final random=math.Random.secure(),bytes=List<int>.generate(16,(_)=>random.nextInt(256));
  bytes[6]=(bytes[6]&15)|64;bytes[8]=(bytes[8]&63)|128;
  final h=bytes.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();
  return '${h.substring(0,8)}-${h.substring(8,12)}-${h.substring(12,16)}-${h.substring(16,20)}-${h.substring(20)}';
 }
 Future<void> _persistSelfCache()async{
  try{final p=await SharedPreferences.getInstance();final safe=rows.where((r)=>!['view_once','view_twice'].contains(r['message_type'])).toList();await p.setString(_selfCacheKey,jsonEncode(safe));}catch(_){}
 }
 Future<List<Map<String,dynamic>>> _readSelfOutbox()async{
  try{final p=await SharedPreferences.getInstance(),raw=p.getString(_selfOutboxKey);if(raw==null)return [];return (jsonDecode(raw) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();}catch(_){return [];}
 }
 Future<void> _writeSelfOutbox(List<Map<String,dynamic>> items)async{
  final p=await SharedPreferences.getInstance();if(items.isEmpty){await p.remove(_selfOutboxKey);return;}await p.setString(_selfOutboxKey,jsonEncode(items));
 }
 Future<void> _queueSelfText(String body,String? replyId,{String? id,String? createdAt})async{
  final row=<String,dynamic>{'id':id??_newSelfMessageId(),'user_id':uid,'body':body,'message_type':'text','reply_to':replyId,'created_at':createdAt??DateTime.now().toUtc().toIso8601String(),'local_pending':true};
  final queue=await _readSelfOutbox();if(!queue.any((e)=>e['id'].toString()==row['id'].toString()))queue.add(row);await _writeSelfOutbox(queue);
  if(!mounted)return;final index=rows.indexWhere((e)=>e['id'].toString()==row['id'].toString());
  if(index<0)setState(()=>rows.add(row));else setState(()=>rows[index]=row);
  await _persistSelfCache();_bottom();
 }
 Future<void> _queueSelfMedia(Uint8List bytes,String name,String type,String mime,{String? replyId,String? messageId,String? createdAt})async{
  if(bytes.isEmpty)throw Exception('Empty attachment');
  final root=await getApplicationSupportDirectory();
  final dir=Directory('${root.path}/ours_self_outbox/${uid}');
  await dir.create(recursive:true);
  final id=messageId??_newSelfMessageId();
  final safe=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_').replaceAll('..','_');
  final local=File('${dir.path}/${id}_${safe}');
  await local.writeAsBytes(bytes,flush:true);
  final row=<String,dynamic>{
   'id':id,'user_id':uid,'body':local.path,'message_type':type,
   'file_name':name,'file_size':bytes.length,'mime_type':mime,'reply_to':replyId,
   'created_at':createdAt??DateTime.now().toUtc().toIso8601String(),
   'local_file_path':local.path,'storage_path':'self/${uid}/${id}_${safe}',
   'outbox_kind':'media','local_pending':true,
  };
  final queue=await _readSelfOutbox();
  queue.removeWhere((item)=>item['id'].toString()==id);
  queue.add(row);await _writeSelfOutbox(queue);
  if(!mounted)return;
  final index=rows.indexWhere((item)=>item['id'].toString()==id);
  if(index<0)setState(()=>rows.add(row));else setState(()=>rows[index]=row);
  await _persistSelfCache();_bottom();
  _notice(t('حُفظ المرفق على الجهاز وسيُرسل تلقائيًا عند عودة الاتصال','Attachment saved on this device and will send automatically when connection returns'));
 }
 Future<void> _syncSelfOutbox()async{
  if(_syncingSelfOutbox||!mounted||!OursOfflineService.hasNetworkInterface.value)return;
  _syncingSelfOutbox=true;
  try{
   final queue=await _readSelfOutbox();if(queue.isEmpty)return;
   final remaining=<Map<String,dynamic>>[];
   for(var i=0;i<queue.length;i++){
    final item=queue[i];
    try{
     Map<String,dynamic> payload;
     if(item['outbox_kind']=='media'){
      final local=File(item['local_file_path'].toString());
      if(!await local.exists())throw Exception('Queued attachment missing');
      final remotePath=item['storage_path'].toString();
      await db.storage.from('ours-direct-media').upload(remotePath,local,fileOptions:FileOptions(
       contentType:(item['mime_type']??'application/octet-stream').toString(),upsert:true,cacheControl:'3600',
      ));
      payload=<String,dynamic>{
       'id':item['id'],'user_id':uid,'body':remotePath,'message_type':item['message_type'],
       'file_name':item['file_name'],'file_size':item['file_size'],'mime_type':item['mime_type'],
       'reply_to':item['reply_to'],'created_at':item['created_at'],
      };
      await db.from('ours_self_messages').upsert(payload,onConflict:'id',ignoreDuplicates:true);
      final root=await getApplicationSupportDirectory();
      final cacheDir=Directory('${root.path}/ours_self_media_cache');await cacheDir.create(recursive:true);
      final cached=await local.copy('${cacheDir.path}/${item['id']}_${item['file_name'].toString().replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_')}');
      if(await local.exists())await local.delete();
      payload['local_file_path']=cached.path;
     }else{
      payload=Map<String,dynamic>.from(item)..remove('local_pending');
      await db.from('ours_self_messages').upsert(payload,onConflict:'id',ignoreDuplicates:true);
     }
     final index=rows.indexWhere((r)=>r['id'].toString()==item['id'].toString());
     if(mounted&&index>=0)setState(()=>rows[index]=payload);
    }catch(_){remaining.addAll(queue.skip(i));break;}
   }
   await _writeSelfOutbox(remaining);await _persistSelfCache();
  }finally{_syncingSelfOutbox=false;}
 }
 Future<void> _load()async{
  List<Map<String,dynamic>> cached=[];
  List<Map<String,dynamic>> queued=[];
  try{
   final p=await SharedPreferences.getInstance(),raw=p.getString(_selfCacheKey);
   if(raw!=null){try{cached=(jsonDecode(raw) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();}catch(_){}}
   queued=await _readSelfOutbox();
   if(!OursOfflineService.hasNetworkInterface.value){
    final merged=<String,Map<String,dynamic>>{for(final r in cached)r['id'].toString():r,for(final r in queued)r['id'].toString():r};
    if(mounted)setState(()=>rows..clear()..addAll(merged.values)..sort((a,b)=>(a['created_at']??'').toString().compareTo((b['created_at']??'').toString())));
    return;
   }
   final data=await db.from('ours_self_messages').select().order('created_at',ascending:true).timeout(const Duration(seconds:8));
   final merged=<String,Map<String,dynamic>>{};
   for(final raw in data){
    final row=Map<String,dynamic>.from(raw);
    final cachedRow=cached.where((item)=>item['id'].toString()==row['id'].toString());
    if(cachedRow.isNotEmpty){
     final local=cachedRow.first['local_file_path']?.toString()??'';
     if(local.isNotEmpty&&await File(local).exists())row['local_file_path']=local;
    }
    merged[row['id'].toString()]=row;
   }
   for(final item in queued){merged[item['id'].toString()]=item;}
   if(mounted)setState(()=>rows..clear()..addAll(merged.values)..sort((a,b)=>(a['created_at']??'').toString().compareTo((b['created_at']??'').toString())));
   await _persistSelfCache();await _syncSelfOutbox();
  }catch(_){
   final merged=<String,Map<String,dynamic>>{for(final r in cached)r['id'].toString():r,for(final r in queued)r['id'].toString():r};
   if(mounted)setState(()=>rows..clear()..addAll(merged.values)..sort((a,b)=>(a['created_at']??'').toString().compareTo((b['created_at']??'').toString())));
  }finally{if(mounted)setState(()=>loading=false);}
  _bottom();
 }
 void _listen(){
  final filter=PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'user_id',value:uid);
  channel=db.channel('ours-self-$uid')
   .onPostgresChanges(event:PostgresChangeEvent.insert,schema:'public',table:'ours_self_messages',filter:filter,callback:(p){
    final row=Map<String,dynamic>.from(p.newRecord);
    if(!mounted||rows.any((r)=>r['id'].toString()==row['id'].toString()))return;
    setState(()=>rows.add(row));unawaited(_persistSelfCache());
   })
   .onPostgresChanges(event:PostgresChangeEvent.update,schema:'public',table:'ours_self_messages',filter:filter,callback:(p){
    final row=Map<String,dynamic>.from(p.newRecord),index=rows.indexWhere((r)=>r['id'].toString()==row['id'].toString());
    if(mounted&&index>=0){setState(()=>rows[index]=row);unawaited(_persistSelfCache());}
   })
   .onPostgresChanges(event:PostgresChangeEvent.delete,schema:'public',table:'ours_self_messages',callback:(p){
    final id=p.oldRecord['id']?.toString();if(!mounted||id==null)return;
    setState(()=>rows.removeWhere((r)=>r['id'].toString()==id));unawaited(_persistSelfCache());
   }).subscribe();
 }
 void _notice(String s){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}
 Future<void> _send()async{
  final text=input.text.trim();if(text.isEmpty||sending)return;
  final id=_newSelfMessageId(),created=DateTime.now().toUtc().toIso8601String(),replyId=null;
  final row=<String,dynamic>{'id':id,'user_id':uid,'body':text,'message_type':'text','reply_to':replyId,'created_at':created,'local_pending':true};
  setState((){sending=true;rows.add(row);});_bottom();
  try{
   await db.from('ours_self_messages').upsert({...row}..remove('local_pending'),onConflict:'id',ignoreDuplicates:true).timeout(const Duration(seconds:8));
   if(mounted)setState(()=>rows[rows.indexWhere((r)=>r['id'].toString()==id)]={...row}..remove('local_pending'));
   input.clear();await _persistSelfCache();_bottom();
  }catch(_){
   await _queueSelfText(text,replyId,id:id,createdAt:created);
   input.clear();
   _notice(t('حُفظت الرسالة على هذا الجهاز وستُرسل عند عودة الاتصال','Message saved on this device and will send when connection returns'));
  }finally{if(mounted)setState(()=>sending=false);}
 }
 String _selfMime(String name){
  const types={'jpg':'image/jpeg','jpeg':'image/jpeg','png':'image/png','webp':'image/gif','gif':'image/gif','mp4':'video/mp4','m4v':'video/x-m4v','mov':'video/quicktime','webm':'video/webm','m4a':'audio/mp4','aac':'audio/aac','mp3':'audio/mpeg','ogg':'audio/ogg','pdf':'application/pdf','txt':'text/plain','csv':'text/csv','doc':'application/msword','docx':'application/vnd.openxmlformats-officedocument.wordprocessingml.document','xls':'application/vnd.ms-excel','xlsx':'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet','ppt':'application/vnd.ms-powerpoint','pptx':'application/vnd.openxmlformats-officedocument.presentationml.presentation','zip':'application/zip'};
  return types[name.split('.').last.toLowerCase()]??'';
 }
 Future<void> _uploadSelfFile(File file,String name,String type,{bool showUploading=true})async{
  if(!await file.exists()){_notice(t('الملف غير موجود','File is missing'));return;}
  final size=await file.length(),mime=_selfMime(name);
  if(size<=0||size>100*1024*1024){_notice(size<=0?t('الملف فارغ','File is empty'):t('الحد الأقصى 100 ميجابايت','Maximum size is 100 MB'));return;}
  if(mime.isEmpty){_notice(t('صيغة الملف غير مدعومة','Unsupported file format'));return;}
  if(showUploading&&mounted)setState(()=>uploading=true);
  final bytes=await file.readAsBytes();
  final id=_newSelfMessageId(),created=DateTime.now().toUtc().toIso8601String();
  final safe=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_').replaceAll('..','_');
  final remotePath='self/${uid}/${id}_${safe}';
  try{
   final root=await getApplicationSupportDirectory();
   final cacheDir=Directory('${root.path}/ours_self_media_cache');await cacheDir.create(recursive:true);
   final cached=await file.copy('${cacheDir.path}/${id}_${safe}');
   await db.storage.from('ours-direct-media').upload(remotePath,file,fileOptions:FileOptions(contentType:mime,upsert:true,cacheControl:'3600'));
   final payload=<String,dynamic>{
    'id':id,'user_id':uid,'body':remotePath,'message_type':type,
    'file_name':name,'file_size':size,'mime_type':mime,'reply_to':null,
    'created_at':created,
   };
   await db.from('ours_self_messages').upsert(payload,onConflict:'id',ignoreDuplicates:true);
   final localRow=<String,dynamic>{...payload,'local_file_path':cached.path};
   if(mounted){
    final index=rows.indexWhere((r)=>r['id'].toString()==id);
    if(index<0)setState(()=>rows.add(localRow));else setState(()=>rows[index]=localRow);
    
   }
   await _persistSelfCache();_bottom();
  }catch(_){
   try{await _queueSelfMedia(bytes,name,type,mime,replyId:null,messageId:id,createdAt:created);}
   catch(queueError){_notice(t('تعذر رفع الملف أو حفظه محليًا: $queueError','Could not upload or save the file locally: $queueError'));}
  }finally{if(mounted&&showUploading)setState(()=>uploading=false);}
 }

 Future<void> _uploadSelf(Uint8List bytes,String name,String type,{bool showUploading=true})async{
  if(bytes.isEmpty)return;
  if(bytes.length>100*1024*1024){_notice(t('الحد الأقصى 100 ميجابايت','Maximum size is 100 MB'));return;}
  final mime=_selfMime(name);
  if(mime.isEmpty){_notice(t('نوع الملف غير مدعوم','Unsupported file type'));return;}
  if(showUploading&&mounted)setState(()=>uploading=true);
  final id=_newSelfMessageId(),created=DateTime.now().toUtc().toIso8601String();
  final safe=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_').replaceAll('..','_');
  final remotePath='self/${uid}/${id}_${safe}';
  try{
   final root=await getApplicationSupportDirectory();
   final cacheDir=Directory('${root.path}/ours_self_media_cache');await cacheDir.create(recursive:true);
   final cached=File('${cacheDir.path}/${id}_${safe}');
   await cached.writeAsBytes(bytes,flush:true);
   await db.storage.from('ours-direct-media').uploadBinary(remotePath,bytes,fileOptions:FileOptions(contentType:mime,upsert:true,cacheControl:'3600'));
   final payload=<String,dynamic>{
    'id':id,'user_id':uid,'body':remotePath,'message_type':type,
    'file_name':name,'file_size':bytes.length,'mime_type':mime,'reply_to':null,
    'created_at':created,
   };
   await db.from('ours_self_messages').upsert(payload,onConflict:'id',ignoreDuplicates:true);
   final localRow=<String,dynamic>{...payload,'local_file_path':cached.path};
   if(mounted){
    final index=rows.indexWhere((r)=>r['id'].toString()==id);
    if(index<0)setState(()=>rows.add(localRow));else setState(()=>rows[index]=localRow);
    
   }
   await _persistSelfCache();_bottom();
  }catch(_){
   try{await _queueSelfMedia(bytes,name,type,mime,replyId:null,messageId:id,createdAt:created);}
   catch(queueError){_notice(t('تعذر حفظ المرفق محليًا: $queueError','Could not save attachment locally: $queueError'));}
  }finally{if(mounted&&showUploading)setState(()=>uploading=false);}
 }
 Future<void> _pickImage({bool sticker=false})async{
  try{
   if(sticker){
    final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['png','jpg','jpeg','webp','gif'],withData:true);
    if(result==null||result.files.isEmpty)return;
    final file=result.files.single,bytes=file.bytes??(file.path==null?null:await File(file.path!).readAsBytes());
    if(bytes==null)throw Exception('sticker');
    await _uploadSelf(bytes,'self_sticker_'+DateTime.now().millisecondsSinceEpoch.toString()+'.'+file.name.split('.').last.toLowerCase(),'sticker');
   }else{
    final f=await picker.pickImage(source:ImageSource.gallery,imageQuality:94,maxWidth:2400,maxHeight:2400);if(f==null)return;
    final ext=f.name.split('.').last.toLowerCase(),name=['png','webp'].contains(ext)?f.name:'self_'+DateTime.now().millisecondsSinceEpoch.toString()+'.jpg';
    await _uploadSelf(await f.readAsBytes(),name,'image');
   }
  }catch(_){_notice(t('تعذر اختيار الصورة','Could not select image'));}
 }
 Future<void> _pickFile()async{
  try{
   final result=await FilePicker.platform.pickFiles(withData:false);
   if(result==null||result.files.isEmpty)return;
   final f=result.files.single,mime=_selfMime(f.name);
   if(mime.startsWith('video/')&&f.path!=null){await _uploadSelfFile(File(f.path!),f.name,'file');return;}
   final bytes=f.bytes??(f.path==null?null:await File(f.path!).readAsBytes());
   if(bytes==null)throw Exception('file');
   await _uploadSelf(bytes,f.name,'file');
  }catch(_){_notice(t('تعذر اختيار الملف','Could not select file'));}
 }
 
 Future<void> _startRecording()async{
  final r=recorder??=AudioRecorder();
  try{if(!await r.hasPermission()){_notice(t('اسمح باستخدام الميكروفون أولًا','Allow microphone access first'));return;}
   final dir=await getTemporaryDirectory(),path='${dir.path}/ours_self_${DateTime.now().microsecondsSinceEpoch}.m4a';
   await r.start(const RecordConfig(encoder:AudioEncoder.aacLc,bitRate:96000,sampleRate:44100,numChannels:1,echoCancel:true,noiseSuppress:true),path:path);
   if(mounted){recordingTimer?.cancel();recordingStartedAt=DateTime.now();recordingElapsed=Duration.zero;setState((){recordingPath=path;recording=true;});recordingTimer=Timer.periodic(const Duration(seconds:1),(_){if(!mounted||recordingStartedAt==null)return;final elapsed=DateTime.now().difference(recordingStartedAt!);setState(()=>recordingElapsed=elapsed);});}
  }catch(_){_notice(t('تعذر بدء التسجيل','Could not start recording'));}
 }
 Future<void> _stopRecording({bool send=true})async{
  final r=recorder;if(r==null||!recording)return;recordingTimer?.cancel();recordingStartedAt=null;recordingElapsed=Duration.zero;
  String? path;
  try{path=await r.stop();if(send&&path!=null){final file=File(path);if(await file.exists())if(mounted)setState(()=>sending=true);await _uploadSelf(await file.readAsBytes(),'voice_${DateTime.now().millisecondsSinceEpoch}.m4a','audio',showUploading:false);}}
  catch(_){_notice(t('تعذر إرسال التسجيل','Could not send recording'));}
  finally{if(path!=null){try{final file=File(path);if(await file.exists())await file.delete();}catch(_){}}
   if(mounted)setState((){recording=false;recordingPath=null;sending=false;});}
 }
 Future<void> _playSelfVideo(String path)async{
  if(!mounted||path.isEmpty)return;
  try{
   final local=File(path);final exists=await local.exists();
   final url=exists?'':await _signedSelf(path);if(!mounted)return;
   await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>_OursVideoPlayerScreen(url:url,file:exists?local:null,accent:skin.accent,ar:ar)));
  }catch(_){_notice(t('تعذر تشغيل الفيديو. تحقق من الاتصال.','Could not play video. Check your connection.'));}
 }
 Future<void> _pickVideo()async{
  try{
   final picked=await picker.pickVideo(source:ImageSource.gallery,maxDuration:const Duration(minutes:2));
   if(picked==null)return;
   final file=File(picked.path),name=picked.name.isNotEmpty?picked.name:File(picked.path).uri.pathSegments.last;
   final extension=name.split('.').last.toLowerCase();
   if(!['mp4','mov','webm'].contains(extension)){_notice(t('صيغة الفيديو غير مدعومة','Unsupported video format'));return;}
   await _uploadSelfFile(file,name,'file');
  }catch(e){_notice(t('تعذر اختيار الفيديو: $e','Could not select video: $e'));}
 }
 Future<void> _showAttachments()async{
  final choice=await showModalBottomSheet<String>(context:context,backgroundColor:skin.bg,showDragHandle:true,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(18,8,18,22),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text(t('إرسال الوسائط','Share media'),style:TextStyle(color:skin.accent,fontSize:18,fontWeight:FontWeight.w800)),
   const SizedBox(height:5),Text(t('اختر ما تريد مشاركته','Choose what you want to share'),style:TextStyle(color:skin.accent.withValues(alpha:.65),fontSize:12)),
   const SizedBox(height:16),
   Row(children:[
    Expanded(child:_selfAttachmentTile(ctx,'image',Icons.photo_rounded,t('صورة','Photo'),t('إرسال الصور','Send photos'),const Color(0xFF9C83F5))),
    const SizedBox(width:10),Expanded(child:_selfAttachmentTile(ctx,'video',Icons.play_circle_rounded,t('فيديو','Video'),t('إرسال المقاطع','Send videos'),const Color(0xFFDB9D58)))
   ]),
   const SizedBox(height:10),
   Row(children:[
    Expanded(child:_selfAttachmentTile(ctx,'file',Icons.insert_drive_file_rounded,t('ملف','File'),t('مستندات وملفات','Documents'),const Color(0xFF67B9D4))),
    const SizedBox(width:10),Expanded(child:_selfAttachmentTile(ctx,'sticker',Icons.stars_rounded,t('ملصقات','Stickers'),t('ملصقات OURS','OURS stickers'),const Color(0xFFE58BB7)))
   ])
  ]))));
  if(choice==null)return;
  switch(choice){case 'image':await _pickImage();break;case 'video':await _pickVideo();break;case 'file':await _pickFile();break;case 'sticker':await _pickImage(sticker:true);break;}
 }
 Widget _selfAttachmentTile(BuildContext ctx,String value,IconData icon,String title,String subtitle,Color color)=>InkWell(onTap:()=>Navigator.pop(ctx,value),borderRadius:BorderRadius.circular(18),child:Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:color.withValues(alpha:.11),border:Border.all(color:color.withValues(alpha:.27)),borderRadius:BorderRadius.circular(18)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Container(width:44,height:44,decoration:BoxDecoration(color:color.withValues(alpha:.2),borderRadius:BorderRadius.circular(14)),child:Icon(icon,color:color,size:24)),const SizedBox(height:11),Text(title,style:TextStyle(color:skin.accent,fontWeight:FontWeight.w800)),const SizedBox(height:4),Text(subtitle,style:TextStyle(color:skin.accent.withValues(alpha:.65),fontSize:11))])));
 Future<String> _signedSelf(String path){
  final old=urls[path];if(old!=null)return old;
  final future=db.storage.from('ours-direct-media').createSignedUrl(path,900);urls[path]=future;
  future.then((_){Future<void>.delayed(const Duration(minutes:10),(){if(identical(urls[path],future)){urls.remove(path);if(mounted)setState((){});}});},onError:(_){if(identical(urls[path],future))urls.remove(path);});
  return future;
 }
 Future<File?> _cachedSelfMediaFile(String path)async{
  if(path.isEmpty||path=='[viewed]')return null;
  try{
   final direct=File(path);if(await direct.exists()&&await direct.length()>0)return direct;
   final root=await getApplicationSupportDirectory();
   final dir=Directory('${root.path}/ours_self_media_cache');
   await dir.create(recursive:true);
   final safe=path.split('/').last.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');
   final file=File('${dir.path}/${safe}');
   if(await file.exists()&&await file.length()>0)return file;
   final url=await _signedSelf(path),client=HttpClient();
   try{
    final request=await client.getUrl(Uri.parse(url));
    final response=await request.close();
    if(response.statusCode<200||response.statusCode>=300)return null;
    final sink=file.openWrite();await response.pipe(sink);await sink.flush();await sink.close();
   }finally{client.close(force:true);}
   if(await file.exists()&&await file.length()>0)return file;
  }catch(_){}
  return null;
 }
 Future<void> _openSelfImage(String path)async{
  try{
   final local=File(path);final isLocal=await local.exists();
   final url=isLocal?null:await _signedSelf(path);if(!mounted)return;
   final row=rows.firstWhere((r)=>(r['body']??'').toString()==path||(r['local_file_path']??'').toString()==path,orElse:()=>{});
   await showDialog<void>(context:context,barrierColor:Colors.black,builder:(ctx)=>Dialog.fullscreen(backgroundColor:const Color(0xFF08070D),child:SafeArea(child:Column(children:[
    Padding(padding:const EdgeInsets.fromLTRB(10,7,10,7),child:Row(children:[
     IconButton(onPressed:()=>Navigator.pop(ctx),icon:const Icon(Icons.close_rounded,color:Colors.white)),
     const Spacer(),
     IconButton(tooltip:t('حفظ الصورة','Save image'),onPressed:()async{try{final bytes=isLocal?await local.readAsBytes():await _downloadSelfImage(url!);await Gal.putImageBytes(bytes,name:'OURS_image_${DateTime.now().millisecondsSinceEpoch}');_notice(t('تم حفظ الصورة في معرض الجهاز','Image saved to device gallery'));}catch(_){_notice(t('تعذر حفظ الصورة','Could not save image'));}},icon:Icon(Icons.download_rounded,color:skin.accent)),
     IconButton(tooltip:t('تعديل الصورة','Edit image'),onPressed:()async{try{final bytes=isLocal?await local.readAsBytes():await _downloadSelfImage(url!);if(!ctx.mounted)return;Navigator.pop(ctx);await showDialog<void>(context:context,builder:(_)=>_ImageMarkupDialog(bytes:bytes,skin:skin,ar:ar));}catch(_){_notice(t('تعذر فتح أدوات التعديل','Could not open image editor'));}},icon:Icon(Icons.tune_rounded,color:skin.accent)),
    ])),
    Expanded(child:Center(child:InteractiveViewer(minScale:.5,maxScale:5,child:isLocal?Image.file(local,fit:BoxFit.contain):Image.network(url!,fit:BoxFit.contain)))),
    Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:skin.partner,border:Border(top:BorderSide(color:skin.accent.withValues(alpha:.18)))),child:SafeArea(top:false,child:Row(children:[
     Expanded(child:Text(t('صورة محفوظة في مراسلة نفسك','Saved message image'),style:TextStyle(color:skin.accent,fontSize:12,fontWeight:FontWeight.w700))),
    ]))),
   ]))));
  }catch(_){_notice(t('تعذر فتح الصورة','Could not open image'));}
 }
 Future<Uint8List> _downloadSelfImage(String url)async{
  final client=HttpClient();try{final request=await client.getUrl(Uri.parse(url));final response=await request.close();if(response.statusCode<200||response.statusCode>=300)throw Exception('download');final chunks=<int>[];await for(final chunk in response)chunks.addAll(chunk);return Uint8List.fromList(chunks);}finally{client.close();}
 }
 Future<void> _openSelfFile(String path)async{
  try{
   final local=File(path);
   final uri=await local.exists()?Uri.file(path):Uri.parse(await _signedSelf(path));
   if(!await launchUrl(uri,mode:LaunchMode.externalApplication))_notice(t('تعذر فتح الملف','Could not open file'));
  }catch(_){_notice(t('تعذر فتح الملف','Could not open file'));}
 }
 Future<void> _noteActions(Map<String,dynamic> row)async{
  final body=(row['body']??'').toString(),type=(row['message_type']??'text').toString();
  final choice=await showModalBottomSheet<String>(context:context,backgroundColor:const Color(0xFF211B31),showDragHandle:true,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
   ListTile(leading:Icon(Icons.copy_rounded,color:skin.accent),title:Text(t('نسخ','Copy'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'copy')),
   ListTile(leading:Icon(Icons.push_pin_rounded,color:skin.accent),title:Text(row['pinned']==true?t('إلغاء التثبيت','Unpin'):t('تثبيت','Pin'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'pin')),
   if(type=='text')ListTile(leading:Icon(Icons.edit_rounded,color:skin.accent),title:Text(t('تعديل','Edit'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'edit')),
   ListTile(leading:const Icon(Icons.delete_outline_rounded,color:Colors.redAccent),title:Text(t('حذف','Delete'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'delete'))
  ])));
  if(choice=='copy'){await Clipboard.setData(ClipboardData(text:body));_notice(t('تم النسخ','Copied'));return;}
  if(choice=='pin')await _togglePin(row);
  if(choice=='delete')await _delete(row);
  if(choice=='edit'){
   final controller=TextEditingController(text:body);
   final edited=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:skin.bg,title:Text(t('تعديل الرسالة','Edit message')),content:TextField(controller:controller,maxLines:5,autofocus:true),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(t('حفظ','Save')))]));
   controller.dispose();if(edited==null||edited.isEmpty)return;
   try{await db.from('ours_self_messages').update({'body':edited}).eq('id',row['id']);if(mounted)setState(()=>row['body']=edited);await _persistSelfCache();}
   catch(_){_notice(t('تعذر تعديل الرسالة','Could not edit message'));}
  }
 }
 Future<void> _togglePin(Map<String,dynamic> row)async{
  try{final value=!(row['pinned']==true);await db.from('ours_self_messages').update({'pinned':value}).eq('id',row['id']);if(mounted)setState(()=>row['pinned']=value);}
  catch(_){_notice(t('تعذر تحديث التثبيت','Could not update pin'));}
 }
 Future<void> _delete(Map<String,dynamic> row)async{
  try{
   await db.from('ours_self_messages').delete().eq('id',row['id']);
   final type=row['message_type']?.toString()??'text',path=row['body']?.toString()??'';
   if(['image','file','audio','sticker'].contains(type)){try{await db.storage.from('ours-direct-media').remove([path]);}catch(_){}}
   if(mounted)setState(()=>rows.removeWhere((r)=>r['id'].toString()==row['id'].toString()));
  }catch(_){_notice(t('تعذر حذف الرسالة','Could not delete message'));}
 }
 void _jumpSelfMessage(String id){
  final index=rows.indexWhere((r)=>r['id'].toString()==id);if(index<0||!scroll.hasClients)return;
  scroll.animateTo((index*150.0).clamp(0.0,scroll.position.maxScrollExtent),duration:const Duration(milliseconds:320),curve:Curves.easeOutCubic);
 }
 Future<void> _searchSelf()async{
  final controller=TextEditingController();
  final query=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:skin.bg,title:Text(t('البحث في رسائلك','Search saved messages')),content:TextField(controller:controller,autofocus:true,decoration:InputDecoration(hintText:t('اكتب كلمة للبحث','Search for a word'))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(t('بحث','Search')))]));
  controller.dispose();if(query==null||query.isEmpty)return;
  final found=rows.where((r)=>(r['body']??'').toString().toLowerCase().contains(query.toLowerCase())||(r['file_name']??'').toString().toLowerCase().contains(query.toLowerCase())).toList();
  if(!mounted)return;
  await showModalBottomSheet<void>(context:context,backgroundColor:skin.bg,isScrollControlled:true,builder:(ctx)=>SafeArea(child:SizedBox(height:MediaQuery.of(ctx).size.height*.6,child:ListView(children:found.map((r)=>ListTile(title:Text((r['file_name']??r['body']).toString(),maxLines:2,overflow:TextOverflow.ellipsis),subtitle:Text(_selfTime(r['created_at'])),onTap:(){Navigator.pop(ctx);_jumpSelfMessage(r['id'].toString());})).toList()))));
 }
 String _selfTime(dynamic value){final date=DateTime.tryParse(value?.toString()??'')?.toLocal();return date==null?'':_oursMessageTimestamp(date,ar);}
 String _selfDate(DateTime date){final today=DateUtils.dateOnly(DateTime.now()),day=DateUtils.dateOnly(date);if(day==today)return t('اليوم','Today');if(day==today.subtract(const Duration(days:1)))return t('أمس','Yesterday');return _oursDate(day,ar);}
 void _bottom()=>WidgetsBinding.instance.addPostFrameCallback((_){if(scroll.hasClients)scroll.animateTo(scroll.position.maxScrollExtent,duration:const Duration(milliseconds:220),curve:Curves.easeOut);});
 @override void dispose(){_selfOutboxTimer?.cancel();recordingTimer?.cancel();if(channel!=null)db.removeChannel(channel!);recorder?.dispose();input.dispose();scroll.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  return Scaffold(backgroundColor:skin.bg,appBar:AppBar(backgroundColor:Colors.transparent,flexibleSpace:Padding(padding:const EdgeInsets.fromLTRB(10,5,10,8),child:DecoratedBox(decoration:_oursGlassPanelDecoration(skin))),elevation:0,scrolledUnderElevation:0,toolbarHeight:66,centerTitle:false,titleSpacing:0,surfaceTintColor:Colors.transparent,leadingWidth:48,leading:Padding(padding:const EdgeInsetsDirectional.only(start:5),child:IconButton(tooltip:t('رجوع','Back'),onPressed:()=>Navigator.maybePop(context),padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:36,height:36),icon:Icon(Icons.arrow_back_ios_new_rounded,color:skin.accent,size:19))),title:Row(mainAxisSize:MainAxisSize.min,children:[Container(width:40,height:40,decoration:BoxDecoration(color:skin.partner,border:Border.all(color:skin.accent.withValues(alpha:.35)),shape:BoxShape.circle),child:Icon(Icons.bookmark_rounded,color:skin.accent,size:20)),const SizedBox(width:9),Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t('مراسلة نفسي','Saved messages'),style:TextStyle(color:skin.accent,fontSize:14,fontWeight:FontWeight.w800)),Text(t('مساحة لا يراها غيرك','Private to you'),style:TextStyle(color:skin.accent.withValues(alpha:.75),fontSize:10))])]),actions:[
   _oursHeaderCircleButton(icon:Icons.search,accent:skin.accent,onPressed:_searchSelf),
   _oursHeaderCircleButton(icon:Icons.palette_outlined,accent:skin.accent,onPressed:_chooseTheme),
   _oursHeaderCircleButton(icon:Icons.wallpaper_outlined,accent:skin.accent,onPressed:_chooseWallpaper)
  ]),
  body:Stack(children:[
   if(wallpaperPath==null)Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_ChatAtmospherePainter(skin)))),
   if(wallpaperPath!=null)Positioned.fill(child:IgnorePointer(child:ClipRect(child:Transform.translate(offset:Offset(wallpaperOffsetX,wallpaperOffsetY),child:Transform.rotate(angle:wallpaperRotation,child:Transform.scale(scale:wallpaperZoom,child:Opacity(opacity:(.55+wallpaperOpacity).clamp(.55,1.0),child:Image.file(File(wallpaperPath!),fit:BoxFit.cover,errorBuilder:(_,__,___)=>CustomPaint(painter:_ChatAtmospherePainter(skin)))))))))),
   if(wallpaperPath!=null)Positioned.fill(child:IgnorePointer(child:ColoredBox(color:skin.bg.withValues(alpha:wallpaperDim)))),
    Positioned.fill(child:IgnorePointer(child:_oursAtmosphereDepth(skin))),
   Column(children:[
    Expanded(child:loading?Center(child:CircularProgressIndicator(color:skin.accent)):rows.isEmpty
     ?Center(child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisSize:MainAxisSize.min,children:[
      Icon(Icons.bookmark_add_outlined,color:skin.accent,size:46),const SizedBox(height:12),
      Text(t('ابدأ أول رسالة لنفسك','Write your first note'),style:const TextStyle(color:Colors.white,fontSize:17,fontWeight:FontWeight.w700)),
      const SizedBox(height:6),Text(t('احفظ أفكارك ورسائلك وصورك وملفاتك هنا.','Keep your ideas, messages, photos and files here.'),style:TextStyle(color:skin.accent),textAlign:TextAlign.center)
     ])))
     :ListView.builder(controller:scroll,padding:const EdgeInsets.fromLTRB(14,14,14,18),itemCount:rows.length,itemBuilder:(c,i){
      final row=rows[i],type=(row['message_type']??'text').toString(),body=(row['body']??'').toString();
      final localPath=(row['local_file_path']??(File(body).existsSync()?body:null))?.toString()??'';
      final hasLocalMedia=localPath.isNotEmpty&&File(localPath).existsSync();
      final date=DateTime.tryParse(row['created_at']?.toString()??'')?.toLocal();
      final previous=i>0?DateTime.tryParse(rows[i-1]['created_at']?.toString()??'')?.toLocal():null;
      final showDate=date!=null&&(previous==null||DateUtils.dateOnly(date)!=DateUtils.dateOnly(previous));
      final showTimeGap=date!=null&&previous!=null&&!showDate&&date.difference(previous).abs()>const Duration(minutes:5);

      return Column(children:[
       if(showDate)Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:5),decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(14)),child:Text(_selfDate(date),style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w700)))),
       if(showTimeGap)_oursTimeGapPill(_selfTime(row['created_at']),skin,vertical:8),
       Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Column(
         mainAxisSize: MainAxisSize.min,
         crossAxisAlignment: CrossAxisAlignment.end,
         children: [
          Stack(
           clipBehavior: Clip.none,
           children: [
            GestureDetector(
             onLongPress: () => _noteActions(row),

             child: _OursUnifiedMessageSurface(
              skin: skin,
              isMine: true,
              isVisual: type == 'image' || type == 'sticker' || (type == 'file' && (row['mime_type'] ?? '').toString().startsWith('video/')),
              child: IntrinsicWidth(
               child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                 if (type == 'image' || type == 'sticker')
                  hasLocalMedia
                   ? GestureDetector(
                      onTap:()=>_openSelfImage(localPath),
                      child:type=='sticker'
                       ? Image.file(File(localPath),width:108,height:108,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent,size:38))
                       : ClipRRect(borderRadius:BorderRadius.circular(18),child:ConstrainedBox(
                          constraints:const BoxConstraints(maxWidth:178,maxHeight:220),
                          child:Image.file(File(localPath),fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent,size:38)),
                         )),
                     )
                   : FutureBuilder<String>(
                      future:_signedSelf(body),
                      builder:(c,s)=>s.hasData
                       ? GestureDetector(
                          onTap:()=>_openSelfImage(body),
                          child:type=='sticker'
                           ? Image.network(s.data!,width:108,height:108,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent,size:38))
                           : ClipRRect(borderRadius:BorderRadius.circular(18),child:ConstrainedBox(
                              constraints:const BoxConstraints(maxWidth:178,maxHeight:220),
                              child:Image.network(s.data!,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent,size:38)),
                             )),
                         )
                       : SizedBox(width:160,height:110,child:Center(child:CircularProgressIndicator(color:skin.accent))),
                     )
                 else if (type == 'file' && (row['mime_type'] ?? '').toString().startsWith('video/'))
                  hasLocalMedia
                   ? GestureDetector(
                      onTap:()=>_playSelfVideo(localPath),
                      child:ClipRRect(borderRadius:BorderRadius.circular(18),child:ConstrainedBox(
                       constraints:const BoxConstraints(maxWidth:178,maxHeight:220),
                       child:_LibraryVideoPreview(url:'',file:File(localPath),accent:skin.accent),
                      )),
                     )
                   : FutureBuilder<String>(
                      future:_signedSelf(body),
                      builder:(c,s)=>s.hasError
                       ? InkWell(onTap:()=>_playSelfVideo(body),child:Container(width:180,height:102,decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(16)),child:Center(child:Text(t('تعذر تحميل المعاينة · اضغط للتشغيل','Preview unavailable · tap to play'),textAlign:TextAlign.center,style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w700)))))
                       : s.hasData
                        ? GestureDetector(onTap:()=>_playSelfVideo(body),child:ClipRRect(borderRadius:BorderRadius.circular(18),child:ConstrainedBox(
                           constraints:const BoxConstraints(maxWidth:178,maxHeight:220),
                           child:_LibraryVideoPreview(url:s.data!,accent:skin.accent,maxWidth:178,maxHeight:220),
                          )))
                        : SizedBox(width:160,height:96,child:Center(child:CircularProgressIndicator(color:skin.accent))),
                     )
                 else if (type == 'file')
                  InkWell(
                   onTap:()=>_openSelfFile(hasLocalMedia?localPath:body),
                   child:Row(mainAxisSize:MainAxisSize.min,children:[
                    Icon(Icons.insert_drive_file_outlined,color:skin.accent,size:30),
                    const SizedBox(width:8),
                    Flexible(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                     Text((row['file_name']??body.split('/').last).toString(),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white)),
                     Text('${((row['file_size'] as num?)?.toInt()??0)/1024>1024?(((row['file_size'] as num?)?.toInt()??0)/1048576).toStringAsFixed(1)+' MB':(((row['file_size'] as num?)?.toInt()??0)/1024).toStringAsFixed(0)+' KB'} · ${(row['mime_type']??'').toString()}',style:TextStyle(color:skin.accent,fontSize:10)),
                    ])),
                   ]),
                  )
                 else if (type == 'audio')
                  _DirectAudioBubble(path:hasLocalMedia?localPath:body,skin:skin,signed:_signedSelf,cache:_cachedSelfMediaFile,ar:ar)
                 else
                  Text(body, textAlign: TextAlign.start, textDirection: _oursMessageTextDirection(body, Directionality.of(c)), style: const TextStyle(color: Colors.white, fontSize: 16.5, height: 1.32)),
                 if (row['pinned'] == true)
                  Padding(padding: const EdgeInsets.only(top: 4), child: Icon(Icons.push_pin_rounded, color: skin.accent, size: 12)),
                ],
               ),
              ),
             ),
            ),
            if (row['local_pending'] == true)
             PositionedDirectional(start: -16, top: 0, bottom: 0, child: Center(child: SizedBox(width: 11, height: 11, child: CircularProgressIndicator(strokeWidth: 1.6, color: skin.accent)))),
           ],
          ),
         ],
        ),
       )
      ]);
     })),
     OursMusicMiniBar(compact:true,backgroundColor:skin.partner.withValues(alpha:.96),accentColor:skin.accent,secondaryColor:skin.accent.withValues(alpha:.78)),
    SafeArea(
     top: false,
     child: Container(
      margin: const EdgeInsets.fromLTRB(10, 5, 10, 8),
      padding: const EdgeInsets.fromLTRB(9, 10, 9, 9),
      decoration: _oursGlassPanelDecoration(skin),
      child: recording
       ? Row(children: [
        IconButton(
         constraints: const BoxConstraints.tightFor(width: 42, height: 42),
         padding: EdgeInsets.zero,
         onPressed: sending ? null : () => _stopRecording(send: false),
         tooltip: t('إلغاء التسجيل', 'Cancel recording'),
         icon: Icon(Icons.close_rounded, color: skin.accent.withValues(alpha: .82), size: 21),
        ),
        Expanded(
         child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
           gradient: LinearGradient(begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd, colors: [skin.partner.withValues(alpha: .92), skin.partner.withValues(alpha: .58)]),
           borderRadius: BorderRadius.circular(20),
           border: Border.all(color: skin.accent.withValues(alpha: .22)),
          ),
          child: Row(children: [
           Icon(Icons.graphic_eq_rounded, color: skin.accent, size: 22),
           const SizedBox(width: 10),
           Expanded(child: Text(t('تسجيل صوتي', 'Recording audio'), style: TextStyle(color: skin.accent, fontSize: 12, fontWeight: FontWeight.w700))),
           Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(color: skin.bg.withValues(alpha: .48), borderRadius: BorderRadius.circular(12), border: Border.all(color: skin.accent.withValues(alpha: .16))),
            child: Text('${recordingElapsed.inMinutes.toString().padLeft(2, '0')}:${(recordingElapsed.inSeconds % 60).toString().padLeft(2, '0')}', style: TextStyle(color: skin.accent, fontSize: 15, fontWeight: FontWeight.w800, fontFeatures: const [FontFeature.tabularFigures()])),
           ),
          ]),
         ),
        ),
        IconButton(
         constraints: const BoxConstraints.tightFor(width: 42, height: 42),
         padding: EdgeInsets.zero,
         onPressed: sending ? null : () => _stopRecording(),
         tooltip: t('إيقاف وإرسال التسجيل', 'Stop and send recording'),
         icon: Icon(Icons.send_rounded, color: skin.accent),
        ),
       ])
       : Column(
        mainAxisSize: MainAxisSize.min,
        children: [
         if (uploading)
          Padding(
           padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
           child: LinearProgressIndicator(color: skin.accent, minHeight: 2),
          ),
         Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
           IconButton(
            constraints: const BoxConstraints.tightFor(width: 42, height: 42),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.standard,
            onPressed: uploading || sending ? null : _showAttachments,
            tooltip: t('إرفاق صورة أو ملف أو ملصق', 'Attach photo, file or sticker'),
            icon: uploading ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: skin.accent)) : Icon(Icons.add_circle_outline_rounded, color: skin.accent, size: 22),
           ),
           Expanded(
            child: TextField(
             controller: input,
             minLines: 1,
             maxLines: 5,
             textInputAction: TextInputAction.send,
             textDirection: Directionality.of(context),
             style: const TextStyle(fontSize: 14, height: 1.25),
             textAlignVertical: TextAlignVertical.center,
             onSubmitted: (_) => _send(),
             decoration: InputDecoration(
              isDense: true,
              hintText: t('اكتب لنفسك…', 'Write a note…'),
              hintStyle: const TextStyle(fontSize: 13, height: 1.25),
              filled: true,
              fillColor: skin.partner.withValues(alpha: .94),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(21), borderSide: BorderSide(color: skin.accent.withValues(alpha: .10), width: .7)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(21), borderSide: BorderSide(color: skin.accent.withValues(alpha: .10), width: .7)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(21), borderSide: BorderSide(color: skin.accent.withValues(alpha: .48), width: 1.1)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
             ),
            ),
           ),
           IconButton(
            constraints: const BoxConstraints.tightFor(width: 42, height: 42),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.standard,
            onPressed: uploading || sending ? null : _startRecording,
            tooltip: t('تسجيل صوتي', 'Record audio'),
            icon: Icon(Icons.mic_none_rounded, color: skin.accent, size: 22),
           ),
           IconButton.filled(
            constraints: const BoxConstraints.tightFor(width: 42, height: 42),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.standard,
            onPressed: sending || uploading ? null : _send,
            style: IconButton.styleFrom(backgroundColor: skin.accent, foregroundColor: skin.bg),
            icon: sending ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_rounded, size: 20),
           ),
          ],
         ),
        ],
       ),
     ),
    ),
   ])
  ]));
 }
}

Future<ui.Image> _decodeUiImage(Uint8List bytes){final completer=Completer<ui.Image>();ui.decodeImageFromList(bytes,completer.complete);return completer.future;}
class _StickerMakerDialog extends StatefulWidget{
 final Uint8List bytes;final String sourceName;final _ChatSkin skin;final bool ar;
 final Future<Uint8List> Function(Uint8List,String)? onAutoCutout;
 const _StickerMakerDialog({required this.bytes,required this.skin,required this.ar,this.sourceName='sticker-source.png',this.onAutoCutout});
 @override State<_StickerMakerDialog> createState()=>_StickerMakerDialogState();
}
class _StickerMakerDialogState extends State<_StickerMakerDialog>{
 late Uint8List workingBytes;
 bool aiProcessing=false;
 final List<Offset> points=[];
 final List<List<Offset>> doodles=[];
 final List<Color> doodleStrokeColors=[];
 List<Offset> activeDoodle=[];
 String mode='lasso',shape='circle',overlayText='',overlayEmoji='',textFontFamily='System';
 Color outlineColor=Colors.white,doodleColor=const Color(0xFFFFD66B),textColor=Colors.white;
 static const stickerFonts=['System','Cairo','Tajawal','Amiri','Noto Sans Arabic','Almarai','Changa','Lemonada','Roboto','Lobster','Playfair Display','Pacifico','Oswald','Merriweather'];
 double textScale=1.0;
 bool textBold=true;
 static const symbolSet=['✦','✧','★','☆','♡','♥','❥','❖','✿','❀','☾','☼','⚡','✓','✪','♛','♕','∞','☁','☻','!','?','♫','➳','واو ✦','تمام ✓','شكراً ♡','رائع ★','أحبها ♥','ممتاز ✧','يا سلام ❖','حلوة ✿','تم ✓','أبدعت ✦','WOW ★','NICE ✧','LOVE ♡','THANKS ❀','GREAT ❖'];
 double outline=5,shadow=5,brush=4;
 bool exporting=false,showOutline=true,showShadow=true;
 late Future<ui.Image> decoded;
 String t(String a,String e)=>widget.ar?a:e;
 static const palette=[Colors.white,Color(0xFFFFD66B),Color(0xFFFF5C8A),Color(0xFF7CFFF1),Color(0xFF8B72FF),Color(0xFF7FE08D),Color(0xFFFF9F43),Color(0xFF54A0FF),Color(0xFFFF6B81),Color(0xFF5F27CD),Color(0xFF01A3A4),Color(0xFFF368E0),Color(0xFF222F3E),Color(0xFF8395A7),Color(0xFFC8D6E5),Color(0xFF10AC84),Color(0xFFEE5253),Color(0xFF2E86DE),Color(0xFF341F97),Color(0xFFFFC312),Color(0xFF12CBC4),Color(0xFFED4C67),Color(0xFF9980FA),Color(0xFFBADC58)];
 @override void initState(){super.initState();workingBytes=Uint8List.fromList(widget.bytes);decoded=_decodeUiImage(workingBytes);}
 Future<void> _runAiCutout()async{
  final action=widget.onAutoCutout;
  if(action==null||aiProcessing)return;
  setState(()=>aiProcessing=true);
  try{
   final cutout=await action(workingBytes,widget.sourceName);
   if(!mounted)return;
   if(cutout.isEmpty)throw Exception('Empty AI cutout');
   setState((){
    workingBytes=cutout;
    decoded=_decodeUiImage(cutout);
    points.clear();
    mode='lasso';
   });
   ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تم عزل العنصر بنجاح، ويمكنك الآن تنقيح القص.','Subject isolated. You can now refine the cutout.'))));
  }catch(e){
   if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تعذر القص الذكي: $e','AI cutout failed: $e'))));
  }finally{if(mounted)setState(()=>aiProcessing=false);}
 }
 Path _selectionPath(double w,double h){
  if(mode=='shape'){
   final rect=Rect.fromLTWH(0,0,w,h).deflate(math.min(w,h)*.06);
   if(shape=='circle')return Path()..addOval(rect);
   if(shape=='square')return Path()..addRect(rect);
   if(shape=='heart'){
    final p=Path();final x=rect.left,y=rect.top,rw=rect.width,rh=rect.height;
    p.moveTo(x+rw*.5,y+rh*.92);p.cubicTo(x+rw*.35,y+rh*.78,x,y+rh*.52,x,y+rh*.29);p.cubicTo(x,y+rh*.02,x+rw*.34,y-rh*.02,x+rw*.5,y+rh*.23);p.cubicTo(x+rw*.66,y-rh*.02,x+rw,y+rh*.02,x+rw,y+rh*.29);p.cubicTo(x+rw,y+rh*.52,x+rw*.65,y+rh*.78,x+rw*.5,y+rh*.92);p.close();return p;
   }
   final p=Path();final cx=rect.center.dx,cy=rect.center.dy,outer=math.min(rect.width,rect.height)*.49,inner=outer*.43;
   for(int i=0;i<10;i++){final a=-math.pi/2+i*math.pi/5,r=i.isEven?outer:inner,pt=Offset(cx+math.cos(a)*r,cy+math.sin(a)*r);if(i==0)p.moveTo(pt.dx,pt.dy);else p.lineTo(pt.dx,pt.dy);}p.close();return p;
  }
  if(points.length<3)return Path()..addRect(Rect.fromLTWH(0,0,w,h));
  final p=Path()..moveTo(points.first.dx*w,points.first.dy*h);
  for(final v in points.skip(1)){p.lineTo(v.dx*w,v.dy*h);}p.close();return p;
 }
 Offset _normalized(Offset p,double w,double h)=>Offset((p.dx/w).clamp(0,1),(p.dy/h).clamp(0,1));
 Future<void> _create()async{
  if(exporting)return;
  if(mode=='lasso'&&points.length<3){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('ارسم تحديدًا حول العنصر أولًا','Trace around the subject first'))));return;}
  setState(()=>exporting=true);
  try{
   final source=await decoded;final sw=source.width.toDouble(),sh=source.height.toDouble();
   final path=_selectionPath(sw,sh);
   final bounds=path.getBounds().inflate(math.max(8.0,math.min(sw,sh)*.025)).intersect(Rect.fromLTWH(0,0,sw,sh));
   if(bounds.isEmpty)throw Exception('Empty selection');
   const target=512;final scale=math.min(target/bounds.width,target/bounds.height);
   final outW=math.max(1,(bounds.width*scale).round()),outH=math.max(1,(bounds.height*scale).round());
   final recorder=ui.PictureRecorder();final canvas=Canvas(recorder);
   canvas.scale(scale);canvas.translate(-bounds.left,-bounds.top);
   final paintPath=Path()..addPath(path,Offset.zero);
   if(showShadow&&shadow>0)canvas.drawShadow(paintPath,Colors.black.withValues(alpha:.45),shadow,true);
   canvas.save();canvas.clipPath(paintPath,doAntiAlias:true);
   canvas.drawImage(source,Offset.zero,Paint()..filterQuality=FilterQuality.high..isAntiAlias=true);
   canvas.restore();
   if(showOutline&&outline>0){canvas.drawPath(paintPath,Paint()..color=outlineColor..style=PaintingStyle.stroke..strokeWidth=outline*2..strokeJoin=StrokeJoin.round..isAntiAlias=true);}
   for(var i=0;i<doodles.length;i++){final stroke=doodles[i];if(stroke.length<2)continue;final p=Path()..moveTo(stroke.first.dx*sw,stroke.first.dy*sh);for(final v in stroke.skip(1)){p.lineTo(v.dx*sw,v.dy*sh);}canvas.drawPath(p,Paint()..color=(i<doodleStrokeColors.length?doodleStrokeColors[i]:doodleColor)..strokeWidth=brush*2..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round..style=PaintingStyle.stroke..isAntiAlias=true);}
   if(overlayText.trim().isNotEmpty){final tp=TextPainter(text:TextSpan(text:overlayText,style:(textFontFamily=='System'?const TextStyle():GoogleFonts.getFont(textFontFamily)).copyWith(color:textColor,fontSize:math.max(18,sw*.055)*textScale,fontWeight:textBold?FontWeight.w900:FontWeight.w500,shadows:[Shadow(color:Colors.black.withValues(alpha:.8),blurRadius:5,offset:const Offset(1,2))])),textDirection:widget.ar?ui.TextDirection.rtl:ui.TextDirection.ltr,textAlign:TextAlign.center,maxLines:3);tp.layout(maxWidth:bounds.width*.9);tp.paint(canvas,Offset(bounds.center.dx-tp.width/2,bounds.bottom-tp.height-bounds.height*.08));}
   if(overlayEmoji.isNotEmpty){final tp=TextPainter(text:TextSpan(text:overlayEmoji,style:TextStyle(color:doodleColor,fontSize:math.min(bounds.width,bounds.height)*.24,fontWeight:FontWeight.w900)),textDirection:ui.TextDirection.ltr);tp.layout();tp.paint(canvas,Offset(bounds.center.dx-tp.width/2,bounds.top+bounds.height*.08));}
   final rendered=await recorder.endRecording().toImage(outW,outH);
   final data=await rendered.toByteData(format:ui.ImageByteFormat.png);rendered.dispose();source.dispose();
   if(data==null)throw Exception('Sticker export failed');
   if(mounted)Navigator.pop(context,data.buffer.asUint8List());
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تعذر إنشاء الملصق','Could not create sticker'))));}
  finally{if(mounted)setState(()=>exporting=false);}
 }
 Widget _tool(String value,String ar,String en,IconData icon)=>ChoiceChip(label:Text(t(ar,en)),avatar:Icon(icon,size:15),selected:mode==value,onSelected:(_)=>setState(()=>mode=value),selectedColor:widget.skin.accent,backgroundColor:widget.skin.partner,labelStyle:const TextStyle(color:Colors.white,fontSize:10));
 @override
 Widget build(BuildContext context) {
  return Dialog.fullscreen(
   backgroundColor:const Color(0xFF090811),
   child:SafeArea(
    child:Column(
     children:[
      Padding(
       padding:const EdgeInsets.fromLTRB(14,8,8,8),
       child:Row(children:[
        Icon(Icons.auto_awesome_rounded,color:widget.skin.accent),
        const SizedBox(width:9),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         Text(t('استوديو إنشاء الملصقات','Sticker creation studio'),style:TextStyle(color:widget.skin.accent,fontSize:16,fontWeight:FontWeight.w900)),
         Text(t('قصّ، زيّن، ثم صدّر ملصقًا شفافًا','Cut, decorate, and export a transparent sticker'),style:TextStyle(color:Colors.white.withValues(alpha:.62),fontSize:10)),
        ])),
        IconButton(onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close_rounded,color:Colors.white)),
       ]),
      ),
      SingleChildScrollView(
       scrollDirection:Axis.horizontal,
       padding:const EdgeInsets.symmetric(horizontal:10),
       child:Row(children:[
        if(widget.onAutoCutout!=null)Padding(padding:const EdgeInsets.only(right:6),child:ActionChip(avatar:aiProcessing?const SizedBox(width:14,height:14,child:CircularProgressIndicator(strokeWidth:2)):Icon(Icons.auto_awesome_rounded,color:widget.skin.bg,size:16),label:Text(t('قص ذكي','AI cutout')),backgroundColor:widget.skin.accent,onPressed:aiProcessing?null:_runAiCutout)),
        _tool('lasso','حر','Freehand',Icons.gesture_rounded),
        const SizedBox(width:6),
        _tool('shape','أشكال','Shapes',Icons.category_outlined),
        const SizedBox(width:6),
        _tool('brush','رسم','Doodle',Icons.brush_rounded),
       ]),
      ),
      Expanded(
       child:Center(
        child:FutureBuilder<ui.Image>(
         future:decoded,
         builder:(ctx,s){
          if(!s.hasData)return CircularProgressIndicator(color:widget.skin.accent);
          final img=s.data!;
          final ratio=img.width/img.height;
          return LayoutBuilder(builder:(ctx,c){
           final width=math.min<double>(c.maxWidth,c.maxHeight*ratio);
           final height=width/ratio;
           return Container(
            width:width,
            height:height,
            decoration:BoxDecoration(color:const Color(0xFF20202B),borderRadius:BorderRadius.circular(18),border:Border.all(color:widget.skin.accent.withValues(alpha:.22))),
            child:ClipRRect(
             borderRadius:BorderRadius.circular(18),
             child:Stack(
              fit:StackFit.expand,
              children:[
               Image.memory(workingBytes,fit:BoxFit.contain),
               if(overlayText.isNotEmpty)Positioned(left:12,right:12,bottom:16,child:IgnorePointer(child:Text(overlayText,textAlign:TextAlign.center,maxLines:3,style:(textFontFamily=='System'?const TextStyle():GoogleFonts.getFont(textFontFamily)).copyWith(color:textColor,fontSize:math.max(18,width*.055)*textScale,fontWeight:textBold?FontWeight.w900:FontWeight.w500,shadows:const [Shadow(color:Colors.black,blurRadius:5)])))),
               if(overlayEmoji.isNotEmpty)Positioned(top:12,left:0,right:0,child:IgnorePointer(child:Text(overlayEmoji,textAlign:TextAlign.center,style:TextStyle(color:doodleColor,fontSize:math.min(width,height)*.18,fontWeight:FontWeight.w900)))),
               if(mode=='lasso'&&points.length>1)CustomPaint(painter:_StickerTracePainter(points)),
               if(mode=='shape')CustomPaint(painter:_StickerShapePainter(shape,widget.skin.accent)),
               if(mode=='brush')CustomPaint(painter:_StickerDoodlePainter(doodles,activeDoodle,doodleStrokeColors,doodleColor,brush)),
               GestureDetector(
                behavior:HitTestBehavior.opaque,
                onPanStart:(e)=>setState(()=>mode=='lasso'?points.add(_normalized(e.localPosition,width,height)):mode=='brush'?activeDoodle=[_normalized(e.localPosition,width,height)]:null),
                onPanUpdate:(e)=>setState(()=>mode=='lasso'?points.add(_normalized(e.localPosition,width,height)):mode=='brush'?activeDoodle.add(_normalized(e.localPosition,width,height)):null),
                onPanEnd:(_){
                 if(mode=='brush'&&activeDoodle.length>1){
                  setState((){
                   doodles.add(List<Offset>.from(activeDoodle));
                   doodleStrokeColors.add(doodleColor);
                   activeDoodle=[];
                  });
                 }
                },
               ),
              ],
             ),
            ),
           );
          });
         },
        ),
       ),
      ),
      Container(
       width:double.infinity,
       padding:const EdgeInsets.fromLTRB(12,8,12,12),
       decoration:BoxDecoration(color:widget.skin.partner,border:Border(top:BorderSide(color:widget.skin.accent.withValues(alpha:.2)))),
       child:Column(
        mainAxisSize:MainAxisSize.min,
        children:[
         if(mode=='shape')Row(
          mainAxisAlignment:MainAxisAlignment.spaceEvenly,
          children:[
           for(final entry in const [('circle',Icons.circle_outlined),('heart',Icons.favorite_border),('star',Icons.star_border),('square',Icons.crop_square)])
            IconButton(onPressed:()=>setState(()=>shape=entry.$1),tooltip:entry.$1,icon:Icon(entry.$2,color:shape==entry.$1?widget.skin.accent:Colors.white54)),
          ],
         ),
         if(mode=='lasso')Row(children:[
          Expanded(child:Text(t('ارسم بإصبعك حول العنصر. ما خارج المسار يصبح شفافًا.','Trace around the subject. Everything outside the path becomes transparent.'),style:TextStyle(color:Colors.white.withValues(alpha:.68),fontSize:10))),
          IconButton(onPressed:()=>setState(points.clear),tooltip:t('مسح التحديد','Clear selection'),icon:Icon(Icons.refresh_rounded,color:widget.skin.accent)),
          IconButton(onPressed:()=>setState(()=>points.isNotEmpty?points.removeLast():null),tooltip:t('تراجع','Undo'),icon:Icon(Icons.undo_rounded,color:widget.skin.accent)),
         ]),
         if(mode=='brush')Column(children:[
          Align(alignment:AlignmentDirectional.centerStart,child:Text(t('لون الرسم','Drawing color'),style:TextStyle(color:Colors.white70,fontSize:10))),
          SizedBox(height:38,child:ListView(scrollDirection:Axis.horizontal,children:[for(final color in palette)GestureDetector(onTap:()=>setState(()=>doodleColor=color),child:Container(width:26,height:26,margin:const EdgeInsetsDirectional.only(end:8,top:4),decoration:BoxDecoration(color:color,shape:BoxShape.circle,border:Border.all(color:doodleColor==color?widget.skin.accent:Colors.white38,width:doodleColor==color?3:1))))])),
          Row(children:[Expanded(child:Text(t('ارسم خطوطًا وزخارف فوق الملصق','Draw freehand decorations'),style:TextStyle(color:Colors.white70,fontSize:10))),
          IconButton(onPressed:()=>setState((){doodles.clear();doodleStrokeColors.clear();}),icon:Icon(Icons.delete_outline,color:widget.skin.accent)),
          ]),
         ]),
         Row(children:[
          Text(t('الإطار','Outline'),style:const TextStyle(color:Colors.white70,fontSize:10)),
          Switch(value:showOutline,onChanged:(v)=>setState(()=>showOutline=v),activeColor:widget.skin.accent),
          Expanded(child:Slider(value:outline,min:1,max:14,onChanged:(v)=>setState(()=>outline=v),activeColor:widget.skin.accent)),
          SizedBox(width:104,height:30,child:ListView(scrollDirection:Axis.horizontal,children:[for(final color in palette)GestureDetector(onTap:()=>setState(()=>outlineColor=color),child:Container(width:19,height:19,margin:const EdgeInsets.symmetric(horizontal:3,vertical:5),decoration:BoxDecoration(color:color,shape:BoxShape.circle,border:Border.all(color:outlineColor==color?widget.skin.accent:Colors.white54,width:outlineColor==color?3:1))))])),
         ]),
         Row(children:[
          Text(t('الظل','Shadow'),style:const TextStyle(color:Colors.white70,fontSize:10)),
          Switch(value:showShadow,onChanged:(v)=>setState(()=>showShadow=v),activeColor:widget.skin.accent),
          Expanded(child:Slider(value:shadow,min:0,max:16,onChanged:(v)=>setState(()=>shadow=v),activeColor:widget.skin.accent)),
          IconButton(
           tooltip:t('إضافة نص','Add text'),
           onPressed:()async{
            final ctrl=TextEditingController(text:overlayText);
            var pickedColor=textColor;var pickedScale=textScale;var pickedBold=textBold;var pickedFont=textFontFamily;
            final result=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(
             backgroundColor:widget.skin.bg,
             title:Text(t('تنسيق النص','Text styling'),style:TextStyle(color:widget.skin.accent)),
             content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
              TextField(controller:ctrl,maxLength:80,maxLines:2,style:const TextStyle(color:Colors.white),decoration:InputDecoration(hintText:t('اكتب النص الذي سيظهر على الملصق','Type text to place on your sticker'),hintStyle:const TextStyle(color:Colors.white38))),
              const SizedBox(height:10),
              DropdownButtonFormField<String>(value:pickedFont,dropdownColor:widget.skin.partner,decoration:InputDecoration(labelText:t('نوع الخط','Font family'),labelStyle:TextStyle(color:widget.skin.accent),enabledBorder:OutlineInputBorder(borderSide:BorderSide(color:widget.skin.accent.withValues(alpha:.35)),borderRadius:BorderRadius.circular(12))),items:[for(final font in stickerFonts)DropdownMenuItem(value:font,child:Text(font=='System'?t('الافتراضي','System'):font,style:TextStyle(color:Colors.white,fontFamily:font=='System'?null:font)))],onChanged:(value){if(value!=null)refresh(()=>pickedFont=value);}),
              const SizedBox(height:10),
              Wrap(spacing:7,runSpacing:7,children:[for(final color in palette)GestureDetector(onTap:()=>refresh(()=>pickedColor=color),child:Container(width:25,height:25,decoration:BoxDecoration(color:color,shape:BoxShape.circle,border:Border.all(color:pickedColor==color?widget.skin.accent:Colors.white30,width:pickedColor==color?3:1))))]),
              Row(children:[Text(t('الحجم','Size'),style:const TextStyle(color:Colors.white70)),Expanded(child:Slider(value:pickedScale,min:.65,max:2.2,onChanged:(v)=>refresh(()=>pickedScale=v),activeColor:widget.skin.accent))]),
              SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(t('خط عريض','Bold type'),style:const TextStyle(color:Colors.white)),value:pickedBold,onChanged:(v)=>refresh(()=>pickedBold=v),activeColor:widget.skin.accent),
             ])),
             actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('تطبيق','Apply')))],
            )));
            if(result==true&&mounted)setState((){overlayText=ctrl.text.trim();textColor=pickedColor;textScale=pickedScale;textBold=pickedBold;textFontFamily=pickedFont;});
            ctrl.dispose();
           },
           icon:Icon(Icons.text_fields_rounded,color:widget.skin.accent),
          ),
          IconButton(
           tooltip:t('إضافة رمز','Add symbol'),
           onPressed:()async{
            final picked=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
             backgroundColor:widget.skin.bg,
             title:Text(t('رموز وزخارف','Symbols & ornaments'),style:TextStyle(color:widget.skin.accent)),
             content:SizedBox(width:320,child:SingleChildScrollView(child:Wrap(spacing:9,runSpacing:9,children:[for(final symbol in symbolSet)InkWell(onTap:()=>Navigator.pop(ctx,symbol),child:Container(height:44,padding:const EdgeInsets.symmetric(horizontal:9),alignment:Alignment.center,decoration:BoxDecoration(color:widget.skin.partner,borderRadius:BorderRadius.circular(12),border:Border.all(color:widget.skin.accent.withValues(alpha:.18))),child:Text(symbol,style:TextStyle(color:widget.skin.accent,fontSize:symbol.length>3?13:25,fontWeight:FontWeight.w900))))]))),
            ));
            if(picked!=null)setState(()=>overlayEmoji=picked);
           },
           icon:Icon(Icons.auto_awesome_mosaic_outlined,color:widget.skin.accent),
          ),
         ]),
         Row(children:[
          Expanded(child:OutlinedButton(onPressed:()=>Navigator.pop(context),child:Text(t('إلغاء','Cancel')))),
          const SizedBox(width:10),
          Expanded(child:FilledButton.icon(
           onPressed:exporting?null:_create,
           icon:exporting?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.auto_awesome_rounded),
           label:Text(t('إنشاء الملصق','Create sticker')),
           style:FilledButton.styleFrom(backgroundColor:widget.skin.accent,foregroundColor:widget.skin.bg),
          )),
         ]),
        ],
       ),
      ),
     ],
    ),
   ),
  );
 }

}

class _StickerTracePainter extends CustomPainter {
 final List<Offset> points;
 const _StickerTracePainter(this.points);
 @override
 void paint(Canvas canvas, Size size) {
  if(points.length<2)return;
  final path=Path()..moveTo(points.first.dx*size.width,points.first.dy*size.height);
  for(final point in points.skip(1)) {
   path.lineTo(point.dx*size.width,point.dy*size.height);
  }
  final paint=Paint()
   ..color=const Color(0xFF8BE7E1)
   ..strokeWidth=2.5
   ..strokeCap=StrokeCap.round
   ..style=PaintingStyle.stroke;
  canvas.drawPath(path,paint);
 }
 @override
 bool shouldRepaint(covariant _StickerTracePainter old)=>old.points!=points;
}

class _StickerShapePainter extends CustomPainter {
 final String shape;
 final Color color;
 const _StickerShapePainter(this.shape,this.color);
 @override
 void paint(Canvas canvas,Size size) {
  final rect=Rect.fromLTWH(size.width*.06,size.height*.06,size.width*.88,size.height*.88);
  final paint=Paint()
   ..color=color
   ..style=PaintingStyle.stroke
   ..strokeWidth=2.5;
  if(shape=='circle') {
   canvas.drawOval(rect,paint);
  } else if(shape=='square') {
   canvas.drawRect(rect,paint);
  } else if(shape=='heart') {
   final p=Path()
    ..moveTo(rect.center.dx,rect.bottom)
    ..cubicTo(rect.left,rect.height*.58,rect.left,rect.top,rect.center.dx,rect.top+rect.height*.28)
    ..cubicTo(rect.right,rect.top,rect.right,rect.height*.58,rect.center.dx,rect.bottom)
    ..close();
   canvas.drawPath(p,paint);
  } else {
   final p=Path();
   final outer=math.min(rect.width,rect.height)*.5;
   final inner=outer*.43;
   for(var i=0;i<10;i++) {
    final angle=-math.pi/2+i*math.pi/5;
    final radius=i.isEven?outer:inner;
    final point=Offset(rect.center.dx+math.cos(angle)*radius,rect.center.dy+math.sin(angle)*radius);
    if(i==0)p.moveTo(point.dx,point.dy);else p.lineTo(point.dx,point.dy);
   }
   p.close();
   canvas.drawPath(p,paint);
  }
 }
 @override
 bool shouldRepaint(covariant _StickerShapePainter old)=>old.shape!=shape||old.color!=color;
}

class _StickerDoodlePainter extends CustomPainter {
 final List<List<Offset>> strokes;
 final List<Offset> active;
 final List<Color> colors;
 final Color activeColor;
 final double width;
 const _StickerDoodlePainter(this.strokes,this.active,this.colors,this.activeColor,this.width);
 @override
 void paint(Canvas canvas,Size size) {
  for(var i=0;i<strokes.length+1;i++) {
   final stroke=i<strokes.length?strokes[i]:active;
   if(stroke.length<2)continue;
   final path=Path()..moveTo(stroke.first.dx*size.width,stroke.first.dy*size.height);
   for(final point in stroke.skip(1)) {
    path.lineTo(point.dx*size.width,point.dy*size.height);
   }
   final paint=Paint()
    ..color=i<strokes.length&&i<colors.length?colors[i]:activeColor
    ..strokeWidth=width
    ..strokeCap=StrokeCap.round
    ..style=PaintingStyle.stroke;
   canvas.drawPath(path,paint);
  }
 }
 @override
 bool shouldRepaint(covariant _StickerDoodlePainter old)=>old.strokes!=strokes||old.active!=active||old.colors!=colors||old.activeColor!=activeColor||old.width!=width;
}

class _ImageMarkupDialog extends StatefulWidget{
 final Uint8List bytes;final _ChatSkin skin;final bool ar;
 const _ImageMarkupDialog({required this.bytes,required this.skin,required this.ar});
 @override State<_ImageMarkupDialog> createState()=>_ImageMarkupDialogState();
}
class _ImageMarkupDialogState extends State<_ImageMarkupDialog>{
 final List<_MarkupStroke> strokes=[];List<Offset> current=[];Color color=const Color(0xFFFFD66B);
 double brush=5;bool highlighter=false,saving=false;late final Future<ui.Image> decodedFuture;
 static const colors=[Color(0xFFFFD66B),Color(0xFFFF5C8A),Color(0xFF7CFFF1),Colors.white,Color(0xFF8B72FF),Color(0xFF7FE08D)];
 @override void initState(){super.initState();decodedFuture=_decodeUiImage(widget.bytes);}
 String t(String a,String e)=>widget.ar?a:e;
 void _finishStroke(){if(current.length>1)strokes.add(_MarkupStroke(List<Offset>.from(current),color,brush,highlighter ? .48 : 1));current=[];}
 Future<void> _save()async{
  if(saving)return;setState(()=>saving=true);
  try{
   final decoded=await _decodeUiImage(widget.bytes);final recorder=ui.PictureRecorder();final canvas=Canvas(recorder);canvas.drawImage(decoded,Offset.zero,Paint());
   final sx=decoded.width.toDouble(),sy=decoded.height.toDouble();final all=[...strokes,if(current.length>1)_MarkupStroke(List<Offset>.from(current),color,brush,highlighter ? .48 : 1)];
   for(final stroke in all){if(stroke.points.length<2)continue;final path=Path()..moveTo(stroke.points.first.dx*sx,stroke.points.first.dy*sy);for(final p in stroke.points.skip(1)){path.lineTo(p.dx*sx,p.dy*sy);}canvas.drawPath(path,Paint()..color=stroke.color.withValues(alpha:stroke.opacity)..strokeWidth=math.max(stroke.width,decoded.width/900)..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round..style=PaintingStyle.stroke);}
   final image=await recorder.endRecording().toImage(decoded.width,decoded.height);final data=await image.toByteData(format:ui.ImageByteFormat.png);decoded.dispose();image.dispose();if(data==null)throw Exception('encode');
   final output=data.buffer.asUint8List();await Gal.putImageBytes(output,name:'OURS_edit_${DateTime.now().millisecondsSinceEpoch}');
   if(mounted){Navigator.pop(context);ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تم حفظ الصورة المعدلة في معرض الجهاز','Edited image saved to device gallery'))));}
  }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تعذر حفظ التعديلات','Could not save edits'))));}
  finally{if(mounted)setState(()=>saving=false);}
 }
 @override Widget build(BuildContext context)=>Dialog.fullscreen(backgroundColor:widget.skin.bg,child:SafeArea(child:Column(children:[
  Padding(padding:const EdgeInsets.fromLTRB(12,5,8,5),child:Row(children:[Icon(Icons.draw_rounded,color:widget.skin.accent),const SizedBox(width:8),Expanded(child:Text(t('استوديو تعديل الصور','Photo editing studio'),style:TextStyle(color:widget.skin.accent,fontWeight:FontWeight.w900,fontSize:16))),IconButton(onPressed:()=>setState(()=>strokes.clear()),tooltip:t('مسح الكل','Clear all'),icon:Icon(Icons.delete_outline_rounded,color:widget.skin.accent)),IconButton(onPressed:()=>setState(()=>strokes.isNotEmpty?strokes.removeLast():null),tooltip:t('تراجع','Undo'),icon:Icon(Icons.undo_rounded,color:widget.skin.accent))])),
  Expanded(child:Center(child:LayoutBuilder(builder:(ctx,box)=>FutureBuilder<ui.Image>(future:decodedFuture,builder:(ctx,s){
   if(!s.hasData)return CircularProgressIndicator(color:widget.skin.accent);final img=s.data!,ratio=img.width/img.height;final w=math.min<double>(box.maxWidth,box.maxHeight*ratio),h=w/ratio;
   return SizedBox(width:w,height:h,child:Stack(fit:StackFit.expand,children:[Image.memory(widget.bytes,fit:BoxFit.fill),CustomPaint(painter:_MarkupPainter([...strokes,if(current.length>1)_MarkupStroke(current,color,brush,highlighter ? .48 : 1)])),GestureDetector(behavior:HitTestBehavior.translucent,onPanStart:(e)=>setState(()=>current=[Offset((e.localPosition.dx/w).clamp(0,1),(e.localPosition.dy/h).clamp(0,1))]),onPanUpdate:(e)=>setState(()=>current.add(Offset((e.localPosition.dx/w).clamp(0,1),(e.localPosition.dy/h).clamp(0,1)))),onPanEnd:(_)=>setState(_finishStroke))]));
  })))),
  Container(padding:const EdgeInsets.fromLTRB(12,8,12,12),decoration:BoxDecoration(color:widget.skin.partner,border:Border(top:BorderSide(color:widget.skin.accent.withValues(alpha:.2)))),child:Column(mainAxisSize:MainAxisSize.min,children:[
   Row(children:[ChoiceChip(label:Text(t('قلم','Pen')),selected:!highlighter,onSelected:(_)=>setState(()=>highlighter=false),selectedColor:widget.skin.accent.withValues(alpha:.24),labelStyle:const TextStyle(color:Colors.white)),const SizedBox(width:8),ChoiceChip(label:Text(t('تمييز','Highlighter')),selected:highlighter,onSelected:(_)=>setState(()=>highlighter=true),selectedColor:widget.skin.accent.withValues(alpha:.24),labelStyle:const TextStyle(color:Colors.white)),const Spacer(),Text(t('السُمك','Size'),style:TextStyle(color:Colors.white.withValues(alpha:.7),fontSize:10)),SizedBox(width:105,child:Slider(value:brush,min:2,max:18,onChanged:(v)=>setState(()=>brush=v),activeColor:widget.skin.accent))]),
   Row(children:[for(final c in colors)Expanded(child:GestureDetector(onTap:()=>setState(()=>color=c),child:Center(child:AnimatedContainer(duration:const Duration(milliseconds:120),width:color==c?29:24,height:color==c?29:24,decoration:BoxDecoration(color:c,shape:BoxShape.circle,border:Border.all(color:color==c?widget.skin.accent:Colors.white54,width:color==c?3:1)))))),const Spacer(),FilledButton.icon(onPressed:saving?null:_save,icon:saving?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.save_alt_rounded),label:Text(t('حفظ الصورة','Save image')),style:FilledButton.styleFrom(backgroundColor:widget.skin.accent,foregroundColor:widget.skin.bg))])
  ]))
 ])));
}
class _MarkupStroke{final List<Offset> points;final Color color;final double width,opacity;const _MarkupStroke(this.points,this.color,this.width,this.opacity);}
class _MarkupPainter extends CustomPainter{
 final List<_MarkupStroke> strokes;const _MarkupPainter(this.strokes);
 @override void paint(Canvas canvas,Size size){for(final stroke in strokes){if(stroke.points.length<2)continue;final path=Path()..moveTo(stroke.points.first.dx*size.width,stroke.points.first.dy*size.height);for(final p in stroke.points.skip(1)){path.lineTo(p.dx*size.width,p.dy*size.height);}canvas.drawPath(path,Paint()..color=stroke.color.withValues(alpha:stroke.opacity)..strokeWidth=stroke.width..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round..style=PaintingStyle.stroke);}}
 @override bool shouldRepaint(covariant _MarkupPainter old)=>old.strokes!=strokes;
}
class _ChatDetailsPage extends StatefulWidget{
 final String partnerId,partnerName,conversationId,messageFontFamily;final _ChatSkin skin;final Widget Function() profile;final VoidCallback nickname,search,media,files;final Future<void> Function() themes,wallpaper;final Future<void> Function(String) onMessageFontChanged;
 const _ChatDetailsPage({required this.partnerId,required this.partnerName,required this.conversationId,required this.messageFontFamily,required this.onMessageFontChanged,required this.skin,required this.profile,required this.nickname,required this.search,required this.media,required this.files,required this.themes,required this.wallpaper});
 @override State<_ChatDetailsPage> createState()=>_ChatDetailsPageState();
}
class _ChatDetailsPageState extends State<_ChatDetailsPage>{
 late String selectedFont;
 bool showAllFonts=false;
 static const fonts=['System',...OursMessageFonts.names];
 @override void initState(){super.initState();selectedFont=widget.messageFontFamily;}
 @override void didUpdateWidget(covariant _ChatDetailsPage oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.messageFontFamily!=widget.messageFontFamily)selectedFont=widget.messageFontFamily;}
 @override Widget build(BuildContext context){final ar=Localizations.localeOf(context).languageCode=='ar';String t(String a,String e)=>ar?a:e;
 Widget section(String title)=>Padding(padding:const EdgeInsets.fromLTRB(5,20,5,9),child:Text(title,style:TextStyle(color:widget.skin.accent,fontSize:12,fontWeight:FontWeight.w800,letterSpacing:.4)));
 Widget tile(IconData icon,String title,String subtitle,VoidCallback action)=>_ChatDetailTile(icon:icon,title:title,subtitle:subtitle,accent:widget.skin.accent,onTap:action);
 final skin=widget.skin;
 return Scaffold(backgroundColor:skin.bg,appBar:AppBar(backgroundColor:Colors.transparent,flexibleSpace:Padding(padding:const EdgeInsets.fromLTRB(10,6,10,4),child:DecoratedBox(decoration:_oursGlassPanelDecoration(skin,radius:22))),title:Text(t('تفاصيل المحادثة','Chat details')),centerTitle:true),body:ListView(padding:const EdgeInsets.fromLTRB(16,12,16,28),children:[
  Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[skin.mine,skin.partner,skin.bg]),borderRadius:BorderRadius.circular(26),border:Border.all(color:skin.accent.withValues(alpha:.3))),child:Column(children:[
   Container(width:86,height:86,decoration:BoxDecoration(shape:BoxShape.circle,color:skin.accent.withValues(alpha:.14),border:Border.all(color:skin.accent.withValues(alpha:.6),width:2)),child:Icon(Icons.person_rounded,color:skin.accent,size:44)),
   const SizedBox(height:12),Text(widget.partnerName,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:21)),Text(t('مساحتكما الخاصة','Your private space'),style:TextStyle(color:skin.accent,fontSize:11)),
   const SizedBox(height:14),FilledButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>widget.profile())),icon:const Icon(Icons.person_outline_rounded),label:Text(t('الملف الشخصي','Profile')),style:FilledButton.styleFrom(backgroundColor:skin.accent,foregroundColor:skin.bg))
  ])),
  section(t('المحتوى المشترك','Shared content')),
  Row(children:[Expanded(child:_ChatDetailTile(icon:Icons.photo_library_rounded,title:t('الوسائط','Media'),subtitle:t('صور ومقاطع','Photos & videos'),accent:skin.accent,onTap:widget.media)),const SizedBox(width:10),Expanded(child:_ChatDetailTile(icon:Icons.folder_rounded,title:t('الملفات','Files'),subtitle:t('ملفات ومرفقات','Files & attachments'),accent:skin.accent,onTap:widget.files))]),
  section(t('مظهر الرسائل','Message appearance')),
  Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:10),decoration:BoxDecoration(color:const Color(0xFF211D30),borderRadius:BorderRadius.circular(16),border:Border.all(color:skin.accent.withValues(alpha:.18))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Row(children:[Icon(Icons.text_fields_rounded,color:skin.accent,size:19),const SizedBox(width:8),Expanded(child:Text(t('الخط الحالي: ','Current font: ')+(selectedFont=='System'?t('الافتراضي','System default'):selectedFont),style:TextStyle(color:skin.accent,fontSize:11,fontWeight:FontWeight.w700))),TextButton.icon(onPressed:()=>setState(()=>showAllFonts=!showAllFonts),icon:Icon(showAllFonts?Icons.expand_less_rounded:Icons.expand_more_rounded,size:16),label:Text(showAllFonts?t('إخفاء','Hide'):t('الخطوط','Fonts')),style:TextButton.styleFrom(foregroundColor:skin.accent,padding:const EdgeInsets.symmetric(horizontal:7),minimumSize:Size.zero))]),
   Container(width:double.infinity,padding:const EdgeInsets.symmetric(horizontal:10,vertical:7),decoration:BoxDecoration(color:skin.mine.withValues(alpha:.25),borderRadius:BorderRadius.circular(11)),child:Text(t('أجمل التفاصيل هي التي نتشاركها معًا','The little things are better when shared'),maxLines:1,overflow:TextOverflow.ellipsis,style:selectedFont=='System'?const TextStyle(color:Colors.white,fontSize:13.5,fontWeight:FontWeight.w600):GoogleFonts.getFont(selectedFont,color:Colors.white,fontSize:13.5,fontWeight:FontWeight.w600))),
   if(showAllFonts)Padding(padding:const EdgeInsets.only(top:9),child:Wrap(spacing:6,runSpacing:6,children:fonts.map((name){final selected=selectedFont==name;return ChoiceChip(label:Text(name=='System'?t('الافتراضي','System default'):name,style:TextStyle(color:selected?skin.bg:Colors.white,fontSize:9.5,fontWeight:FontWeight.w700)),selected:selected,showCheckmark:false,selectedColor:skin.accent,backgroundColor:skin.bg.withValues(alpha:.75),side:BorderSide(color:selected?skin.accent:skin.accent.withValues(alpha:.18)),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),visualDensity:VisualDensity.compact,onSelected:(_ )async{setState(()=>selectedFont=name);await widget.onMessageFontChanged(name);});}).toList())),
   if(showAllFonts)Align(alignment:AlignmentDirectional.centerEnd,child:TextButton.icon(onPressed:selectedFont=='System'?null:()async{setState(()=>selectedFont='System');await widget.onMessageFontChanged('System');},icon:const Icon(Icons.restart_alt_rounded,size:15),label:Text(t('استعادة الافتراضي','Restore default')),style:TextButton.styleFrom(foregroundColor:skin.accent,padding:const EdgeInsets.symmetric(horizontal:6),minimumSize:Size.zero)))
  ])),
  section(t('إدارة المحادثة','Conversation')),
  tile(Icons.search_rounded,t('البحث في الرسائل','Search messages'),t('اعثر على رسالة بسرعة','Find a message quickly'),widget.search),
  tile(Icons.person_pin_rounded,t('اسم خاص للطرف الآخر','Private nickname'),t('اسم يظهر في جهازك فقط','Only on your device'),widget.nickname),
  tile(Icons.palette_rounded,t('أجواء المحادثة','Chat atmosphere'),t('ثيمات حية وألوان مميزة','Vibrant themes and colors'),()=>widget.themes()),
  tile(Icons.wallpaper_rounded,t('خلفية المحادثة','Chat wallpaper'),t('اختر صورة واضبط وضوحها بشكل مستقل عن الثيم','Choose a photo and adjust visibility independently'),()=>widget.wallpaper()),
 ]));
 }
}
class _ChatDetailTile extends StatelessWidget{
 final IconData icon;final String title,subtitle;final Color accent;final VoidCallback onTap;
 const _ChatDetailTile({required this.icon,required this.title,required this.subtitle,required this.accent,required this.onTap});
 @override Widget build(BuildContext c)=>InkWell(onTap:onTap,borderRadius:BorderRadius.circular(17),child:Container(height:84,margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.symmetric(horizontal:14,vertical:13),decoration:BoxDecoration(color:const Color(0xFF211D30),borderRadius:BorderRadius.circular(17),border:Border.all(color:accent.withValues(alpha:.15))),child:Row(children:[Container(width:38,height:38,decoration:BoxDecoration(color:accent.withValues(alpha:.12),borderRadius:BorderRadius.circular(12)),child:Icon(icon,color:accent,size:21)),const SizedBox(width:11),Expanded(child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800)),const SizedBox(height:3),Text(subtitle,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:accent.withValues(alpha:.8),fontSize:11))])),Icon(Icons.chevron_right_rounded,color:accent.withValues(alpha:.6))])));}



class _PreviewStrokePainter extends CustomPainter{
 final List<List<Offset>> strokes;
 const _PreviewStrokePainter(this.strokes);
 @override void paint(Canvas canvas,Size size){
  for(final stroke in strokes){if(stroke.length<2)continue;final path=Path()..moveTo(stroke.first.dx*size.width,stroke.first.dy*size.height);for(final point in stroke.skip(1)){path.lineTo(point.dx*size.width,point.dy*size.height);}canvas.drawPath(path,Paint()..color=const Color(0xFFFFD66B)..strokeWidth=4..strokeCap=StrokeCap.round..style=PaintingStyle.stroke);}
 }
 @override bool shouldRepaint(covariant _PreviewStrokePainter old)=>old.strokes!=strokes;
}


class _TemporaryVideoAspectPreview extends StatefulWidget {
 final String url;final Color accent;final File? file;
 const _TemporaryVideoAspectPreview({required this.url,required this.accent,this.file});
 @override State<_TemporaryVideoAspectPreview> createState()=>_TemporaryVideoAspectPreviewState();
}
class _TemporaryVideoAspectPreviewState extends State<_TemporaryVideoAspectPreview>{
 VideoPlayerController? controller;
 @override void initState(){super.initState();_initialize();}
 @override void didUpdateWidget(covariant _TemporaryVideoAspectPreview oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.url!=widget.url||oldWidget.file?.path!=widget.file?.path){controller?.dispose();controller=null;_initialize();}}
 Future<void> _initialize()async{
  final player=widget.file!=null?VideoPlayerController.file(widget.file!):VideoPlayerController.networkUrl(Uri.parse(widget.url));
  controller=player;
  try{await player.initialize().timeout(const Duration(seconds:30));await player.pause();if(mounted)setState((){});}
  catch(_){await player.dispose();if(identical(controller,player))controller=null;if(mounted)setState((){});}
 }
 @override void dispose(){controller?.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  final player=controller;
  final ratio=player!=null&&player.value.isInitialized&&player.value.aspectRatio>0?player.value.aspectRatio:16/9;
  return AspectRatio(aspectRatio:ratio,child:Stack(fit:StackFit.expand,children:[
   DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[widget.accent.withValues(alpha:.30),const Color(0xFF302A40),widget.accent.withValues(alpha:.18)]))),
   if(player!=null&&player.value.isInitialized)ImageFiltered(imageFilter:ImageFilter.blur(sigmaX:30,sigmaY:30),child:VideoPlayer(player)),
  ]));
 }
}

class _OursVideoPlayerScreen extends StatefulWidget{
 final String url;final File? file;final Color accent;final bool ar;
 const _OursVideoPlayerScreen({required this.url,required this.accent,required this.ar,this.file});
 @override State<_OursVideoPlayerScreen> createState()=>_OursVideoPlayerScreenState();
}
class _OursVideoPlayerScreenState extends State<_OursVideoPlayerScreen>{
 VideoPlayerController? controller;String? error;
 String _clock(Duration d)=>'${d.inMinutes.toString().padLeft(2,'0')}:${(d.inSeconds%60).toString().padLeft(2,'0')}';
 @override void initState(){super.initState();_initialize();}
 Future<void> _initialize()async{
  final player=widget.file!=null?VideoPlayerController.file(widget.file!):VideoPlayerController.networkUrl(Uri.parse(widget.url));controller=player;
  try{await player.initialize();await player.setLooping(false);if(!mounted)return;setState((){});await player.play();}
  catch(e){await player.dispose();if(mounted)setState(()=>error=e.toString());}
 }
 @override void dispose(){final old=controller;controller=null;old?.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  final t=(String ar,String en)=>widget.ar?ar:en;final player=controller;
  return Scaffold(backgroundColor:const Color(0xFF08070D),appBar:AppBar(backgroundColor:const Color(0xFF08070D),foregroundColor:Colors.white,title:Text(t('مشاهدة الفيديو','Watch video'),style:const TextStyle(fontSize:16,fontWeight:FontWeight.w800))),body:error!=null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.error_outline_rounded,color:widget.accent,size:42),const SizedBox(height:12),Text(t('تعذر تشغيل هذا الفيديو. تحقق من الاتصال أو صيغة الملف.','This video could not be played. Check the connection or file format.'),textAlign:TextAlign.center,style:const TextStyle(color:Colors.white)),const SizedBox(height:10),TextButton(onPressed:()=>Navigator.pop(context),child:Text(t('إغلاق','Close'),style:TextStyle(color:widget.accent)))]))):player==null||!player.value.isInitialized?Center(child:CircularProgressIndicator(color:widget.accent)):ValueListenableBuilder<VideoPlayerValue>(valueListenable:player,builder:(context,value,_){
   final duration=value.duration,current=value.position,max=duration.inMilliseconds>0?duration.inMilliseconds.toDouble():1.0,progress=current.inMilliseconds.toDouble().clamp(0.0,max).toDouble(),ratio=value.aspectRatio>0?value.aspectRatio:16/9;
   return Column(children:[
    Expanded(child:Center(child:Padding(padding:const EdgeInsets.all(8),child:AspectRatio(aspectRatio:ratio,child:VideoPlayer(player))))),
    Container(width:double.infinity,padding:const EdgeInsets.fromLTRB(14,12,14,20),decoration:BoxDecoration(color:const Color(0xFF171421),border:Border(top:BorderSide(color:widget.accent.withValues(alpha:.22)))),child:Column(children:[
     Row(children:[Text(_clock(current),style:const TextStyle(color:Colors.white,fontSize:11)),Expanded(child:Slider(value:progress,min:0,max:max,activeColor:widget.accent,inactiveColor:Colors.white24,onChanged:(v)=>player.seekTo(Duration(milliseconds:v.round())))),Text(_clock(duration),style:TextStyle(color:Colors.white.withValues(alpha:.65),fontSize:11))]),
     Row(mainAxisAlignment:MainAxisAlignment.center,children:[IconButton(onPressed:()=>player.seekTo(Duration(seconds:(current.inSeconds-10).clamp(0,duration.inSeconds).toInt())),icon:const Icon(Icons.replay_10_rounded,color:Colors.white,size:27)),const SizedBox(width:16),IconButton(onPressed:()=>value.isPlaying?player.pause():player.play(),icon:Icon(value.isPlaying?Icons.pause_circle_filled_rounded:Icons.play_circle_fill_rounded,color:widget.accent,size:48)),const SizedBox(width:16),IconButton(onPressed:()=>player.seekTo(Duration(seconds:(current.inSeconds+10).clamp(0,duration.inSeconds).toInt())),icon:const Icon(Icons.forward_10_rounded,color:Colors.white,size:27))])
    ]))
   ]);
  }));
 }
}
class _LibraryVideoPreview extends StatefulWidget {
 final String url;final Color accent;final File? file;final double? maxWidth,maxHeight;
 const _LibraryVideoPreview({required this.url,required this.accent,this.file,this.maxWidth,this.maxHeight});
 @override State<_LibraryVideoPreview> createState()=>_LibraryVideoPreviewState();
}
class _LibraryVideoPreviewState extends State<_LibraryVideoPreview> {
 VideoPlayerController? controller;bool failed=false;
 @override void initState(){super.initState();_initialize();}
 @override void didUpdateWidget(covariant _LibraryVideoPreview oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.url!=widget.url||oldWidget.file?.path!=widget.file?.path){final old=controller;controller=null;failed=false;old?.dispose();_initialize();}}
 Future<void> _initialize()async{
  final player=widget.file!=null?VideoPlayerController.file(widget.file!):VideoPlayerController.networkUrl(Uri.parse(widget.url));controller=player;
  try{await player.initialize().timeout(const Duration(seconds:30));await player.setVolume(0);await player.seekTo(Duration.zero);await player.pause();if(mounted&&identical(controller,player))setState(()=>failed=false);}
  catch(_){await player.dispose();if(identical(controller,player)){controller=null;if(mounted)setState(()=>failed=true);}}
 }
 @override void dispose(){final old=controller;controller=null;old?.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  final player=controller;
  final maxWidth=widget.maxWidth??math.min(280.0,MediaQuery.of(context).size.width*.78);
  final maxHeight=widget.maxHeight??math.min(360.0,MediaQuery.of(context).size.height*.48);
  final ratio=player!=null&&player.value.isInitialized&&player.value.aspectRatio>0?player.value.aspectRatio:16/9;
  var width=maxWidth,height=width/ratio;
  if(height>maxHeight){height=maxHeight;width=height*ratio;}
  if(width>maxWidth){width=maxWidth;height=width/ratio;}
  return SizedBox(width:width,height:height,child:ClipRRect(borderRadius:BorderRadius.circular(14),child:Stack(fit:StackFit.expand,children:[
   if(player!=null&&player.value.isInitialized)Center(child:AspectRatio(aspectRatio:ratio,child:VideoPlayer(player)))
   else DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[widget.accent.withValues(alpha:.30),const Color(0xFF302A40),widget.accent.withValues(alpha:.18)])),child:Center(child:failed?Icon(Icons.movie_outlined,color:widget.accent,size:30):SizedBox(width:22,height:22,child:CircularProgressIndicator(color:widget.accent,strokeWidth:2)))),
   Center(child:Container(width:38,height:38,decoration:BoxDecoration(color:Colors.black.withValues(alpha:.52),shape:BoxShape.circle,border:Border.all(color:Colors.white.withValues(alpha:.78))),child:const Icon(Icons.play_arrow_rounded,color:Colors.white,size:27)))
  ])));
 }
}
).hasMatch(name);
}

class _OursMessageMiniPreview extends StatefulWidget {
 final Map<String,dynamic> message;final String mediaType,label;final Future<String>? signedUrl;final Color accent;
 const _OursMessageMiniPreview({required this.message,required this.mediaType,required this.label,required this.signedUrl,required this.accent});
 @override State<_OursMessageMiniPreview> createState()=>_OursMessageMiniPreviewState();
}
class _OursMessageMiniPreviewState extends State<_OursMessageMiniPreview>{
 VideoPlayerController? _video;bool _videoReady=false;
 bool get _temporary=>widget.mediaType=='view_once'||widget.mediaType=='view_twice';
 bool get _temporaryVideo=>_temporary&&_oursMessageIsVideo(widget.message);
 @override void initState(){super.initState();_initVideo();}
 Future<void> _initVideo()async{
  if(widget.mediaType!='video'&&!_temporaryVideo)return;
  try{final local=(widget.message['local_file_path']??widget.message['local_path']??'').toString();
   if(local.isNotEmpty&&File(local).existsSync())_video=VideoPlayerController.file(File(local));
   else if(widget.signedUrl!=null){final url=await widget.signedUrl!;_video=VideoPlayerController.networkUrl(Uri.parse(url));}
   if(_video==null)return;await _video!.initialize();await _video!.setVolume(0);await _video!.pause();if(mounted)setState(()=>_videoReady=true);
  }catch(_){}
 }
 @override void dispose(){_video?.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  final type=widget.mediaType,accent=widget.accent;
  final maxViews=(widget.message['max_views'] as num?)?.toInt()??1;
  final viewCount=(widget.message['view_count'] as num?)?.toInt()??0;
  final viewed=_temporary&&(viewCount>=maxViews||widget.message['viewed_at']!=null||widget.message['body']=='[viewed]');
  if(viewed)return Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.visibility_off_outlined,color:accent,size:15),const SizedBox(width:5),Text(Localizations.localeOf(context).languageCode=='ar'?'تمت المشاهدة':'Viewed',style:TextStyle(color:Colors.white.withValues(alpha:.78),fontSize:10,fontWeight:FontWeight.w700))]);
  if(type=='audio')return Row(mainAxisSize:MainAxisSize.min,children:[SizedBox(height:20,width:58,child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,crossAxisAlignment:CrossAxisAlignment.center,children:[for(final h in const [5,9,13,7,16,10,6,14,8,12,5,10])Container(width:2.2,height:h.toDouble(),decoration:BoxDecoration(color:accent.withValues(alpha:.75),borderRadius:BorderRadius.circular(2)))])),const SizedBox(width:5),Text(widget.label,style:TextStyle(color:Colors.white.withValues(alpha:.78),fontSize:10),maxLines:1,overflow:TextOverflow.ellipsis)]);
  if(type=='text')return ConstrainedBox(constraints:const BoxConstraints(maxWidth:170),child:Text(widget.label,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white.withValues(alpha:.78),fontSize:11)));
  if(type=='image'||type=='sticker'||(_temporary&&!_temporaryVideo)){
   final local=(widget.message['local_file_path']??widget.message['local_path']??'').toString();
   final stickerBody=(widget.message['body']??'').toString();
   Widget image=type=='sticker'&&stickerBody.startsWith('mssgs:')?Image.asset('assets/ours_stickers/animated/${stickerBody.substring(6)}.gif',width:46,height:42,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.image_outlined,color:accent,size:20)):local.isNotEmpty&&File(local).existsSync()?Image.file(File(local),width:46,height:42,fit:BoxFit.cover):widget.signedUrl==null?const SizedBox(width:46,height:42):FutureBuilder<String>(future:widget.signedUrl,builder:(ctx,s)=>s.hasData?Image.network(s.data!,width:46,height:42,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Icon(Icons.image_outlined,color:accent,size:20)):SizedBox(width:46,height:42,child:Center(child:CircularProgressIndicator(color:accent,strokeWidth:1.5))));
   if(_temporary)image=ImageFiltered(imageFilter:ImageFilter.blur(sigmaX:8,sigmaY:8),child:image);
   return ClipRRect(borderRadius:BorderRadius.circular(6),child:SizedBox(width:46,height:42,child:Stack(fit:StackFit.expand,children:[image,if(_temporary)DecoratedBox(decoration:BoxDecoration(color:Colors.black.withValues(alpha:.22))),if(_temporary)Center(child:Icon(Icons.timer_outlined,color:Colors.white.withValues(alpha:.95),size:17))])));
  }
  if(type=='video'||_temporaryVideo)return ClipRRect(borderRadius:BorderRadius.circular(6),child:Container(width:54,height:42,color:Colors.black.withValues(alpha:.35),child:Stack(alignment:Alignment.center,fit:StackFit.expand,children:[if(_videoReady&&_video!=null)Positioned.fill(child:_temporaryVideo?ImageFiltered(imageFilter:ImageFilter.blur(sigmaX:8,sigmaY:8),child:VideoPlayer(_video!)):VideoPlayer(_video!)),if(_temporaryVideo)DecoratedBox(decoration:BoxDecoration(color:Colors.black.withValues(alpha:.22))),Center(child:Icon(_temporaryVideo?Icons.timer_outlined:Icons.play_circle_fill_rounded,color:accent,size:22)),if(!_videoReady)Center(child:Icon(Icons.videocam_outlined,color:accent.withValues(alpha:.45),size:19))])));
  return Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.insert_drive_file_outlined,color:accent,size:16),const SizedBox(width:5),Flexible(child:Text(widget.label,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white.withValues(alpha:.78),fontSize:11)))]);
 }
}
class OursDirectChatPage extends StatefulWidget{
 final String conversationId,partnerName,partnerId;
 final String? spaceId;
 const OursDirectChatPage({super.key,required this.conversationId,required this.partnerName,required this.partnerId,this.spaceId});
 @override State<OursDirectChatPage> createState()=>_OursDirectChatPageState();
}
class _OursDirectChatPageState extends State<OursDirectChatPage>{
 final db=Supabase.instance.client,input=TextEditingController(),scroll=ScrollController(),picker=ImagePicker();
 final Map<String,Future<String>> urls={};final List<Map<String,dynamic>> messages=[];
 final Set<String> hiddenIds={},pinnedMessageIds={},_reactionBusyIds={};
 final Map<String,List<Map<String,dynamic>>> messageReactions={};
 Uint8List? _editedPreviewBytes;
 Map<String,dynamic>? replyTo;
 RealtimeChannel? channel,liveChannel;AudioRecorder? recorder;String? recordingPath;
 Timer? typingTimer,recordingTimer;final ValueNotifier<Duration> _recordingClock=ValueNotifier<Duration>(Duration.zero);bool typingSent=false,partnerOnline=false,partnerTyping=false;DateTime? partnerLastSeen,recordingStartedAt;Duration recordingElapsed=Duration.zero;String? highlightedMessageId, _draggingReplyMessageId;
 double _replyDragOffset=0;
 bool loading=true,sending=false,recording=false,uploading=false,downloading=false;bool _messageActionFocusActive=false;double? downloadProgress;String? localPartnerName,wallpaperPath;
 Timer? _outboxTimer;bool _syncingPendingMedia=false;bool _syncingOutbox=false;double wallpaperOpacity=.22,wallpaperZoom=1,wallpaperRotation=0,wallpaperDim=.55,wallpaperOffsetX=0,wallpaperOffsetY=0;_ChatSkin skin=_skins.first;
 String _messageFontFamily='System';
 RealtimeChannel? wallpaperChannel;
 bool get ar=>Localizations.localeOf(context).languageCode=='ar';
 String t(String a,String e)=>ar?a:e;String get uid=>db.auth.currentUser!.id;
 
 @override void initState(){super.initState();localPartnerName=widget.partnerName;_loadMessageFont();_loadSkin();_listenSharedWallpaper();unawaited(_loadSharedWallpaper());_load();_listen();_startLiveStatus();_outboxTimer=Timer.periodic(const Duration(seconds:15),(_){_syncPendingText();_syncPendingMedia();});}

 Future<String> _sharedWallpaperCachePath(String remotePath) async {final root=await getApplicationSupportDirectory();final dir=Directory('${root.path}/ours_shared_wallpapers');await dir.create(recursive:true);final safe=remotePath.split('/').last.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');return '${dir.path}/${widget.conversationId}_${safe}';}
 Future<void> _applySharedWallpaperRow(Map<String,dynamic> row,{bool notify=false}) async {try{final remote=(row['wallpaper_path']??'').toString();String? local;if(remote.isNotEmpty){local=await _sharedWallpaperCachePath(remote);final f=File(local);if(!await f.exists()){final bytes=await db.storage.from(_bucket).download(remote);await f.writeAsBytes(bytes,flush:true);}}final settings=Map<String,dynamic>.from(row['settings'] is Map?row['settings']:{});if(!mounted)return;setState((){wallpaperPath=local;wallpaperOpacity=((settings['opacity'] as num?)?.toDouble()??.22).clamp(.08,.45).toDouble();wallpaperZoom=((settings['zoom'] as num?)?.toDouble()??1).clamp(1,2.5).toDouble();wallpaperRotation=((settings['rotation'] as num?)?.toDouble()??0);wallpaperDim=((settings['dim'] as num?)?.toDouble()??.55).clamp(0,.85).toDouble();wallpaperOffsetX=((settings['offset_x'] as num?)?.toDouble()??0);wallpaperOffsetY=((settings['offset_y'] as num?)?.toDouble()??0);});final prefs=await SharedPreferences.getInstance();final pref='ours_direct_wallpaper_${widget.conversationId}';if(local==null){await prefs.remove(pref);}else{await prefs.setString(pref,local);}for(final entry in settings.entries){if(['opacity','zoom','rotation','dim','offset_x','offset_y'].contains(entry.key)&&entry.value is num)await prefs.setDouble('${pref}_${entry.key}',(entry.value as num).toDouble());}if(notify&&row['changed_by']?.toString()!=uid){final name=(settings['changer_name']??widget.partnerName).toString();_show(t('غيّر $name خلفية المحادثة',' $name changed the chat wallpaper'));}}catch(e){if(notify)_show(t('تعذر مزامنة الخلفية المشتركة','Shared wallpaper sync failed'));}}
 Future<void> _loadSharedWallpaper() async {try{final row=await db.from('ours_direct_chat_wallpapers').select().eq('conversation_id',widget.conversationId).maybeSingle();if(row!=null)await _applySharedWallpaperRow(Map<String,dynamic>.from(row));}catch(_){}}
 void _listenSharedWallpaper(){wallpaperChannel=db.channel('ours-wallpaper-${widget.conversationId}').onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'ours_direct_chat_wallpapers',callback:(p){final row=p.newRecord;if(row.isNotEmpty&&row['conversation_id']?.toString()==widget.conversationId)unawaited(_applySharedWallpaperRow(Map<String,dynamic>.from(row),notify:true));}).subscribe((status,error){if(status==RealtimeSubscribeStatus.subscribed)unawaited(_loadSharedWallpaper());});}
 Future<Map<String,dynamic>> _publishSharedWallpaper(Map<String,dynamic> result) async {final local=(result['path'] as String?)??'';String? remotePath;if(local.isNotEmpty){final file=File(local);if(!await file.exists())throw Exception('Wallpaper file not found');final remote='${widget.conversationId}/${uid}/wallpaper_${DateTime.now().millisecondsSinceEpoch}.jpg';await db.storage.from(_bucket).upload(remote,file,fileOptions:const FileOptions(contentType:'image/jpeg',upsert:true,cacheControl:'3600'));remotePath=remote;}final meta=db.auth.currentUser?.userMetadata??{};final changer=(meta['username']??meta['user_name']??meta['name']??(widget.partnerName.toLowerCase().contains('zoi')?'naif':'zoi')).toString();final settings={'opacity':result['opacity'],'zoom':result['zoom'],'rotation':result['rotation'],'dim':result['dim'],'offset_x':result['offset_x'],'offset_y':result['offset_y'],'changer_name':changer};final pair=[uid,widget.partnerId]..sort();await db.from('ours_direct_chat_wallpapers').upsert({'conversation_id':widget.conversationId,'participant_a':pair[0],'participant_b':pair[1],'wallpaper_path':remotePath,'settings':settings,'changed_by':uid,'changed_at':DateTime.now().toUtc().toIso8601String()},onConflict:'conversation_id');final eventBody=remotePath==null?'WALLPAPER_REMOVED|$changer':'WALLPAPER_CHANGED|$changer';final inserted=await db.from('duo_direct_messages').insert({'conversation_id':widget.conversationId,'sender_id':uid,'body':eventBody,'message_type':'wallpaper_event','created_at':DateTime.now().toUtc().toIso8601String()}).select().single();return Map<String,dynamic>.from(inserted);}
 Future<void> _changeLocalNickname() async{
  final prefs=await SharedPreferences.getInstance();final key='ours_partner_alias_${uid}_${widget.partnerId}';
  final controller=TextEditingController(text:prefs.getString(key)??widget.partnerName);
  final value=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:skin.bg,title:Text(t('اسم الطرف الآخر عندك','Your private nickname')),content:TextField(controller:controller,maxLength:24,decoration:InputDecoration(hintText:t('اسم يظهر لك فقط','Only visible to you'))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),TextButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(t('حفظ','Save')))]));
  controller.dispose();if(value==null)return;if(value.isEmpty)await prefs.remove(key);else await prefs.setString(key,value);
  if(mounted)setState(()=>localPartnerName=value.isEmpty?widget.partnerName:value);
 }
 Future<void> _loadSkin() async{
  final p=await SharedPreferences.getInstance();final id=_normalizeOursSkinId(p.getString('ours_direct_skin_'+widget.conversationId)??'ours');
  final found=_skins.where((s)=>s.id==id);
  final savedWallpaper=p.getString('ours_direct_wallpaper_'+widget.conversationId);
  final wallpaperKey='ours_direct_wallpaper_'+widget.conversationId;
  final savedOpacity=p.getDouble('${wallpaperKey}_opacity')??p.getDouble('ours_direct_wallpaper_opacity_'+widget.conversationId)??.22;
  final savedZoom=p.getDouble('${wallpaperKey}_zoom')??p.getDouble('ours_direct_wallpaper_zoom_'+widget.conversationId)??1.0;
  final savedRotation=p.getDouble('${wallpaperKey}_rotation')??p.getDouble('ours_direct_wallpaper_rotation_'+widget.conversationId)??0.0;
  final savedDim=p.getDouble('${wallpaperKey}_dim')??p.getDouble('ours_direct_wallpaper_dim_'+widget.conversationId)??.55;
  final savedOffsetX=p.getDouble('${wallpaperKey}_offset_x')??p.getDouble('ours_direct_wallpaper_offset_x_'+widget.conversationId)??0.0;
  final savedOffsetY=p.getDouble('${wallpaperKey}_offset_y')??p.getDouble('ours_direct_wallpaper_offset_y_'+widget.conversationId)??0.0;
  if(mounted)setState((){skin=found.isEmpty?_skins.first:found.first;wallpaperPath=savedWallpaper;wallpaperOpacity=savedOpacity.clamp(.08,.45).toDouble();wallpaperZoom=savedZoom.clamp(1.0,2.5).toDouble();wallpaperRotation=savedRotation;wallpaperDim=savedDim.clamp(0.0,.85).toDouble();wallpaperOffsetX=savedOffsetX;wallpaperOffsetY=savedOffsetY;});
 }
 Future<void> _chooseSkin()async{
  final selected=await showModalBottomSheet<String>(context:context,backgroundColor:const Color(0xFF100D1B),showDragHandle:true,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(14,8,14,18),child:Column(mainAxisSize:MainAxisSize.min,children:[
   Row(children:[Icon(Icons.palette_rounded,color:skin.accent,size:24),const SizedBox(width:9),Expanded(child:Text(t('أجواء OURS','OURS atmospheres'),style:TextStyle(color:skin.accent,fontSize:19,fontWeight:FontWeight.w900))),Text(t('اختر مزاجك','Choose your mood'),style:const TextStyle(color:_lavender,fontSize:10))]),
   const SizedBox(height:12),Container(width:double.infinity,padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:skin.bg,borderRadius:BorderRadius.circular(20),border:Border.all(color:skin.accent.withValues(alpha:.28))),child:Row(children:[Container(width:42,height:42,decoration:BoxDecoration(gradient:LinearGradient(colors:[skin.mine,skin.partner,skin.accent.withValues(alpha:.5)]),borderRadius:BorderRadius.circular(14)),child:Icon(Icons.chat_bubble_rounded,color:skin.accent)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t('معاينة الثيم الحالي','Current theme preview'),style:TextStyle(color:skin.accent,fontWeight:FontWeight.w800)),Text(ar?skin.ar:skin.en,style:const TextStyle(color:Colors.white,fontSize:12))]))])),
   const SizedBox(height:10),Flexible(child:GridView.builder(shrinkWrap:true,physics:const BouncingScrollPhysics(),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,mainAxisSpacing:10,crossAxisSpacing:10,childAspectRatio:1.55),itemCount:_skins.length,itemBuilder:(ctx,i){final x=_skins[i];final active=x.id==skin.id;return InkWell(onTap:()=>Navigator.pop(ctx,x.id),borderRadius:BorderRadius.circular(18),child:Container(clipBehavior:Clip.antiAlias,padding:const EdgeInsets.all(10),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),border:Border.all(color:active?x.accent:Colors.white.withValues(alpha:.14),width:active?2:1)),child:Stack(children:[Positioned.fill(child:CustomPaint(painter:_ChatAtmospherePainter(x))),Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withValues(alpha:.12),Colors.transparent,Colors.black.withValues(alpha:.42)])))),Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Container(width:9,height:9,decoration:BoxDecoration(color:x.accent,shape:BoxShape.circle)),const Spacer(),if(active)Icon(Icons.check_circle_rounded,color:x.accent,size:17)]),const Spacer(),Row(children:[Container(width:23,height:12,decoration:BoxDecoration(color:x.mine,borderRadius:BorderRadius.circular(8))),const SizedBox(width:4),Container(width:20,height:12,decoration:BoxDecoration(color:x.partner,borderRadius:BorderRadius.circular(8))),const Spacer(),Icon(Icons.auto_awesome_rounded,color:x.accent,size:15)]),const SizedBox(height:5),Text(ar?x.ar:x.en,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:11))])])));})),const SizedBox(height:6),Text(t('ألوان وخلفيات مصممة لكل مزاج','A distinct palette and atmosphere for every mood'),style:const TextStyle(color:_lavender,fontSize:10))
  ]))));
  if(selected==null)return;final p=await SharedPreferences.getInstance();await p.setString('ours_direct_skin_'+widget.conversationId,selected);
  if(mounted)setState(()=>skin=_skins.firstWhere((x)=>x.id==selected,orElse:()=>_skins.first));
 }
 Future<void> _startLiveStatus() async{
  try{
   await db.rpc('touch_ours_presence');
   await _loadPartnerLastSeen();
   final liveTopic=widget.spaceId!=null?'duo-space:${widget.spaceId}:live':'ours-direct:${widget.conversationId}:live';
   liveChannel=db.channel(liveTopic,opts:const RealtimeChannelConfig(private:true));
   liveChannel!
    .onPresenceSync((_){
     final state=liveChannel?.presenceState()??<SinglePresenceState>[];
     final online=state.any((client)=>client.presences.any((presence)=>presence.payload['user_id']?.toString()==widget.partnerId));
     if(mounted)setState(()=>partnerOnline=online);
     if(!online)_loadPartnerLastSeen();
    })
    .onBroadcast(event:'typing',callback:(payload){
     final raw=payload['payload']??payload;
     final data=raw is Map?Map<String,dynamic>.from(raw):<String,dynamic>{};
     if(data['user_id']?.toString()==widget.partnerId&&mounted)setState(()=>partnerTyping=data['typing']==true);
    })
    .subscribe((status,error)async{
     if(status==RealtimeSubscribeStatus.subscribed){
      await liveChannel?.track({'user_id':uid,'online_at':DateTime.now().toIso8601String()});
      await db.rpc('touch_ours_presence');
     }
    });
  }catch(_){}
 }
 Future<void> _loadPartnerLastSeen() async{
  try{
   final profile=await db.from('duo_profiles').select('last_seen_at').eq('user_id',widget.partnerId).maybeSingle();
   final seen=DateTime.tryParse(profile?['last_seen_at']?.toString()??'')?.toLocal();
   if(mounted)setState(()=>partnerLastSeen=seen);
  }catch(_){}
 }
 void _handleTyping(String value){
  final live=liveChannel;if(live==null)return;
  if(value.trim().isNotEmpty&&!typingSent){
   typingSent=true;
   unawaited(live.sendBroadcastMessage(event:'typing',payload:{'user_id':uid,'typing':true}).then<void>((_){}));
  }
  typingTimer?.cancel();
  typingTimer=Timer(const Duration(milliseconds:1300),(){
   typingSent=false;
   unawaited(live.sendBroadcastMessage(event:'typing',payload:{'user_id':uid,'typing':false}).then<void>((_){}));
  });
 }
 Future<void> _loadMessageFont() async {final prefs=await SharedPreferences.getInstance();final saved=prefs.getString('ours_message_font_${widget.conversationId}');final value=saved==null||saved=='Roboto'?'System':saved;if(value=='System'&&saved=='Roboto')await prefs.setString('ours_message_font_${widget.conversationId}','System');if(mounted)setState(()=>_messageFontFamily=value);}
 Future<void> _setMessageFont(String value) async {if(value!='System'&&!OursMessageFonts.names.contains(value))return;final prefs=await SharedPreferences.getInstance();await prefs.setString('ours_message_font_${widget.conversationId}',value);if(mounted)setState(()=>_messageFontFamily=value);}
 String _presenceLabel(){
  if(partnerTyping)return t('يكتب الآن…','Typing…');
  if(partnerOnline)return t('متصل الآن','Online now');
  if(partnerLastSeen==null)return t('غير متصل','Offline');
  final now=DateTime.now(),seen=partnerLastSeen!;
  final elapsed=now.difference(seen);
  if(elapsed.inMinutes<1)return t('آخر ظهور للتو','Last seen just now');
  if(elapsed.inMinutes<60)return t('آخر ظهور منذ ${elapsed.inMinutes} دقيقة','Last seen ${elapsed.inMinutes}m ago');
  if(elapsed.inHours<24)return t('آخر ظهور منذ ${elapsed.inHours} ساعة','Last seen ${elapsed.inHours}h ago');
  return t('آخر ظهور ${_oursDate(seen,true,withYear:false)}','Last seen ${_oursDate(seen,false,withYear:false)}');
 }
 Future<void> _chooseWallpaper() async {
  final result=await _openOursWallpaperStudio(
   context:context,
   skin:skin,
   t:t,
   currentPath:wallpaperPath,
   preferenceKey:'ours_direct_wallpaper_${widget.conversationId}',
   filePrefix:'ours_direct_${widget.conversationId}',
   currentOpacity:wallpaperOpacity,
   currentZoom:wallpaperZoom,
   currentRotation:wallpaperRotation,
   currentDim:wallpaperDim,
   currentOffsetX:wallpaperOffsetX,
   currentOffsetY:wallpaperOffsetY,
   previewMessages:messages,
   currentUserId:uid,
   partnerName:localPartnerName??widget.partnerName,
  );
  if(result==null)return;
  if(mounted)setState((){
   wallpaperPath=result['path'] as String?;
   wallpaperOpacity=(result['opacity'] as num).toDouble();
   wallpaperZoom=(result['zoom'] as num).toDouble();
   wallpaperRotation=(result['rotation'] as num).toDouble();
   wallpaperDim=(result['dim'] as num).toDouble();
   wallpaperOffsetX=(result['offset_x'] as num).toDouble();
   wallpaperOffsetY=(result['offset_y'] as num).toDouble();
  });
  try{final event=await _publishSharedWallpaper(result);if(mounted&&!messages.any((m)=>m['id']?.toString()==event['id']?.toString()))setState((){messages.add(event);messages.sort(_compareMessages);});await _persistChatCache();_bottom();}catch(e){_show(t('تعذر مشاركة الخلفية مع الطرف الآخر: $e','Could not share wallpaper: $e'));return;}
 }
 Widget _wallpaperSliderLabel(String label,String value)=>Row(children:[
  Expanded(child:Text(label,style:TextStyle(color:skin.accent,fontWeight:FontWeight.w700))),
  Text(value,style:TextStyle(color:skin.accent)),
 ]);
 String get _chatCacheKey=>'ours_chat_cache_${uid}_${widget.conversationId}';
 String get _outboxKey=>'ours_chat_outbox_${uid}_${widget.conversationId}';
 String get _hiddenCacheKey=>'${_chatCacheKey}_hidden_ids';
 Future<void> _persistChatCache() async{
  try{
   final prefs=await SharedPreferences.getInstance();
   final safe=messages.where((m)=>!['view_once','view_twice'].contains(m['message_type'])).map((m)=>Map<String,dynamic>.from(m)).toList();
   await prefs.setString(_chatCacheKey,jsonEncode(safe));
   await prefs.setString(_hiddenCacheKey,jsonEncode(hiddenIds.toList()));
  }catch(_){}
 }
 Future<List<Map<String,dynamic>>> _readOutbox() async{
  final prefs=await SharedPreferences.getInstance();
  final raw=prefs.getString(_outboxKey);if(raw==null||raw.isEmpty)return [];
  try{return (jsonDecode(raw) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();}
  catch(_){return [];}
 }
 Future<void> _writeOutbox(List<Map<String,dynamic>> items) async{
  final prefs=await SharedPreferences.getInstance();
  if(items.isEmpty){await prefs.remove(_outboxKey);return;}
  await prefs.setString(_outboxKey,jsonEncode(items));
 }
 Future<void> _queueTextMessage(String body,String? replyId,{String? messageId,String? createdAt}) async{
  final random=math.Random.secure();
  final bytes=List<int>.generate(16,(_)=>random.nextInt(256));
  bytes[6]=(bytes[6]&0x0f)|0x40;bytes[8]=(bytes[8]&0x3f)|0x80;
  final hex=bytes.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();
  final generatedId='${hex.substring(0,8)}-${hex.substring(8,12)}-${hex.substring(12,16)}-${hex.substring(16,20)}-${hex.substring(20)}';
  final id=messageId??generatedId;
  final created=createdAt??DateTime.now().toUtc().toIso8601String();
  final row=<String,dynamic>{'id':id,'conversation_id':widget.conversationId,'sender_id':uid,'body':body,'message_type':'text','reply_to':replyId,'created_at':created,'local_pending':true};
  final queue=await _readOutbox();if(!queue.any((item)=>item['id'].toString()==id))queue.add(row);await _writeOutbox(queue);
  if(!mounted)return;
  final existing=messages.indexWhere((m)=>m['id'].toString()==id);
  if(existing>=0){setState(()=>messages[existing]=row);}else{setState(()=>messages.add(row));}
  messages.sort(_compareMessages);await _persistChatCache();_bottom();
 }
 Future<void> _syncPendingText() async{
  if(_syncingOutbox||!mounted||!OursOfflineService.hasNetworkInterface.value)return;
  _syncingOutbox=true;
  try{
   final queue=await _readOutbox();if(queue.isEmpty)return;
   final remaining=<Map<String,dynamic>>[];
   for(var i=0;i<queue.length;i++){
    final item=queue[i];
    try{
     final payload=Map<String,dynamic>.from(item)..remove('local_pending');
     await db.from('duo_direct_messages').upsert(payload,onConflict:'id',ignoreDuplicates:true);
     if(mounted){
      final index=messages.indexWhere((m)=>m['id'].toString()==item['id'].toString());
      if(index>=0){final saved=Map<String,dynamic>.from(item)..remove('local_pending');setState(()=>messages[index]=saved);}
     }
    }catch(_){
     // Keep this message and every later message queued to preserve send order.
     remaining.addAll(queue.skip(i));
     break;
    }
   }
   await _writeOutbox(remaining);await _persistChatCache();
  }finally{_syncingOutbox=false;}
 }
 Future<void> _load() async{
  List<Map<String,dynamic>> cachedRows=<Map<String,dynamic>>[];
  List<Map<String,dynamic>> queued=<Map<String,dynamic>>[];
  List<Map<String,dynamic>> queuedMedia=<Map<String,dynamic>>[];
  try{
   final prefs=await SharedPreferences.getInstance();
   final cached=prefs.getString(_chatCacheKey);
   if(cached!=null){
    try{cachedRows=(jsonDecode(cached) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();}
    catch(_){cachedRows=<Map<String,dynamic>>[];}
   }
   final hiddenCached=prefs.getString(_hiddenCacheKey);
   if(hiddenCached!=null){
    try{hiddenIds..clear()..addAll((jsonDecode(hiddenCached) as List).map((e)=>e.toString()));}
    catch(_){hiddenIds.clear();}
   }
   queued=await _readOutbox();
   queuedMedia=await _readMediaOutbox();
   // With no network interface, render the last complete local snapshot and
   // pending work immediately. Never wait for a database timeout.
   if(!OursOfflineService.hasNetworkInterface.value){
    final fallback=<String,Map<String,dynamic>>{};
    for(final row in cachedRows){if(!hiddenIds.contains(row['id'].toString()))fallback[row['id'].toString()]=row;}
    for(final row in queued){if(!hiddenIds.contains(row['id'].toString()))fallback[row['id'].toString()]=row;}
    for(final item in queuedMedia){
     final id=item['id'].toString(),localPath=item['local_file_path']?.toString()??'';
     if(hiddenIds.contains(id)||localPath.isEmpty||!await File(localPath).exists())continue;
     fallback[id]={...item,'body':localPath,'local_pending':true,'local_pending_media':true};
    }
    if(mounted)setState((){messages..clear()..addAll(fallback.values);messages.sort(_compareMessages);loading=false;});
    _bottom();
    return;
   }

   // Resolve server-side hides before showing a cached row. This prevents a
   // deleted-for-me message from briefly flashing back into the conversation.
   final hidden=await db.from('ours_direct_message_hides').select('message_id').eq('user_id',uid).timeout(const Duration(seconds:6));
   hiddenIds..clear()..addAll(hidden.map((r)=>r['message_id'].toString()));
   await prefs.setString(_hiddenCacheKey,jsonEncode(hiddenIds.toList()));
   final rows=await db.from('duo_direct_messages').select().eq('conversation_id',widget.conversationId).order('created_at',ascending:true).timeout(const Duration(seconds:8));
   final ordered=List<Map<String,dynamic>>.from(rows).where((m)=>!hiddenIds.contains(m['id'].toString())).toList()..sort(_compareMessages);
   final merged=<String,Map<String,dynamic>>{};
   for(final row in ordered){merged[row['id'].toString()]=row;}
   for(final row in queued){if(!hiddenIds.contains(row['id'].toString()))merged[row['id'].toString()]=row;}
   for(final item in queuedMedia){
    final id=item['id'].toString(),localPath=item['local_file_path']?.toString()??'';
    if(hiddenIds.contains(id)||localPath.isEmpty||!await File(localPath).exists())continue;
    merged[id]={...item,'body':localPath,'local_pending':true,'local_pending_media':true};
   }
   if(!mounted)return;
   setState((){messages..clear()..addAll(merged.values);messages.sort(_compareMessages);loading=false;});
   await _persistChatCache();
   await _syncPendingText();
   await _syncPendingMedia();
   await _cacheRecentMedia();
   try{final pins=await db.from('ours_direct_message_pins').select('message_id').eq('user_id',uid).eq('conversation_id',widget.conversationId);if(mounted)setState(()=>pinnedMessageIds..clear()..addAll(pins.map((r)=>r['message_id'].toString())));}catch(_){}
   await _loadReactions();
   try{await db.rpc('mark_ours_direct_messages_read',params:{'p_conversation_id':widget.conversationId});}catch(_){}
   _bottom();
  }catch(_){
   final fallback=<String,Map<String,dynamic>>{};
   for(final row in cachedRows){if(!hiddenIds.contains(row['id'].toString()))fallback[row['id'].toString()]=row;}
   for(final row in queued){if(!hiddenIds.contains(row['id'].toString()))fallback[row['id'].toString()]=row;}
   for(final item in queuedMedia){
    final id=item['id'].toString(),localPath=item['local_file_path']?.toString()??'';
    if(hiddenIds.contains(id)||localPath.isEmpty||!await File(localPath).exists())continue;
    fallback[id]={...item,'body':localPath,'local_pending':true,'local_pending_media':true};
   }
   if(mounted){
    setState((){messages..clear()..addAll(fallback.values);messages.sort(_compareMessages);loading=false;});
    _bottom();
    if(messages.isEmpty)_show(t('لا توجد رسائل محفوظة على هذا الجهاز بعد.','No messages have been saved on this device yet.'));
   }
  }
 }
 Future<void> _refreshMessages() async{
  try{
   final rows=await db.from('duo_direct_messages').select().eq('conversation_id',widget.conversationId).order('created_at',ascending:true).timeout(const Duration(seconds:10));
   if(!mounted)return;
   final merged=<String,Map<String,dynamic>>{for(final row in messages)row['id'].toString():Map<String,dynamic>.from(row)};
   for(final raw in rows){final row=Map<String,dynamic>.from(raw),id=row['id'].toString();if(!hiddenIds.contains(id)){final previous=merged[id];if(previous!=null&&previous['local_file_path']!=null&&previous['local_file_path'].toString().isNotEmpty)row['local_file_path']=previous['local_file_path'];merged[id]=row;}}
   final pending=await _readOutbox();
   for(final row in pending){if(!hiddenIds.contains(row['id'].toString()))merged[row['id'].toString()]=row;}
   if(!mounted)return;
   setState((){messages..clear()..addAll(merged.values)..sort(_compareMessages);});
   await _persistChatCache();
  }catch(_){/* Keep the last known conversation on transient network failures. */}
 }
 void _listen(){
  final filter=PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'conversation_id',value:widget.conversationId);
  channel=db.channel('ours-direct-'+widget.conversationId)
   .onPostgresChanges(event:PostgresChangeEvent.insert,schema:'public',table:'duo_direct_messages',filter:filter,callback:(p){
     final row=Map<String,dynamic>.from(p.newRecord);final id=row['id']?.toString();if(!mounted||id==null||hiddenIds.contains(id))return;final index=messages.indexWhere((m)=>m['id'].toString()==id);setState((){if(index>=0){final previous=messages[index];final merged=<String,dynamic>{...previous,...row};if((row['local_file_path']==null||row['local_file_path'].toString().isEmpty)&&previous['local_file_path']!=null)merged['local_file_path']=previous['local_file_path'];messages[index]=merged;}else{messages.add(row);}messages.sort(_compareMessages);});unawaited(_persistChatCache());_bottom();
     if(row['sender_id']?.toString()!=uid){db.rpc('mark_ours_direct_messages_read',params:{'p_conversation_id':widget.conversationId});}
    })
    .onPostgresChanges(event:PostgresChangeEvent.delete,schema:'public',table:'duo_direct_messages',callback:(p){
    final id=p.oldRecord['id']?.toString();if(!mounted||id==null)return;
    unawaited(db.from('ours_direct_message_pins').delete().eq('message_id',id));
    setState((){messages.removeWhere((m)=>m['id'].toString()==id);pinnedMessageIds.remove(id);});
    _persistChatCache();
   })
   .onPostgresChanges(event:PostgresChangeEvent.update,schema:'public',table:'duo_direct_messages',filter:filter,callback:(p){
     final row=Map<String,dynamic>.from(p.newRecord);if(!mounted)return;final index=messages.indexWhere((m)=>m['id'].toString()==row['id'].toString());if(index>=0)setState((){final previous=messages[index];final merged=<String,dynamic>{...previous,...row};if((row['local_file_path']==null||row['local_file_path'].toString().isEmpty)&&previous['local_file_path']!=null)merged['local_file_path']=previous['local_file_path'];messages[index]=merged;});unawaited(_persistChatCache());
    })
    .onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'ours_direct_message_reactions',filter:filter,callback:(p){unawaited(_loadReactions());})
   .subscribe((status,error){if(status==RealtimeSubscribeStatus.subscribed)unawaited(_refreshMessages());});
 }
 int _compareMessages(Map<String,dynamic> a,Map<String,dynamic> b){
  final at=DateTime.tryParse(a['created_at']?.toString()??'')??DateTime.fromMillisecondsSinceEpoch(0);
  final bt=DateTime.tryParse(b['created_at']?.toString()??'')??DateTime.fromMillisecondsSinceEpoch(0);
  final byTime=at.compareTo(bt);if(byTime!=0)return byTime;
  return (a['id']?.toString()??'').compareTo(b['id']?.toString()??'');
 }
 void _bottom()=>WidgetsBinding.instance.addPostFrameCallback((_){if(scroll.hasClients)scroll.animateTo(scroll.position.maxScrollExtent,duration:const Duration(milliseconds:220),curve:Curves.easeOut);});
 void _show(String s){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}
 Future<void> _sendText() async{
  final text=input.text.trim();if(text.isEmpty||sending)return;
  final replyId=replyTo?['id']?.toString();
  final random=math.Random.secure(),bytes=List<int>.generate(16,(_)=>random.nextInt(256));
  bytes[6]=(bytes[6]&0x0f)|0x40;bytes[8]=(bytes[8]&0x3f)|0x80;
  final hex=bytes.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();
  final id='${hex.substring(0,8)}-${hex.substring(8,12)}-${hex.substring(12,16)}-${hex.substring(16,20)}-${hex.substring(20)}';
  final created=DateTime.now().toUtc().toIso8601String();
  final payload=<String,dynamic>{'id':id,'conversation_id':widget.conversationId,'sender_id':uid,'body':text,'message_type':'text','reply_to':replyId,'created_at':created};
  if(mounted){setState(()=>messages.add({...payload,'local_pending':true}));messages.sort(_compareMessages);_bottom();}
  setState(()=>sending=true);
  try{
   await db.from('duo_direct_messages').upsert(payload,onConflict:'id',ignoreDuplicates:true);
   if(mounted){
    final existing=messages.indexWhere((m)=>m['id'].toString()==id);
    if(existing<0){setState(()=>messages.add(Map<String,dynamic>.from(payload)));}
    else{setState(()=>messages[existing]=Map<String,dynamic>.from(payload));}
    messages.sort(_compareMessages);
    input.clear();setState(()=>replyTo=null);
    await _persistChatCache();_bottom();
   }
  }catch(e){
   try{await _queueTextMessage(text,replyId,messageId:id,createdAt:created);input.clear();if(mounted)setState(()=>replyTo=null);_show(t('حُفظت الرسالة محليًا وستُرسل عند عودة الاتصال','Message saved on this device and will send when connection returns'));}
   catch(_){if(mounted)setState(()=>messages.removeWhere((m)=>m['id'].toString()==id));_show(t('تعذر إرسال الرسالة أو حفظها محليًا','Could not send or save this message locally'));}
  }finally{if(mounted)setState(()=>sending=false);}
 }
 String _mime(String name){
  const types={'jpg':'image/jpeg','jpeg':'image/jpeg','png':'image/png','webp':'image/gif','gif':'image/gif','mp4':'video/mp4','m4v':'video/x-m4v','mov':'video/quicktime','webm':'video/webm','m4a':'audio/mp4','aac':'audio/aac','mp3':'audio/mpeg','ogg':'audio/ogg','pdf':'application/pdf','txt':'text/plain','csv':'text/csv','doc':'application/msword','docx':'application/vnd.openxmlformats-officedocument.wordprocessingml.document','xls':'application/vnd.ms-excel','xlsx':'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet','ppt':'application/vnd.ms-powerpoint','pptx':'application/vnd.openxmlformats-officedocument.presentationml.presentation','zip':'application/zip'};
  return types[name.split('.').last.toLowerCase()]??'';
 }
 String get _mediaOutboxKey=>'ours_chat_media_outbox_${uid}_${widget.conversationId}';
 String get _mediaCacheDirKey=>'ours_chat_media_cache_${uid}_${widget.conversationId}';
 Future<List<Map<String,dynamic>>> _readMediaOutbox() async{
  try{final p=await SharedPreferences.getInstance();final raw=p.getString(_mediaOutboxKey);if(raw==null)return [];return (jsonDecode(raw) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();}catch(_){return [];}
 }
 Future<void> _writeMediaOutbox(List<Map<String,dynamic>> items) async{
  final p=await SharedPreferences.getInstance();if(items.isEmpty){await p.remove(_mediaOutboxKey);return;}await p.setString(_mediaOutboxKey,jsonEncode(items));
 }
 String _newLocalMessageId(){
  final random=math.Random.secure();final b=List<int>.generate(16,(_)=>random.nextInt(256));b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;final h=b.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();return '${h.substring(0,8)}-${h.substring(8,12)}-${h.substring(12,16)}-${h.substring(16,20)}-${h.substring(20)}';
 }
 Future<void> _queueMedia(Uint8List bytes,String name,String type,{int? maxViews,String? messageId,String? createdAt}) async{
  final root=await getApplicationSupportDirectory();final dir=Directory('${root.path}/ours_media_outbox/${widget.conversationId}');
  await dir.create(recursive:true);final id=messageId??_newLocalMessageId();final safe=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');
  final local=File('${dir.path}/${id}_${safe}');await local.writeAsBytes(bytes,flush:true);
  final now=createdAt??DateTime.now().toUtc().toIso8601String();final item=<String,dynamic>{'id':id,'conversation_id':widget.conversationId,'sender_id':uid,'message_type':type,'file_name':name,'file_size':bytes.length,'mime_type':_mime(name),'max_views':maxViews??1,'created_at':now,'local_file_path':local.path};
  final queue=await _readMediaOutbox();queue.removeWhere((entry)=>entry['id'].toString()==id);queue.add(item);await _writeMediaOutbox(queue);
  if(!mounted)return;final row=<String,dynamic>{...item,'body':local.path,'local_pending':true,'local_pending_media':true};final index=messages.indexWhere((m)=>m['id'].toString()==id);setState((){if(index>=0){messages[index]=row;}else{messages.add(row);}});messages.sort(_compareMessages);await _persistChatCache();
  _show(t('حُفظ المرفق وسيُرسل تلقائيًا عند عودة الاتصال','Attachment saved and will send automatically when connection returns'));
 }
 Future<void> _syncPendingMedia() async{
  if(_syncingPendingMedia||!mounted||!OursOfflineService.hasNetworkInterface.value)return;
  _syncingPendingMedia=true;
  try{
  final queue=await _readMediaOutbox();if(queue.isEmpty)return;
  final remaining=<Map<String,dynamic>>[];
  for(var i=0;i<queue.length;i++){
   final item=queue[i];final localPath=item['local_file_path']?.toString()??'';
   try{
    final file=File(localPath);if(!await file.exists())throw Exception('Queued attachment missing');
    final name=(item['file_name']??file.uri.pathSegments.last).toString();final safe=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');
    final remotePath='${widget.conversationId}/${uid}/${item['id']}_${safe}';
    await db.storage.from(_bucket).upload(remotePath,file,fileOptions:FileOptions(contentType:(item['mime_type']??_mime(name)).toString(),upsert:true,cacheControl:'3600'));
    final payload=<String,dynamic>{'id':item['id'],'conversation_id':widget.conversationId,'sender_id':uid,'body':remotePath,'message_type':item['message_type'],'file_name':name,'file_size':item['file_size'],'mime_type':item['mime_type'],'max_views':item['max_views'],'created_at':item['created_at']};
    await db.from('duo_direct_messages').upsert(payload,onConflict:'id',ignoreDuplicates:true);
    final root=await getApplicationSupportDirectory();
    final cacheDir=Directory('${root.path}/ours_media_cache/${widget.conversationId}');
    await cacheDir.create(recursive:true);
    final cached=await file.copy('${cacheDir.path}/${item['id']}_${safe}');
    if(await file.exists())await file.delete();
    final index=messages.indexWhere((m)=>m['id'].toString()==item['id'].toString());
    if(index>=0){final row=<String,dynamic>{...payload,'local_file_path':cached.path};if(mounted)setState(()=>messages[index]=row);}
   }catch(_){remaining.addAll(queue.skip(i));break;}
  }
  await _writeMediaOutbox(remaining);await _persistChatCache();
  }finally{_syncingPendingMedia=false;}
 }
 Future<File?> _cachedMediaFile(String path) async{
  if(path.isEmpty||path=='[viewed]')return null;
  try{
   final root=await getApplicationSupportDirectory();final dir=Directory('${root.path}/ours_media_cache/${widget.conversationId}');await dir.create(recursive:true);
   final safe=path.split('/').last.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');final file=File('${dir.path}/${safe}');
   if(await file.exists()&&await file.length()>0)return file;
   final url=await _signed(path);final client=HttpClient();
   try{final req=await client.getUrl(Uri.parse(url));final res=await req.close();if(res.statusCode<200||res.statusCode>=300)return null;
    final sink=file.openWrite();await res.pipe(sink);await sink.flush();await sink.close();
   }finally{client.close();}
   if(await file.exists()&&await file.length()>0)return file;
  }catch(_){}
  return null;
 }
 Future<void> _uploadVideoFile(File source,String name,String type,{int? maxViews}) async{
  if(!await source.exists()){_show(t('ملف الفيديو غير موجود','Video file is missing'));return;}
  final size=await source.length(),mime=_mime(name);
  if(size<=0||size>100*1024*1024){_show(size<=0?t('ملف الفيديو فارغ','Video file is empty'):t('الحد الأقصى 100 ميجابايت','Maximum size is 100 MB'));return;}
  if(!mime.startsWith('video/')){_show(t('صيغة الفيديو غير مدعومة','Unsupported video format'));return;}
  if(mounted)setState(()=>uploading=true);
  final safe=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_'),id=_newLocalMessageId(),createdAt=DateTime.now().toUtc().toIso8601String();
  final remotePath='${widget.conversationId}/${uid}/${id}_${safe}';
  File? localPreview;var optimisticAdded=false;
  try{
   final root=await getApplicationSupportDirectory(),dir=Directory('${root.path}/ours_media_cache/${widget.conversationId}');
   await dir.create(recursive:true);localPreview=await source.copy('${dir.path}/${id}_${safe}');
   final optimistic=<String,dynamic>{'id':id,'conversation_id':widget.conversationId,'sender_id':uid,'body':remotePath,'message_type':type,'max_views':maxViews??1,'file_name':name,'file_size':size,'mime_type':mime,'created_at':createdAt,'local_file_path':localPreview.path,'local_pending':true};
   if(mounted){setState(()=>messages.add(optimistic));messages.sort(_compareMessages);optimisticAdded=true;_bottom();}
   await db.storage.from(_bucket).upload(remotePath,source,fileOptions:FileOptions(contentType:mime,upsert:false,cacheControl:'3600'));
   final payload=<String,dynamic>{'id':id,'conversation_id':widget.conversationId,'sender_id':uid,'body':remotePath,'message_type':type,'max_views':maxViews??1,'file_name':name,'file_size':size,'mime_type':mime,'created_at':createdAt};
   try{await db.from('duo_direct_messages').insert(payload);}catch(_){await db.storage.from(_bucket).remove([remotePath]);rethrow;}
   if(optimisticAdded&&mounted){final index=messages.indexWhere((m)=>m['id'].toString()==id);if(index>=0){setState(()=>messages[index]={...payload,'local_file_path':localPreview!.path});await _persistChatCache();}}
  }catch(e){
   try{await _queueMedia(await source.readAsBytes(),name,type,maxViews:maxViews,messageId:id,createdAt:createdAt);}catch(queueError){_show(t('تعذر إرسال الفيديو أو حفظه محليًا: $queueError','Could not send or save video locally: $queueError'));}finally{if(localPreview!=null&&await localPreview.exists())await localPreview.delete();}
  }finally{if(mounted)setState(()=>uploading=false);}
 }
 Future<void> _upload(Uint8List bytes,String name,String type,{int? maxViews,bool showUploading=true}) async{
  if(bytes.isEmpty)return;
  if(bytes.length>100*1024*1024){_show(t('الحد الأقصى 100 ميجابايت','Maximum size is 100 MB'));return;}
  final mime=_mime(name);
  if(mime.isEmpty){_show(t('نوع الملف غير مدعوم','Unsupported file type'));return;}
  if(showUploading&&mounted)setState(()=>uploading=true);
  final safe=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');
  final id=_newLocalMessageId();
  final createdAt=DateTime.now().toUtc().toIso8601String();
  final remotePath='${widget.conversationId}/${uid}/${id}_${safe}';
  File? localPreview;
  var optimisticAdded=false;
  try{
   {
    final root=await getApplicationSupportDirectory();
    final dir=Directory('${root.path}/ours_media_cache/${widget.conversationId}');
    await dir.create(recursive:true);
    localPreview=File('${dir.path}/${id}_${safe}');
    await localPreview.writeAsBytes(bytes,flush:true);
    final optimistic=<String,dynamic>{
     'id':id,'conversation_id':widget.conversationId,'sender_id':uid,
     'body':remotePath,'message_type':type,'max_views':maxViews??1,
     'file_name':name,'file_size':bytes.length,'mime_type':mime,
     'created_at':createdAt,'local_file_path':localPreview.path,'local_pending':true,
    };
    if(mounted){setState(()=>messages.add(optimistic));messages.sort(_compareMessages);optimisticAdded=true;_bottom();}
   }
   await db.storage.from(_bucket).uploadBinary(remotePath,bytes,fileOptions:FileOptions(contentType:mime,upsert:false,cacheControl:'3600'));
   final payload=<String,dynamic>{
    'id':id,'conversation_id':widget.conversationId,'sender_id':uid,
    'body':remotePath,'message_type':type,'max_views':maxViews??1,
    'file_name':name,'file_size':bytes.length,'mime_type':mime,'created_at':createdAt,
   };
   try{await db.from('duo_direct_messages').insert(payload);}
   catch(_){await db.storage.from(_bucket).remove([remotePath]);rethrow;}
   if(optimisticAdded&&mounted){
    final index=messages.indexWhere((m)=>m['id'].toString()==id);
    if(index>=0){final delivered=<String,dynamic>{...payload,'local_file_path':localPreview!.path};setState(()=>messages[index]=delivered);await _persistChatCache();}
   }
  }catch(e){
   try{await _queueMedia(bytes,name,type,maxViews:maxViews,messageId:id,createdAt:createdAt);}catch(queueError){_show(t('تعذر حفظ المرفق محليًا: $queueError','Could not save attachment locally: $queueError'));}
  }finally{
   if(mounted&&showUploading)setState(()=>uploading=false);
  }
 }
 Future<Uint8List> _renderEditedImage(Uint8List bytes,int filter,double crop,List<List<Offset>> strokes) async{
  final codec=await ui.instantiateImageCodec(bytes);final frame=await codec.getNextFrame();final source=frame.image;
  final recorder=ui.PictureRecorder();final canvas=Canvas(recorder);
  final w=source.width.toDouble(),h=source.height.toDouble(),sw=w/crop,sh=h/crop;
  final src=Rect.fromLTWH((w-sw)/2,(h-sh)/2,sw,sh),dst=Rect.fromLTWH(0,0,w,h);
  const matrices=<List<double>>[
   <double>[1,0,0,0,0,0,1,0,0,0,0,0,1,0,0,0,0,0,1,0],
   <double>[.393,.769,.189,0,0,.349,.686,.168,0,0,.272,.534,.131,0,0,0,0,0,1,0],
   <double>[.85,0,0,0,18,0,.94,0,0,8,0,0,1.12,0,18,0,0,0,1,0],
   <double>[1.15,0,0,0,8,0,1.15,0,0,8,0,0,1.15,0,8,0,0,0,1,0],
   <double>[1.08,0,0,0,0,0,.92,0,0,4,0,0,.82,0,12,0,0,0,1,0],
   <double>[.9,0,0,0,18,0,.9,0,0,12,0,0,.9,0,6,0,0,0,1,0],
   <double>[1.12,0,0,0,0,0,1.02,0,0,0,0,0,.92,0,0,0,0,0,1,0],
   <double>[.95,.05,0,0,0,.02,1.04,.02,0,0,0,.03,1.1,0,0,0,0,0,1,0],
   <double>[1.08,.02,0,0,8,0,1.02,.01,0,4,0,0,.88,0,8,0,0,0,1,0],
   <double>[.72,.18,.08,0,12,.12,.82,.08,0,8,.04,.08,.72,0,18,0,0,0,1,0],
   <double>[.92,.08,0,0,4,.04,.94,.02,0,2,0,.03,1.08,0,8,0,0,0,1,0],
   <double>[.82,.12,.04,0,0,.08,.9,.06,0,4,.02,.06,1.08,0,10,0,0,0,1,0],
   <double>[.88,.04,.02,0,0,.02,.92,.04,0,8,.02,.04,1.12,0,14,0,0,0,1,0],
   <double>[.72,.12,.08,0,0,.08,.82,.1,0,6,.04,.1,1.02,0,12,0,0,0,1,0],
   <double>[.9,.08,.02,0,10,.02,.88,.04,0,2,.02,.06,.82,0,0,0,0,0,1,0],
  ];
  canvas.drawImageRect(source,src,dst,Paint()..filterQuality=FilterQuality.high..colorFilter=ColorFilter.matrix(matrices[filter.clamp(0,14).toInt()]));
  for(final stroke in strokes){if(stroke.length<2)continue;final path=Path()..moveTo(stroke.first.dx*w,stroke.first.dy*h);for(final point in stroke.skip(1)){path.lineTo(point.dx*w,point.dy*h);}canvas.drawPath(path,Paint()..color=const Color(0xFFFFD66B)..strokeWidth=(w/260).clamp(4,16).toDouble()..strokeCap=StrokeCap.round..style=PaintingStyle.stroke);}
  final picture=recorder.endRecording();final image=await picture.toImage(source.width,source.height);final data=await image.toByteData(format:ui.ImageByteFormat.png);
  source.dispose();image.dispose();picture.dispose();codec.dispose();if(data==null)throw Exception('Image export failed');return data.buffer.asUint8List();
 }
 Future<String?> _previewMedia({required Uint8List bytes,required String name,required bool video}) async{
  var mode='normal',filter=0;var crop=1.0;var drawing=false;var hd=true;var showOriginal=false;var strokes=<List<Offset>>[];var activeStroke=<Offset>[];
  _editedPreviewBytes=null;
  return await showDialog<String>(context:context,barrierDismissible:false,builder:(ctx)=>StatefulBuilder(builder:(ctx,setEditor)=>Dialog(
   backgroundColor:Colors.black,insetPadding:EdgeInsets.zero,child:SizedBox.expand(child:SafeArea(child:Column(children:[
    Padding(padding:const EdgeInsets.fromLTRB(14,8,8,8),child:Row(children:[Icon(Icons.auto_awesome_rounded,color:skin.accent),const SizedBox(width:9),Expanded(child:Text(t('استوديو معاينة الوسائط','Media preview studio'),style:TextStyle(color:skin.accent,fontSize:17,fontWeight:FontWeight.w900))),IconButton(onPressed:()=>Navigator.pop(ctx,null),icon:const Icon(Icons.close,color:Colors.white))])),
    Expanded(child:Center(child:video?Container(width:double.infinity,margin:const EdgeInsets.all(16),decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(22)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(Icons.video_file_rounded,color:skin.accent,size:72),Text(name,style:TextStyle(color:skin.accent),maxLines:2,overflow:TextOverflow.ellipsis)])):LayoutBuilder(builder:(context,constraints)=>GestureDetector(
     onPanStart:drawing?(d)=>setEditor(()=>activeStroke=[Offset((d.localPosition.dx/constraints.maxWidth).clamp(0,1).toDouble(),(d.localPosition.dy/constraints.maxHeight).clamp(0,1).toDouble())]):null,
     onPanUpdate:drawing?(d)=>setEditor(()=>activeStroke.add(Offset((d.localPosition.dx/constraints.maxWidth).clamp(0,1),(d.localPosition.dy/constraints.maxHeight).clamp(0,1)))):null,
     onPanEnd:drawing?(_)=>setEditor((){if(activeStroke.isNotEmpty)strokes.add(List<Offset>.from(activeStroke));activeStroke=[];}):null,
     child:Stack(fit:StackFit.expand,children:[
      Center(child:Transform.scale(scale:crop,child:ColorFiltered(colorFilter:showOriginal?const ColorFilter.mode(Colors.transparent,BlendMode.dst):const [ColorFilter.mode(Colors.transparent,BlendMode.dst),ColorFilter.matrix(<double>[.393,.769,.189,0,0,.349,.686,.168,0,0,.272,.534,.131,0,0,0,0,0,1,0]),ColorFilter.matrix(<double>[.85,0,0,0,18,0,.94,0,0,8,0,0,1.12,0,18,0,0,0,1,0]),ColorFilter.matrix(<double>[1.15,0,0,0,8,0,1.15,0,0,8,0,0,1.15,0,8,0,0,0,1,0]),ColorFilter.matrix(<double>[1.08,0,0,0,0,0,.92,0,0,4,0,0,.82,0,12,0,0,0,1,0]),ColorFilter.matrix(<double>[.9,0,0,0,18,0,.9,0,0,12,0,0,.9,0,6,0,0,0,1,0]),ColorFilter.matrix(<double>[1.12,0,0,0,0,0,1.02,0,0,0,0,0,.92,0,0,0,0,0,1,0]),ColorFilter.matrix(<double>[.95,.05,0,0,0,.02,1.04,.02,0,0,0,.03,1.1,0,0,0,0,0,1,0]),ColorFilter.matrix(<double>[1.08,.02,0,0,8,0,1.02,.01,0,4,0,0,.88,0,8,0,0,0,1,0]),ColorFilter.matrix(<double>[.72,.18,.08,0,12,.12,.82,.08,0,8,.04,.08,.72,0,18,0,0,0,1,0]),ColorFilter.matrix(<double>[.92,.08,0,0,4,.04,.94,.02,0,2,0,.03,1.08,0,8,0,0,0,1,0]),ColorFilter.matrix(<double>[.82,.12,.04,0,0,.08,.9,.06,0,4,.02,.06,1.08,0,10,0,0,0,1,0]),ColorFilter.matrix(<double>[.88,.04,.02,0,0,.02,.92,.04,0,8,.02,.04,1.12,0,14,0,0,0,1,0]),ColorFilter.matrix(<double>[.72,.12,.08,0,0,.08,.82,.1,0,6,.04,.1,1.02,0,12,0,0,0,1,0]),ColorFilter.matrix(<double>[.9,.08,.02,0,10,.02,.88,.04,0,2,.02,.06,.82,0,0,0,0,0,1,0])][filter],child:Image.memory(bytes,fit:BoxFit.contain,width:constraints.maxWidth,height:constraints.maxHeight)))),
      CustomPaint(painter:_PreviewStrokePainter([...strokes,if(activeStroke.isNotEmpty)activeStroke])),
     ])
    )))),
    if(!video)Container(padding:const EdgeInsets.fromLTRB(14,10,14,12),decoration:BoxDecoration(color:const Color(0xFF171326),border:Border(top:BorderSide(color:skin.accent.withValues(alpha:.22)))),child:Column(mainAxisSize:MainAxisSize.min,children:[
     Row(children:[
      _previewTool(t('قص','Crop'),Icons.crop_rounded,crop>1.01,()=>setEditor(()=>crop=crop>=1.8?1.0:crop+.2)),
      _previewTool(t('رسم','Draw'),Icons.draw_rounded,drawing,()=>setEditor(()=>drawing=!drawing)),
      _previewTool(t('الفلاتر','Filters'),Icons.filter_vintage_rounded,filter!=0,()=>setEditor(()=>filter=(filter+1)%15)),
      _previewTool('HD',Icons.hd_rounded,hd,()=>setEditor(()=>hd=!hd))
     ]),
     const SizedBox(height:6),Row(children:[
      Expanded(child:Text(t('المعاينة','Preview'),style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w700))),
      TextButton.icon(onPressed:()=>setEditor(()=>showOriginal=!showOriginal),icon:Icon(showOriginal?Icons.auto_awesome:Icons.compare,color:skin.accent,size:16),label:Text(showOriginal?t('عرض التعديلات','Show edits'):t('قبل / بعد','Before / after'),style:TextStyle(color:skin.accent,fontSize:10))),
      IconButton(onPressed:()=>setEditor(()=>strokes.isEmpty?null:strokes.removeLast()),tooltip:t('تراجع عن آخر خط','Undo last stroke'),icon:Icon(Icons.undo_rounded,color:skin.accent)),
      IconButton(onPressed:()=>setEditor(()=>strokes.clear()),tooltip:t('مسح الرسم','Clear drawing'),icon:Icon(Icons.delete_outline_rounded,color:skin.accent)),
     ]),
     const SizedBox(height:8),Row(children:[Expanded(child:Text(hd?t('الجودة الأصلية · دون ضغط إضافي','Original quality · no extra compression'):t('جودة متوازنة · حجم أقل','Balanced quality · smaller size'),style:TextStyle(color:skin.accent,fontSize:11))),Text(t('فلتر '+(filter+1).toString()+' / 15','Filter '+(filter+1).toString()+' / 15'),style:TextStyle(color:skin.accent,fontSize:10)),IconButton(onPressed:()=>setEditor((){filter=0;crop=1;drawing=false;strokes.clear();activeStroke.clear();}),icon:Icon(Icons.restart_alt_rounded,color:skin.accent))]),
     Wrap(spacing:7,children:[
      ChoiceChip(label:Text(t('عادية','Normal')),selected:mode=='normal',onSelected:(_)=>setEditor(()=>mode='normal')),
      ChoiceChip(label:Text(t('مرة واحدة','Once')),selected:mode=='once',onSelected:(_)=>setEditor(()=>mode='once')),
      ChoiceChip(label:Text(t('مرتين','Twice')),selected:mode=='twice',onSelected:(_)=>setEditor(()=>mode='twice')),
     ])
    ])),
    Padding(padding:const EdgeInsets.fromLTRB(14,8,14,14),child:Row(children:[
     Expanded(child:OutlinedButton(onPressed:()=>Navigator.pop(ctx,null),child:Text(t('إلغاء','Cancel')))),
     const SizedBox(width:10),Expanded(child:FilledButton.icon(onPressed:()async{try{if(!video)_editedPreviewBytes=await _renderEditedImage(bytes,filter,crop,strokes);if(ctx.mounted)Navigator.pop(ctx,mode);}catch(_){_show(t('تعذر تطبيق التعديلات','Could not apply edits'));}},icon:const Icon(Icons.send_rounded),label:Text(t('إرسال','Send'))))
    ]))
   ])))
  )));
 }
 Widget _previewTool(String label,IconData icon,bool active,VoidCallback onTap)=>Expanded(child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(13),child:Container(padding:const EdgeInsets.symmetric(vertical:9,horizontal:3),decoration:BoxDecoration(color:active?skin.accent.withValues(alpha:.17):Colors.white.withValues(alpha:.04),borderRadius:BorderRadius.circular(13),border:Border.all(color:active?skin.accent.withValues(alpha:.6):Colors.white.withValues(alpha:.08))),child:Column(children:[Icon(icon,color:skin.accent,size:21),const SizedBox(height:4),Text(label,style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w700))]))));
 Future<void> _pickImageWithMode() async{
  try{
   final f=await picker.pickImage(source:ImageSource.gallery,imageQuality:100,maxWidth:4096,maxHeight:4096);if(f==null)return;
   final bytes=await f.readAsBytes();final mode=await _previewMedia(bytes:bytes,name:f.name,video:false);if(mode==null)return;final edited=_editedPreviewBytes??bytes;_editedPreviewBytes=null;
   final ext=f.name.split('.').last.toLowerCase();final name=['png','webp'].contains(ext)?f.name:'photo_'+DateTime.now().millisecondsSinceEpoch.toString()+'.jpg';
   await _upload(edited,name,mode=='normal'?'image':mode=='once'?'view_once':'view_twice',maxViews:mode=='twice'?2:1);
  }catch(e){_show(t('تعذر اختيار الصورة: $e','Could not select image: $e'));}
 }
 Future<String?> _previewVideoFile(String path) async{
  final controller=VideoPlayerController.file(File(path));
  try{await controller.initialize().timeout(const Duration(seconds:30));await controller.setVolume(0);await controller.pause();}
  catch(_){await controller.dispose();_show(t('تعذر قراءة الفيديو. جرّب مقطع MP4 أو WebM متوافقًا.','Could not read this video. Try a compatible MP4 or WebM clip.'));return null;}
  var mode='normal',hd=true;
  try{
   final result=await showDialog<String>(context:context,barrierDismissible:false,builder:(ctx)=>StatefulBuilder(builder:(ctx,setEditor)=>Dialog(
    backgroundColor:Colors.black,insetPadding:EdgeInsets.zero,child:SizedBox.expand(child:SafeArea(child:Column(children:[
     Padding(padding:const EdgeInsets.fromLTRB(14,8,8,8),child:Row(children:[Icon(Icons.movie_creation_outlined,color:skin.accent),const SizedBox(width:9),Expanded(child:Text(t('معاينة الفيديو','Video preview'),style:TextStyle(color:skin.accent,fontSize:17,fontWeight:FontWeight.w900))),IconButton(onPressed:()=>Navigator.pop(ctx,null),icon:const Icon(Icons.close,color:Colors.white))])),
     Expanded(child:Center(child:Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),child:AspectRatio(aspectRatio:controller.value.aspectRatio>0?controller.value.aspectRatio:16/9,child:VideoPlayer(controller))))),
     Row(mainAxisAlignment:MainAxisAlignment.center,children:[
      IconButton(onPressed:()=>setEditor(()=>controller.value.isPlaying?controller.pause():controller.play()),icon:Icon(controller.value.isPlaying?Icons.pause_circle_filled:Icons.play_circle_fill,color:skin.accent,size:42)),
      IconButton(onPressed:()=>setEditor(()=>controller.seekTo(Duration.zero)),icon:Icon(Icons.replay_rounded,color:skin.accent,size:28))
     ]),
     Container(width:double.infinity,padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:const Color(0xFF171326),border:Border(top:BorderSide(color:skin.accent.withValues(alpha:.2)))),child:Column(children:[
      Row(children:[Expanded(child:Text(t('جودة الفيديو','Video quality'),style:TextStyle(color:skin.accent,fontWeight:FontWeight.w700))),Switch(value:hd,onChanged:(v)=>setEditor(()=>hd=v),activeThumbColor:skin.accent),Text('HD',style:TextStyle(color:skin.accent,fontWeight:FontWeight.w900))]),
      Wrap(spacing:7,children:[
       ChoiceChip(label:Text(t('عادية','Normal')),selected:mode=='normal',onSelected:(_)=>setEditor(()=>mode='normal')),
       ChoiceChip(label:Text(t('مرة واحدة','Once')),selected:mode=='once',onSelected:(_)=>setEditor(()=>mode='once')),
       ChoiceChip(label:Text(t('مرتين','Twice')),selected:mode=='twice',onSelected:(_)=>setEditor(()=>mode='twice')),
      ]),
      const SizedBox(height:10),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:()=>Navigator.pop(ctx,mode),icon:const Icon(Icons.send_rounded),label:Text(t('إرسال الفيديو','Send video'))))
     ]))
    ])))
   )));
   return result;
  }finally{await controller.dispose();}
 }
 Future<void> _pickVideo() async{
  try{
   final picked=await picker.pickVideo(source:ImageSource.gallery,maxDuration:const Duration(minutes:2));
   if(picked==null)return;
   final file=File(picked.path),name=picked.name.isNotEmpty?picked.name:File(picked.path).uri.pathSegments.last;
   final ext=name.split('.').last.toLowerCase();
   if(!['mp4','m4v','mov','webm'].contains(ext)){_show(t('صيغة الفيديو غير مدعومة','Unsupported video format'));return;}
   if(await file.length()>100*1024*1024){_show(t('الحد الأقصى 100 ميجابايت','Maximum size is 100 MB'));return;}
   final mode=await _previewVideoFile(file.path);if(mode==null)return;
   await _uploadVideoFile(file,name,mode=='normal'?'video':mode=='once'?'view_once':'view_twice',maxViews:mode=='twice'?2:1);
  }catch(e){_show(t('تعذر اختيار الفيديو: $e','Could not select video: $e'));}
 }
 Future<String> _signedSticker(String path){
   return urls.putIfAbsent('sticker:$path',(){
    if(widget.spaceId!=null&&path.startsWith('${widget.spaceId}/'))return db.storage.from('ours-stickers').createSignedUrl(path,900);
    return _signed(path);
   });
  }
  Future<Uint8List> _requestStickerCutout(Uint8List sourceBytes,String fileName)async{
   ui.Image? decodedSource;
   ui.Image? scaledSource;
   ui.Image? resultImage;
   try{
    // Keep ONNX input bounded: large camera photos can exhaust Android memory.
    decodedSource=await _decodeUiImage(sourceBytes);
    final longest=math.max(decodedSource.width,decodedSource.height);
    final scale=longest>1600?1600/longest:1.0;
    Uint8List input=sourceBytes;
    if(scale<1){
     final codec=await ui.instantiateImageCodec(sourceBytes,
      targetWidth:math.max(1,(decodedSource.width*scale).round()),
      targetHeight:math.max(1,(decodedSource.height*scale).round()));
     final frame=await codec.getNextFrame();
     scaledSource=frame.image;
     final encoded=await scaledSource.toByteData(format:ui.ImageByteFormat.png);
     codec.dispose();
     if(encoded==null)throw Exception('Could not resize source image');
     input=encoded.buffer.asUint8List();
    }
    // ONNX session is process-wide; initialize once and do not dispose after
    // every tap, which can race with another editor invocation.
    BackgroundRemover.instance.maxWorkingDimension=1280;
    await _oursStickerModelReady;
    resultImage=await BackgroundRemover.instance.removeBg(
     input,threshold:0.5,smoothMask:true,enhanceEdges:true);
    final data=await resultImage.toByteData(format:ui.ImageByteFormat.png);
    if(data==null)throw Exception('Could not encode transparent image');
    return data.buffer.asUint8List();
   }catch(error){
    throw Exception(t('تعذر القص الذكي على هذا الجهاز. جرّب صورة أصغر أو استخدم القص اليدوي.','Smart cutout failed on this device. Try a smaller image or use manual cutout.'));
   }finally{
    resultImage?.dispose();
    scaledSource?.dispose();
    decodedSource?.dispose();
   }
  }

  Future<void> _createSharedSticker()async{
   if(widget.spaceId==null){_show(t('تعذر تحديد مساحتكما','Could not find your shared space'));return;}
   try{
    final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['png','jpg','jpeg','webp'],withData:true);
    if(result==null||result.files.isEmpty)return;
    final file=result.files.single,sourceBytes=file.bytes??(file.path==null?null:await File(file.path!).readAsBytes());
    if(sourceBytes==null)throw Exception('Sticker data unavailable');
    final editedBytes=await showDialog<Uint8List>(context:context,barrierDismissible:false,builder:(_)=>_StickerMakerDialog(bytes:sourceBytes,sourceName:file.name,onAutoCutout:_requestStickerCutout,skin:skin,ar:Directionality.of(context)==ui.TextDirection.rtl));
    if(editedBytes==null||editedBytes.isEmpty)return;
    final bytes=editedBytes;
    final packController=TextEditingController(text:t('ملصقاتنا','OURS'));
    final nameController=TextEditingController(text:file.name.contains('.')?file.name.substring(0,file.name.lastIndexOf('.')):file.name);
    final authorController=TextEditingController(text:'OURS');
    final details=await showDialog<Map<String,String>>(context:context,builder:(ctx)=>AlertDialog(
     backgroundColor:skin.bg,
     title:Row(children:[Icon(Icons.auto_awesome_rounded,color:skin.accent),const SizedBox(width:8),Expanded(child:Text(t('استوديو إنشاء الملصق','Sticker creation studio'),style:TextStyle(color:skin.accent,fontWeight:FontWeight.w900,fontSize:17)))]),
     content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Container(height:164,decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(16),border:Border.all(color:skin.accent.withValues(alpha:.22))),child:ClipRRect(borderRadius:BorderRadius.circular(16),child:Image.memory(bytes,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Center(child:Icon(Icons.broken_image_outlined,color:skin.accent,size:34))))),
      const SizedBox(height:14),
      TextField(controller:nameController,maxLength:40,decoration:InputDecoration(labelText:t('اسم الملصق','Sticker name'),prefixIcon:Icon(Icons.sticky_note_2_outlined,color:skin.accent))),
      const SizedBox(height:8),
      TextField(controller:packController,maxLength:32,decoration:InputDecoration(labelText:t('اسم الحزمة','Pack name'),prefixIcon:Icon(Icons.folder_open_rounded,color:skin.accent))),
      const SizedBox(height:8),
      TextField(controller:authorController,maxLength:32,decoration:InputDecoration(labelText:t('اسم المؤلف','Author name'),prefixIcon:Icon(Icons.person_outline_rounded,color:skin.accent))),
      const SizedBox(height:4),
      Text(t('سيظهر الملصق في مكتبتكما ويمكن إضافته للمفضلة.','The sticker will appear in your shared library and can be favorited.'),style:TextStyle(color:skin.accent.withValues(alpha:.8),fontSize:11)),
     ])),
     actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),FilledButton.icon(onPressed:()=>Navigator.pop(ctx,{'pack':packController.text.trim(),'name':nameController.text.trim(),'author':authorController.text.trim()}),icon:const Icon(Icons.add_rounded),label:Text(t('إضافة الملصق','Add sticker')))],
    ));
    packController.dispose();nameController.dispose();authorController.dispose();
    final pack=details?['pack']??'',displayName=details?['name']??'',author=details?['author']??'OURS';
    if(pack.isEmpty||displayName.isEmpty)return;
    const mime='image/png';
    final safe=file.name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_').replaceAll(RegExp(r'\.[^.]+$'),'');
    final path='${widget.spaceId}/${uid}/${DateTime.now().microsecondsSinceEpoch}_${safe}.png';
    await db.storage.from('ours-stickers').uploadBinary(path,bytes,fileOptions:FileOptions(contentType:mime,upsert:false,cacheControl:'3600'));
    try{
     await db.from('duo_stickers').insert({'space_id':widget.spaceId,'created_by':uid,'sticker_type':'image','content':'OURS sticker','storage_path':path,'pack_name':pack,'display_name':displayName,'author_name':author.isEmpty?'OURS':author,'pack_cover_path':path,'is_animated':false});
     _show(t('تمت إضافة الملصق إلى الحزمة','Sticker added to the pack'));
    }catch(_){await db.storage.from('ours-stickers').remove([path]);rethrow;}
   }catch(e){_show(t('تعذر إضافة الملصق: $e','Could not add sticker: $e'));}
  }
  
Future<void> _sendAnimatedSticker()async{
   List<Map<String,dynamic>> catalogue;
   try{catalogue=await _loadOursAnimatedStickerCatalog();}
   catch(e){_show(t('تعذر فتح مكتبة الملصقات المتحركة','Could not open animated sticker library'));return;}
   final search=TextEditingController();
   final prefs=await SharedPreferences.getInstance();
   final favoriteKey='ours_animated_sticker_favorites_${uid}';
   final favorites=(prefs.getStringList(favoriteKey)??<String>[]).toSet();
   var selectedPack='all';
   final packs=<String>{'all','favorites',...catalogue.map((x)=>(x['pack_name']??'OURS').toString())}.toList();
   final chosen=await showModalBottomSheet<Map<String,dynamic>>(context:context,backgroundColor:skin.bg,showDragHandle:true,isScrollControlled:true,builder:(ctx)=>StatefulBuilder(builder:(ctx,setModal){
    final query=search.text.trim().toLowerCase();
    final visible=catalogue.where((item){
     final name=(item['name']??'').toString().toLowerCase();
     final pack=(item['pack_name']??'OURS').toString();
     final id=(item['id']??'').toString();
     return (query.isEmpty||name.contains(query)||pack.toLowerCase().contains(query)||id.contains(query))&&(selectedPack=='all'||(selectedPack=='favorites'?favorites.contains(id):pack==selectedPack));
    }).toList(growable:false);
    return SafeArea(child:SizedBox(height:MediaQuery.of(ctx).size.height*.80,child:Column(children:[
     Padding(padding:const EdgeInsets.fromLTRB(14,10,14,7),child:Row(children:[Expanded(child:Text(t('الملصقات المتحركة','Animated stickers'),style:TextStyle(color:skin.accent,fontSize:17,fontWeight:FontWeight.w900))),Icon(Icons.animation_rounded,color:skin.accent,size:21)])),
     Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:5),child:TextField(controller:search,onChanged:(_)=>setModal((){}),decoration:InputDecoration(hintText:t('ابحث عن ملصق أو حزمة','Search stickers or packs'),prefixIcon:Icon(Icons.search,color:skin.accent),filled:true,fillColor:skin.partner,border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none)))),
     SizedBox(height:42,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:12),children:packs.map((pack)=>Padding(padding:const EdgeInsetsDirectional.only(end:7),child:ChoiceChip(label:Text(pack=='all'?t('الكل','All'):pack=='favorites'?t('المفضلة','Favorites'):pack),selected:selectedPack==pack,onSelected:(_)=>setModal(()=>selectedPack=pack),selectedColor:skin.accent,backgroundColor:skin.partner,labelStyle:TextStyle(color:selectedPack==pack?skin.bg:Colors.white,fontSize:10)))).toList())),
     Expanded(child:visible.isEmpty?Center(child:Text(t('لا توجد نتائج','No results'),style:TextStyle(color:skin.accent))):GridView.builder(padding:const EdgeInsets.all(12),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:3,childAspectRatio:.9,crossAxisSpacing:8,mainAxisSpacing:8),itemCount:visible.length,itemBuilder:(ctx,i){
      final item=visible[i],id=item['id'].toString(),favorite=favorites.contains(id);
      return Container(decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(14),border:Border.all(color:skin.accent.withValues(alpha:.16))),child:Stack(children:[
       Positioned.fill(child:InkWell(borderRadius:BorderRadius.circular(14),onTap:()=>Navigator.pop(ctx,item),child:Padding(padding:const EdgeInsets.fromLTRB(5,7,5,25),child:Image.asset(item['asset'].toString(),fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent))))),
       Positioned(left:3,right:3,bottom:3,child:Text((item['name']??'Sticker').toString(),maxLines:1,overflow:TextOverflow.ellipsis,textAlign:TextAlign.center,style:TextStyle(color:skin.accent,fontSize:8))),
       Positioned(top:0,right:0,child:IconButton(padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:26,height:26),onPressed:()async{if(favorite){favorites.remove(id);}else{favorites.add(id);}await prefs.setStringList(favoriteKey,favorites.toList());setModal((){});},icon:Icon(favorite?Icons.star_rounded:Icons.star_border_rounded,color:favorite?const Color(0xFFFFD66B):skin.accent,size:16))),
      ]));
     })),
     Padding(padding:const EdgeInsets.fromLTRB(12,3,12,8),child:Text('Stickers by mssgs-stickers.com',style:TextStyle(color:skin.accent.withValues(alpha:.7),fontSize:10))),
    ])));
   }));
   search.dispose();
   if(chosen==null)return;
   try{await db.from('duo_direct_messages').insert({'conversation_id':widget.conversationId,'sender_id':uid,'body':'mssgs:${chosen['id']}','message_type':'sticker','file_name':chosen['name']??'Animated sticker','mime_type':'image/gif'});}
   catch(e){_show(t('تعذر إرسال الملصق المتحرك: $e','Could not send animated sticker: $e'));}
  }

Future<void> _sendSticker() async{
   if(widget.spaceId==null){
    final recent=messages.where((m)=>m['message_type']=='sticker'&&(m['body']??'').toString().isNotEmpty&&m['body']!='[viewed]').toList().reversed.toList();
    final chosen=await showModalBottomSheet<String>(context:context,backgroundColor:skin.bg,showDragHandle:true,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
     ListTile(leading:Icon(Icons.add_photo_alternate_outlined,color:skin.accent),title:Text(t('إضافة ملصق','Add sticker')),onTap:()=>Navigator.pop(ctx,'__add__')),
     ListTile(leading:Icon(Icons.animation_rounded,color:skin.accent),title:Text(t('الملصقات المتحركة','Animated stickers')),onTap:()=>Navigator.pop(ctx,'__animated__')),
     ...recent.map((m)=>ListTile(leading:Icon(Icons.sticky_note_2_outlined,color:skin.accent),title:Text((m['file_name']??m['body']).toString()),onTap:()=>Navigator.pop(ctx,m['body'].toString())))
    ])));
    if(chosen==null)return;if(chosen=='__animated__'){await _sendAnimatedSticker();return;}if(chosen=='__add__'){await _uploadSelfStickerFallback();return;}
    await db.from('duo_direct_messages').insert({'conversation_id':widget.conversationId,'sender_id':uid,'body':chosen,'message_type':'sticker'});return;
   }
   final searchController=TextEditingController();
   List<Map<String,dynamic>> stickers=[];final favorites=<String>{};
   urls.removeWhere((key,_)=>key.startsWith('sticker:'));
   try{
    final data=await db.from('duo_stickers').select('id,pack_name,display_name,storage_path,is_animated,created_at').eq('space_id',widget.spaceId!).order('created_at',ascending:false);
    stickers=List<Map<String,dynamic>>.from(data);
    final fav=await db.from('duo_sticker_favorites').select('sticker_id').eq('user_id',uid);
    favorites.addAll(List<Map<String,dynamic>>.from(fav).map((x)=>x['sticker_id'].toString()));
   }catch(e){_show(t('تعذر تحميل مكتبة الملصقات','Could not load sticker library'));return;}
   var selectedPack='all';
   final packs=<String>{'all','recent','favorites',...stickers.map((x)=>(x['pack_name']??'OURS').toString())}.toList();
   final chosen=await showModalBottomSheet<String>(context:context,backgroundColor:skin.bg,showDragHandle:true,isScrollControlled:true,builder:(ctx)=>StatefulBuilder(builder:(ctx,setModal){
    final query=searchController.text.trim().toLowerCase();
    final visible=stickers.where((x){
     final name=(x['display_name']??'').toString().toLowerCase();
     final pack=(x['pack_name']??'OURS').toString().toLowerCase();
     final matchesQuery=query.isEmpty||name.contains(query)||pack.contains(query);
     final matchesPack=selectedPack=='all'||(selectedPack=='recent'?true:selectedPack=='favorites'?favorites.contains(x['id'].toString()):pack==selectedPack.toLowerCase());
     return matchesQuery&&matchesPack;
    }).toList();
    return SafeArea(child:SizedBox(height:MediaQuery.of(ctx).size.height*.72,child:Column(children:[
     Padding(padding:const EdgeInsets.fromLTRB(14,12,14,6),child:Row(children:[Expanded(child:Text(t('مكتبة ملصقات OURS','OURS Sticker Library'),style:TextStyle(color:skin.accent,fontSize:17,fontWeight:FontWeight.w900))),IconButton(tooltip:'Animated stickers',onPressed:()=>Navigator.pop(ctx,'__animated__'),icon:Icon(Icons.animation_rounded,color:skin.accent)),IconButton(onPressed:()=>Navigator.pop(ctx,'__add__'),icon:Icon(Icons.add_photo_alternate_outlined,color:skin.accent))])),
      Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:5),child:TextField(controller:searchController,onChanged:(_)=>setModal((){}),decoration:InputDecoration(hintText:t('ابحث عن ملصق أو حزمة','Search stickers or packs'),prefixIcon:Icon(Icons.search,color:skin.accent),filled:true,fillColor:skin.partner,border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none)))),
     SizedBox(height:42,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:12),children:packs.map((pack)=>Padding(padding:const EdgeInsetsDirectional.only(end:7),child:ChoiceChip(label:Text(pack=='all'?t('الكل','All'):pack=='recent'?t('الأحدث','Recent'):pack=='favorites'?t('المفضلة','Favorites'):pack),selected:selectedPack==pack,onSelected:(_)=>setModal(()=>selectedPack=pack),selectedColor:skin.accent,backgroundColor:skin.partner,labelStyle:TextStyle(color:selectedPack==pack?skin.bg:Colors.white,fontSize:11)))).toList())),
     Expanded(child:visible.isEmpty?Center(child:Text(t('لا توجد ملصقات في هذه الحزمة بعد','No stickers in this pack yet'),style:TextStyle(color:skin.accent))):GridView.builder(padding:const EdgeInsets.all(12),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:3,childAspectRatio:.82,crossAxisSpacing:9,mainAxisSpacing:9),itemCount:visible.length,itemBuilder:(ctx,i){
      final item=visible[i],id=item['id'].toString(),path=item['storage_path'].toString(),name=(item['display_name']??'OURS').toString(),favorite=favorites.contains(id);
      return Container(decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(15),border:Border.all(color:skin.accent.withValues(alpha:.18))),child:Stack(children:[
       Positioned.fill(child:InkWell(borderRadius:BorderRadius.circular(15),onTap:()=>Navigator.pop(ctx,'send:$id'),child:Padding(padding:const EdgeInsets.fromLTRB(6,8,6,28),child:FutureBuilder<String>(future:_signedSticker(path),builder:(c,s)=>s.hasData?Image.network(s.data!,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent)):Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:2)))))),
       Positioned(left:3,right:3,bottom:3,child:Text(name,maxLines:1,overflow:TextOverflow.ellipsis,textAlign:TextAlign.center,style:TextStyle(color:skin.accent,fontSize:9))),
       Positioned(top:0,right:0,child:IconButton(padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:28,height:28),onPressed:()async{
        try{if(favorite){await db.from('duo_sticker_favorites').delete().eq('sticker_id',id).eq('user_id',uid);setModal((){favorites.remove(id);});}else{await db.from('duo_sticker_favorites').insert({'sticker_id':id,'user_id':uid});setModal((){favorites.add(id);});}}catch(_){_show(t('تعذر تحديث المفضلة','Could not update favorites'));}
       },icon:Icon(favorite?Icons.star_rounded:Icons.star_border_rounded,color:favorite?const Color(0xFFFFD66B):skin.accent,size:18)))
      ]));
     }))
    ])));
   }));
   searchController.dispose();
   if(chosen==null)return;
   if(chosen=='__animated__'){await _sendAnimatedSticker();return;}
   if(chosen=='__add__'){await _createSharedSticker();return;}
   if(chosen.startsWith('send:')){
    final id=chosen.substring(5),sticker=stickers.firstWhere((x)=>x['id'].toString()==id);
    try{await db.from('duo_direct_messages').insert({'conversation_id':widget.conversationId,'sender_id':uid,'body':sticker['storage_path'],'message_type':'sticker','file_name':sticker['display_name'],'mime_type':sticker['is_animated']==true?'image/gif':'image/png'});}
    catch(e){_show(t('تعذر إرسال الملصق: $e','Could not send sticker: $e'));}
   }
  }
  Future<void> _uploadSelfStickerFallback()async{
   try{final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['png','jpg','jpeg','webp','gif'],withData:true);if(result==null||result.files.isEmpty)return;final file=result.files.single,bytes=file.bytes??(file.path==null?null:await File(file.path!).readAsBytes());if(bytes==null)return;await _upload(bytes,'sticker_'+DateTime.now().millisecondsSinceEpoch.toString()+'.'+file.name.split('.').last.toLowerCase(),'sticker');}
   catch(e){_show(t('تعذر إضافة الملصق: $e','Could not add sticker: $e'));}
  }
 Future<void> _saveVideoLocally(String path,{String? fileName,void Function(double?)? onProgress}) async {
  try {
   if(path.isEmpty||path=='[viewed]')return;
   onProgress?.call(0);
   final url=await _signed(path);
   final client=HttpClient();
   late Uint8List bytes;
   try{
    final request=await client.getUrl(Uri.parse(url));
    final response=await request.close();
    if(response.statusCode<200||response.statusCode>=300)throw Exception('Download failed');
    final builder=BytesBuilder(copy:false);
    final total=response.contentLength;
    var received=0;
    await for(final chunk in response){builder.add(chunk);received+=chunk.length;onProgress?.call(total>0?(received/total).clamp(0.0,1.0):null);}
    bytes=builder.takeBytes();onProgress?.call(1);
   }finally{client.close();}
   if(bytes.isEmpty)throw Exception('Empty video');
   final tempDir=await getTemporaryDirectory();
   final ext=(fileName??path.split('/').last).split('.').last.toLowerCase();
   final safeExt=RegExp(r'^[a-z0-9]{2,5}$').hasMatch(ext)?ext:'mp4';
   final tempFile=File('${tempDir.path}/OURS_video_${DateTime.now().millisecondsSinceEpoch}.$safeExt');
   await tempFile.writeAsBytes(bytes,flush:true);
   try{await Gal.putVideo(tempFile.path);}finally{if(await tempFile.exists())await tempFile.delete();}
   if(!mounted)return;
   _show(t('تم حفظ الفيديو في معرض الجهاز','Video saved to device gallery'));
  }catch(e){
   if(mounted)_show(t('تعذر حفظ الفيديو: $e','Could not save video: $e'));
  }
 }
 Future<void> _playVideo(String path,{String? messageId,File? localFile}) async{
  VideoPlayerController? controller;
  final replyController=TextEditingController();
  final message=messageId==null?null:messages.firstWhere((m)=>m['id'].toString()==messageId,orElse:()=>{});
  try{
   if(localFile==null&&(path.isEmpty||path=='[viewed]'))throw Exception('Video is unavailable');
   controller=localFile!=null?VideoPlayerController.file(localFile):VideoPlayerController.networkUrl(Uri.parse(await _signed(path)));
   await controller.initialize().timeout(const Duration(seconds:35));
   final player=controller;
   if(!mounted){await player.dispose();return;}
   await player.setLooping(false);
   StateSetter? refreshModal;
   void refreshPlayer(){if(mounted&&player.value.isInitialized)refreshModal?.call((){});}
   player.addListener(refreshPlayer);
   try{
    await showDialog<void>(context:context,barrierDismissible:false,barrierColor:Colors.black,builder:(dialogContext)=>StatefulBuilder(builder:(dialogContext,setModal){
     refreshModal=setModal;
     final duration=player.value.duration,current=player.value.position;
     final max=duration.inMilliseconds>0?duration.inMilliseconds.toDouble():1.0;
     final progress=current.inMilliseconds.toDouble().clamp(0.0,max);
     String clock(Duration value)=>'${value.inMinutes.toString().padLeft(2,'0')}:${(value.inSeconds%60).toString().padLeft(2,'0')}';
     void toggle(){setModal((){player.value.isPlaying?player.pause():player.play();});}
      return Dialog.fullscreen(backgroundColor:const Color(0xFF08070D),child:SafeArea(child:Column(children:[
       Expanded(child:LayoutBuilder(builder:(ctx,c){
        final ratio=player.value.aspectRatio>0?player.value.aspectRatio:16/9;
        var width=c.maxWidth,height=width/ratio;
        if(height>c.maxHeight){height=c.maxHeight;width=height*ratio;}
        final duration=player.value.duration,current=player.value.position,max=duration.inMilliseconds>0?duration.inMilliseconds.toDouble():1.0;
        final progress=current.inMilliseconds.toDouble().clamp(0.0,max);
        String clock(Duration value)=>'${value.inMinutes.toString().padLeft(2,'0')}:${(value.inSeconds%60).toString().padLeft(2,'0')}';
        return Stack(fit:StackFit.expand,children:[
         Center(child:SizedBox(width:width,height:height,child:VideoPlayer(player))),
         if(message!=null&&message.isNotEmpty)Positioned(top:0,left:0,right:0,child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withValues(alpha:.72),Colors.transparent])),child:_mediaViewerHeader(dialogContext,message,video:true,close:()=>Navigator.pop(dialogContext)))),
         Positioned(left:12,right:12,bottom:12,child:Container(padding:const EdgeInsets.fromLTRB(12,7,12,7),decoration:BoxDecoration(color:Colors.black.withValues(alpha:.68),borderRadius:BorderRadius.circular(22),border:Border.all(color:skin.accent.withValues(alpha:.25))),child:Column(mainAxisSize:MainAxisSize.min,children:[
          Row(children:[Text(clock(current),style:const TextStyle(color:Colors.white,fontSize:10,fontFeatures:[FontFeature.tabularFigures()])),Expanded(child:Slider(value:progress,min:0,max:max,onChanged:(v)=>setModal(()=>player.seekTo(Duration(milliseconds:v.round()))),activeColor:skin.accent,inactiveColor:Colors.white30)),Text(clock(duration),style:TextStyle(color:Colors.white.withValues(alpha:.72),fontSize:10,fontFeatures:[FontFeature.tabularFigures()]))]),
          Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
           IconButton(onPressed:()=>setModal(()=>player.seekTo(Duration(seconds:(current.inSeconds-10).clamp(0,duration.inSeconds).toInt()))),icon:const Icon(Icons.replay_10_rounded,color:Colors.white,size:23)),
           IconButton(onPressed:()=>setModal(()=>player.seekTo(Duration.zero)),icon:const Icon(Icons.restart_alt_rounded,color:Colors.white70,size:22)),
           InkWell(onTap:toggle,borderRadius:BorderRadius.circular(40),child:Container(width:48,height:48,decoration:BoxDecoration(shape:BoxShape.circle,gradient:LinearGradient(colors:[skin.accent,Color.lerp(skin.accent,skin.partner,.42)!])),child:Icon(player.value.isPlaying?Icons.pause_rounded:Icons.play_arrow_rounded,color:skin.bg,size:29))),
           IconButton(onPressed:()=>setModal(()=>player.seekTo(Duration(seconds:(current.inSeconds+10).clamp(0,duration.inSeconds).toInt()))),icon:const Icon(Icons.forward_10_rounded,color:Colors.white,size:23)),
           PopupMenuButton<double>(color:skin.partner,onSelected:(v)=>setModal(()=>player.setPlaybackSpeed(v)),itemBuilder:(_)=>[.5,.75,1.0,1.25,1.5,2.0].map<PopupMenuEntry<double>>((v)=>PopupMenuItem<double>(value:v,child:Text('${v}x',style:const TextStyle(color:Colors.white)))).toList(),child:Padding(padding:const EdgeInsets.all(8),child:Text('${player.value.playbackSpeed}x',style:TextStyle(color:skin.accent,fontWeight:FontWeight.w800)))),
          ]),
         ]))),
        ]);
       })),
      if(message!=null&&message.isNotEmpty)_mediaReplyComposer(controller:replyController,message:message,onSend:(){final text=replyController.text.trim();if(text.isEmpty||sending)return;Navigator.pop(dialogContext);if(!mounted)return;setState(()=>replyTo=Map<String,dynamic>.from(message));input.text=text;_sendText();}),
     ])));
    }));
   }finally{player.removeListener(refreshPlayer);}
  }catch(e){_show(t('تعذر تشغيل الفيديو. تحقق من الاتصال.','Could not play video. Check your connection.'));}
  finally{await controller?.dispose();replyController.dispose();}
 }


 Future<void> _consumeTemporaryMedia(String messageId) async{
  VideoPlayerController? videoController;
  final replyController=TextEditingController();
  try{
   final media=messages.firstWhere((m)=>m['id'].toString()==messageId,orElse:()=>{});
   if(media.isEmpty)return;
   final isVideo=_oursMessageIsVideo(media);
   final originalPath=(media['body']??'').toString();
   if(originalPath.isEmpty||originalPath=='[viewed]'){_show(t('انتهت مرات مشاهدة هذه الوسائط','No views left for this media'));await _load();return;}
   final localPath=(media['local_file_path']??media['local_path']??'').toString();
   final localFile=localPath.isNotEmpty&&File(localPath).existsSync()?File(localPath):null;
   final url=localFile==null?await _signed(originalPath):'';
   if(isVideo){videoController=localFile!=null?VideoPlayerController.file(localFile):VideoPlayerController.networkUrl(Uri.parse(url));await videoController.initialize().timeout(const Duration(seconds:35));await videoController.setLooping(false);await videoController.setVolume(1.0);}
   final consumedPath=await db.rpc('consume_ours_temporary_media',params:{'p_message_id':messageId}) as String?;
   if(consumedPath==null||consumedPath.isEmpty){await videoController?.dispose();videoController=null;_show(t('انتهت مرات مشاهدة هذه الوسائط','No views left for this media'));await _load();return;}
   final player=videoController;
   if(!mounted)return;
   StateSetter? refreshTemporaryVideo;
   if(isVideo&&player!=null){player.addListener((){if(mounted)refreshTemporaryVideo?.call((){});});await player.play();}
   await showDialog<void>(context:context,barrierColor:Colors.black,builder:(dialogContext)=>StatefulBuilder(builder:(dialogContext,setModal){refreshTemporaryVideo=setModal;return Dialog.fullscreen(
    backgroundColor:const Color(0xFF08070D),
     child:SafeArea(child:Column(children:[
      Expanded(child:LayoutBuilder(builder:(ctx,c){
       if(!isVideo||player==null)return Stack(fit:StackFit.expand,children:[InteractiveViewer(minScale:1,maxScale:5,child:SizedBox(width:c.maxWidth,height:c.maxHeight,child:localFile!=null?Image.file(localFile,fit:BoxFit.contain,filterQuality:FilterQuality.high):Image.network(url,fit:BoxFit.contain,filterQuality:FilterQuality.high,errorBuilder:(_,__,___)=>Center(child:Text(t('تعذر تحميل الصورة','Image failed to load'),style:const TextStyle(color:Colors.white)))))),Positioned(top:0,left:0,right:0,child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withValues(alpha:.72),Colors.transparent])),child:_mediaViewerHeader(dialogContext,media,video:false,url:url,close:()=>Navigator.pop(dialogContext))))]);
       final ratio=player.value.aspectRatio>0?player.value.aspectRatio:16/9;var width=c.maxWidth,height=width/ratio;if(height>c.maxHeight){height=c.maxHeight;width=height*ratio;}
       return Stack(fit:StackFit.expand,children:[
        Center(child:SizedBox(width:width,height:height,child:VideoPlayer(player))),
        Positioned(top:0,left:0,right:0,child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withValues(alpha:.72),Colors.transparent])),child:_mediaViewerHeader(dialogContext,media,video:true,url:url,close:()=>Navigator.pop(dialogContext)))),
        Positioned(left:12,right:12,bottom:12,child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),decoration:BoxDecoration(color:Colors.black.withValues(alpha:.72),borderRadius:BorderRadius.circular(22),border:Border.all(color:skin.accent.withValues(alpha:.24))),child:Column(mainAxisSize:MainAxisSize.min,children:[
         Row(children:[Text('${player.value.position.inMinutes.toString().padLeft(2,'0')}:${(player.value.position.inSeconds%60).toString().padLeft(2,'0')}',style:const TextStyle(color:Colors.white,fontSize:10)),Expanded(child:Slider(value:player.value.duration.inMilliseconds>0?player.value.position.inMilliseconds.toDouble().clamp(0,player.value.duration.inMilliseconds.toDouble()):0,min:0,max:player.value.duration.inMilliseconds>0?player.value.duration.inMilliseconds.toDouble():1,onChanged:(v)=>setModal(()=>player.seekTo(Duration(milliseconds:v.round()))),activeColor:skin.accent,inactiveColor:Colors.white30)),Text('${player.value.duration.inMinutes.toString().padLeft(2,'0')}:${(player.value.duration.inSeconds%60).toString().padLeft(2,'0')}',style:TextStyle(color:Colors.white.withValues(alpha:.72),fontSize:10))]),
         Row(mainAxisAlignment:MainAxisAlignment.center,children:[IconButton(onPressed:()=>setModal(()=>player.seekTo(Duration.zero)),icon:Icon(Icons.replay_rounded,color:skin.accent)),IconButton(onPressed:()=>setModal(()=>player.value.isPlaying?player.pause():player.play()),icon:Icon(player.value.isPlaying?Icons.pause_circle_filled_rounded:Icons.play_circle_fill_rounded,color:skin.accent,size:40))])
        ]))),
       ]);
      })),
     _mediaReplyComposer(controller:replyController,message:media,onSend:(){final text=replyController.text.trim();if(text.isEmpty||sending)return;Navigator.pop(dialogContext);if(!mounted)return;setState(()=>replyTo=Map<String,dynamic>.from(media));input.text=text;_sendText();}),
    ])),
   );}),);
   final row=await db.from('duo_direct_messages').select('view_count,max_views').eq('id',messageId).maybeSingle();
   final count=(row?['view_count'] as num?)?.toInt()??1,limit=(row?['max_views'] as num?)?.toInt()??1;
   if(count>=limit)await db.storage.from(_bucket).remove([consumedPath]);
   if(mounted)await _load();
  }catch(e){_show(t('تعذر فتح الوسائط: $e','Could not open media: $e'));}
  finally{await videoController?.dispose();replyController.dispose();}
 }


 Future<void> _showAttachments() async{
  final choice=await showModalBottomSheet<String>(context:context,backgroundColor:skin.bg,showDragHandle:true,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(18,8,18,22),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text(t('إرسال الوسائط','Share media'),style:TextStyle(color:skin.accent,fontSize:18,fontWeight:FontWeight.w800)),
   const SizedBox(height:5),Text(t('اختر ما تريد مشاركته','Choose what you want to share'),style:TextStyle(color:skin.accent.withValues(alpha:.65),fontSize:12)),
   const SizedBox(height:16),
   Row(children:[
    Expanded(child:_attachmentTile(ctx,'image',Icons.photo_rounded,t('صورة','Photo'),t('إرسال الصور','Send photos'),const Color(0xFF9C83F5))),
    const SizedBox(width:10),Expanded(child:_attachmentTile(ctx,'video',Icons.play_circle_rounded,t('فيديو','Video'),t('إرسال المقاطع','Send videos'),const Color(0xFFDB9D58))),
   ]),
   const SizedBox(height:10),
   Row(children:[
    Expanded(child:_attachmentTile(ctx,'file',Icons.insert_drive_file_rounded,t('ملف','File'),t('مستندات وملفات','Documents'),const Color(0xFF67B9D4))),
    const SizedBox(width:10),Expanded(child:_attachmentTile(ctx,'sticker',Icons.stars_rounded,t('ملصقات','Stickers'),t('ملصقات OURS','OURS stickers'),const Color(0xFFE58BB7))),
   ])
  ]))));
  if(choice==null)return;
  switch(choice){case 'image':await _pickImageWithMode();break;case 'video':await _pickVideo();break;case 'file':await _pickFile();break;case 'sticker':await _sendSticker();break;}
 }
 Widget _attachmentTile(BuildContext ctx,String value,IconData icon,String title,String subtitle,Color color){
  return InkWell(onTap:()=>Navigator.pop(ctx,value),borderRadius:BorderRadius.circular(18),child:Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:color.withValues(alpha:.11),border:Border.all(color:color.withValues(alpha:.27)),borderRadius:BorderRadius.circular(18)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Container(width:44,height:44,decoration:BoxDecoration(color:color.withValues(alpha:.2),borderRadius:BorderRadius.circular(14)),child:Icon(icon,color:color,size:24)),const SizedBox(height:11),Text(title,style:TextStyle(color:skin.accent,fontWeight:FontWeight.w800)),const SizedBox(height:4),Text(subtitle,style:TextStyle(color:skin.accent.withValues(alpha:.65),fontSize:11))])));
 }
 Future<void> _pickFile() async{
  try{
   final result=await FilePicker.platform.pickFiles(withData:false);
   if(result==null||result.files.isEmpty)return;
   final file=result.files.single,mime=_mime(file.name);
   if(mime.startsWith('video/')&&file.path!=null){await _uploadVideoFile(File(file.path!),file.name,'file');return;}
   final bytes=file.bytes??(file.path==null?null:await File(file.path!).readAsBytes());
   if(bytes==null)throw Exception('No file data');
   await _upload(bytes,file.name,'file');
  }catch(e){_show(t('تعذر اختيار الملف: $e','Could not select file: $e'));}
 }
 Future<void> _startRecording() async{
  final r=recorder??=AudioRecorder();
  try{if(!await r.hasPermission()){_show(t('اسمح باستخدام الميكروفون أولًا','Allow microphone access first'));return;}
   final d=await getTemporaryDirectory();final p=d.path+'/ours_'+DateTime.now().microsecondsSinceEpoch.toString()+'.m4a';
   await r.start(const RecordConfig(encoder:AudioEncoder.aacLc,bitRate:96000,sampleRate:44100,numChannels:1,echoCancel:true,noiseSuppress:true),path:p);
   if(mounted){recordingTimer?.cancel();recordingStartedAt=DateTime.now();recordingElapsed=Duration.zero;_recordingClock.value=Duration.zero;setState((){recordingPath=p;recording=true;});recordingTimer=Timer.periodic(const Duration(seconds:1),(_){if(!mounted||recordingStartedAt==null)return;final elapsed=DateTime.now().difference(recordingStartedAt!);_recordingClock.value=elapsed;setState(()=>recordingElapsed=elapsed);});}
  }catch(e){_show(t('تعذر بدء التسجيل: $e','Could not start recording: $e'));}
 }
 Future<void> _cancelRecording() async{
  recordingTimer?.cancel();recordingStartedAt=null;recordingElapsed=Duration.zero;_recordingClock.value=Duration.zero;
  final p=recordingPath;try{await recorder?.cancel();if(p!=null&&await File(p).exists())await File(p).delete();}catch(_){}
  if(mounted)setState((){recording=false;recordingPath=null;});
 }
 Future<void> _sendRecording() async{
  final r=recorder;if(r==null||!recording)return;recordingTimer?.cancel();recordingStartedAt=null;recordingElapsed=Duration.zero;_recordingClock.value=Duration.zero;setState((){sending=true;recording=false;});String? p;
  try{p=await r.stop();if(p==null)throw Exception('Recording unavailable');final f=File(p);if(!await f.exists())throw Exception('Recording not found');
   await _upload(await f.readAsBytes(),'voice_'+DateTime.now().millisecondsSinceEpoch.toString()+'.m4a','audio',showUploading:false);
  }catch(e){_show(t('تعذر إرسال التسجيل: $e','Could not send recording: $e'));}
  finally{recordingTimer?.cancel();recordingStartedAt=null;recordingElapsed=Duration.zero;_recordingClock.value=Duration.zero;if(p!=null&&await File(p).exists())await File(p).delete();if(mounted)setState((){sending=false;recordingPath=null;});}
 }
 Future<String> _signed(String path){
  final old=urls[path];if(old!=null)return old;final f=db.storage.from(_bucket).createSignedUrl(path,900);urls[path]=f;
  f.then((_){Future<void>.delayed(const Duration(minutes:10),(){if(identical(urls[path],f)){urls.remove(path);if(mounted)setState((){});}});},onError:(_){if(identical(urls[path],f))urls.remove(path);});return f;
 }
 Future<void> _openFile(String path) async{
  try{final url=await _signed(path);if(!await launchUrl(Uri.parse(url),mode:LaunchMode.externalApplication))_show(t('تعذر فتح الملف','Could not open file'));}
  catch(e){_show(t('تعذر فتح الملف: $e','Could not open file: $e'));}
 }
 Future<void> _downloadFile(String path,{String? name})async{
  HttpClient? client;
  try{
   final url=await _signed(path);client=HttpClient();
   final request=await client.getUrl(Uri.parse(url));final response=await request.close();
   if(response.statusCode<200||response.statusCode>=300)throw Exception('Download failed');
   final total=response.contentLength;var received=0;final bytes=BytesBuilder(copy:false);
   if(mounted)setState((){downloadProgress=total>0?0.0:null;downloading=true;});
   await for(final chunk in response){
    bytes.add(chunk);received+=chunk.length;
    if(mounted)setState(()=>downloadProgress=total>0?(received/total).clamp(0.0,1.0):null);
   }
   final fileName=(name?.trim().isNotEmpty==true?name!:path.split('/').last);
   final saved=await PublicFileSaver().save(bytes:bytes.takeBytes(),fileName:fileName);
   if(saved?.isSuccess==true){_show(t('تم حفظ الملف في التنزيلات','File saved to Downloads'));}
  }catch(e){_show(t('تعذر تحميل الملف. حاول مجددًا.','Could not download file. Try again.'));}
  finally{client?.close(force:true);if(mounted)setState((){downloadProgress=null;downloading=false;});}
 }
String _time(dynamic v){final d=DateTime.tryParse(v?.toString()??'')?.toLocal();return d==null?'':_oursMessageTimestamp(d,ar);}
 String _dateLabel(DateTime date){
  final today=DateUtils.dateOnly(DateTime.now()),day=DateUtils.dateOnly(date);
  if(day==today)return t('اليوم','Today');
  if(day==today.subtract(const Duration(days:1)))return t('أمس','Yesterday');
  return _oursDate(day,ar);
 }
 Future<void> _callInfo(bool video) async{
  await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:const Color(0xFF29213D),icon:Icon(video?Icons.videocam_outlined:Icons.call_outlined,color:_gold),
   title:Text(t('المكالمات قيد التجهيز','Calls are being prepared')),
   content:Text(t('تشغيل المكالمات يحتاج ربط خدمة اتصال آمنة وإعداد مفاتيحها على الخادم. لن نعرض اتصالًا وهميًا.','Real calls require a secure calling provider and server-side credentials. We will not simulate a fake call.')),
   actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('حسنًا','OK')))]));
 }

 Future<void> _loadReactions() async{
  try{
   final rows=await db.from('ours_direct_message_reactions').select('message_id,user_id,emoji').eq('conversation_id',widget.conversationId).timeout(const Duration(seconds:7));
   final grouped=<String,List<Map<String,dynamic>>>{};
   for(final row in rows){grouped.putIfAbsent(row['message_id'].toString(),()=>[]).add(Map<String,dynamic>.from(row));}
   if(mounted)setState(()=>messageReactions..clear()..addAll(grouped));
  }catch(_){}
 }
 Future<void> _toggleReaction(Map<String,dynamic> message,String emoji) async{
  final id=message['id']?.toString()??'';
  if(id.isEmpty||message['local_pending']==true||_reactionBusyIds.contains(id))return;
  _reactionBusyIds.add(id);
  final previous=List<Map<String,dynamic>>.from(messageReactions[id]??const []);
  final mine=previous.where((r)=>r['user_id'].toString()==uid).toList();
  final existing=mine.isEmpty?null:mine.first;
  final remove=existing!=null&&existing['emoji']==emoji;
  final optimistic=previous.where((r)=>r['user_id'].toString()!=uid).toList();
  if(!remove)optimistic.add({'message_id':id,'conversation_id':widget.conversationId,'user_id':uid,'emoji':emoji});
  if(mounted)setState(()=>messageReactions[id]=optimistic);
  HapticFeedback.selectionClick();
  try{
   if(remove){
    await db.from('ours_direct_message_reactions').delete().eq('message_id',id).eq('user_id',uid);
   }else{
    await db.from('ours_direct_message_reactions').upsert({'message_id':id,'conversation_id':widget.conversationId,'user_id':uid,'emoji':emoji},onConflict:'message_id,user_id');
   }
  }catch(_){
   if(mounted)setState(()=>messageReactions[id]=previous);
   _show(t('تعذر حفظ التفاعل. تحقق من الاتصال وحاول مجددًا.','Could not save reaction. Check your connection and try again.'));
  }finally{
   _reactionBusyIds.remove(id);
  }
 }
 Widget _reactionBadges(String messageId){
  final rows=messageReactions[messageId]??const <Map<String,dynamic>>[];
  if(rows.isEmpty)return const SizedBox.shrink();
  final grouped=<String,List<Map<String,dynamic>>>{};
  for(final row in rows){grouped.putIfAbsent(row['emoji'].toString(),()=>[]).add(row);}
  return Wrap(spacing:5,runSpacing:4,children:grouped.entries.map((entry){
   final selected=entry.value.any((r)=>r['user_id'].toString()==uid);
   return InkWell(
    onTap:()=>_toggleReaction({'id':messageId},entry.key),
    borderRadius:BorderRadius.circular(16),
    child:Container(
     padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
     decoration:BoxDecoration(
      color:selected?skin.accent.withValues(alpha:.20):skin.partner.withValues(alpha:.92),
      borderRadius:BorderRadius.circular(16),
      border:Border.all(color:skin.accent.withValues(alpha:selected ? .62 : .22),width:selected?1.1:.7),
      boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:.12),blurRadius:7,offset:const Offset(0,2))],
     ),
     child:Row(mainAxisSize:MainAxisSize.min,children:[
      Text(entry.key,style:const TextStyle(fontSize:13)),
      if(entry.value.length>1) ...[const SizedBox(width:4),Text('${entry.value.length}',style:TextStyle(color:Colors.white.withValues(alpha:.88),fontSize:10,fontWeight:FontWeight.w800))],
     ]),
    ),
   );
  }).toList());
 }
 Future<void> _showFullEmojiPicker(Map<String,dynamic> message) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => SafeArea(
      child: Container(
        height: MediaQuery.of(sheetContext).size.height * .62,
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        decoration: BoxDecoration(
          color: skin.partner,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: skin.accent.withValues(alpha: .28)),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(child: Text(t('كل الإيموجيات', 'All emojis'), style: TextStyle(color: skin.accent, fontWeight: FontWeight.w900, fontSize: 15))),
                  IconButton(onPressed: () => Navigator.pop(sheetContext), icon: Icon(Icons.close_rounded, color: skin.accent)),
                ],
              ),
            ),
            Expanded(
              child: emoji.EmojiPicker(
                onEmojiSelected: (category, selectedEmoji) {
                  Navigator.pop(sheetContext);
                  unawaited(_toggleReaction(message, selectedEmoji.emoji));
                },
                config: emoji.Config(
                  height: 280,
                  emojiViewConfig: emoji.EmojiViewConfig(emojiSizeMax: 28, backgroundColor: skin.partner),
                  categoryViewConfig: emoji.CategoryViewConfig(
                    backgroundColor: skin.partner,
                    iconColor: skin.accent,
                    iconColorSelected: skin.accent,
                    indicatorColor: skin.accent,
                  ),
                  bottomActionBarConfig: emoji.BottomActionBarConfig(
                    backgroundColor: skin.partner,
                    buttonIconColor: skin.accent,
                  ),
                  searchViewConfig: emoji.SearchViewConfig(
                    backgroundColor: skin.partner,
                    hintText: t('بحث عن إيموجي', 'Search emoji'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
 }
 Future<void> _showReactionPicker(BuildContext anchorContext,Map<String,dynamic> message,bool mine,String type,String body) async{
  if(message['local_pending']==true)return;
  final media=MediaQuery.of(context);
  final screen=media.size;
  final safeTop=media.padding.top;
  final safeBottom=media.padding.bottom;
  final availableHeight=screen.height-safeTop-safeBottom;
  final width=math.min(screen.width-24,300.0).toDouble();
  final menuWidth=math.min(screen.width-24,198.0).toDouble();
  final messageId=message['id'].toString();
  final sentAt=DateTime.tryParse(message['created_at']?.toString()??'')?.toLocal();
  final actionItems=<Map<String,dynamic>>[
   {'id':'copy','label':t('نسخ','Copy'),'icon':Icons.copy_rounded,'color':skin.accent},
   {'id':'pin','label':pinnedMessageIds.contains(messageId)?t('إلغاء التثبيت','Unpin'):t('تثبيت','Pin'),'icon':pinnedMessageIds.contains(messageId)?Icons.push_pin_outlined:Icons.push_pin_rounded,'color':skin.accent},
   {'id':'reply','label':t('رد','Reply'),'icon':Icons.reply_rounded,'color':skin.accent},
   if(type=='sticker'&&widget.spaceId!=null){'id':'favorite','label':t('إضافة إلى المفضلة','Add to favorites'),'icon':Icons.star_rounded,'color':const Color(0xFFFFD66B)},
   if(mine&&type=='text'){'id':'edit','label':t('تعديل','Edit'),'icon':Icons.edit_rounded,'color':skin.accent},
   {'id':'local','label':t('حذف لديك','Delete for me'),'icon':Icons.delete_outline_rounded,'color':Colors.orangeAccent},
   if(mine){'id':'everyone','label':t('حذف لدى الجميع','Delete for everyone'),'icon':Icons.delete_forever_rounded,'color':Colors.redAccent},
  ];
  const reactionHeight=54.0;
  final menuHeight=36.0+actionItems.length*43.0+13.0;
  RenderBox? anchor=anchorContext.findRenderObject() as RenderBox?;
  if(anchor==null||!anchor.hasSize)return;
  Offset origin=anchor.localToGlobal(Offset.zero);
  double anchorTop=(origin.dy-safeTop).toDouble();
  // Keep the reaction strip and action list attached to the selected bubble.
  // When space is tight, center the complete three-part group in the visible viewport.
  final groupHeight=reactionHeight+6+anchor.size.height+6+menuHeight;
  if(anchorTop<reactionHeight+8||anchorTop+anchor.size.height+6+menuHeight>availableHeight-8){
   final desiredTop=((availableHeight-groupHeight)/2+reactionHeight+6)
       .clamp(8.0,math.max(8.0,availableHeight-anchor.size.height-menuHeight-8));
   final alignment=(desiredTop/math.max(1.0,availableHeight-anchor.size.height)).clamp(0.0,1.0);
   await Scrollable.ensureVisible(anchorContext,alignment:alignment,duration:const Duration(milliseconds:190),curve:Curves.easeOutCubic);
   if(!mounted)return;
   anchor=anchorContext.findRenderObject() as RenderBox?;
   if(anchor==null||!anchor.hasSize)return;
   origin=anchor.localToGlobal(Offset.zero);
   anchorTop=(origin.dy-safeTop).toDouble();
  }
  final reactionTop=anchorTop-reactionHeight-6;
  final menuTop=anchorTop+anchor.size.height+6;
  final isRtl=Directionality.of(context)==ui.TextDirection.rtl;
  final placeRight=mine==isRtl;
  // Center the reaction strip over the selected bubble; keep the narrower
  // action list edge-aligned to the same side for a clean vertical grouping.
  final reactionLeft=(origin.dx+(anchor.size.width-width)/2)
   .clamp(8.0,screen.width-width-8).toDouble();
  final menuLeft=placeRight
   ?(origin.dx+anchor.size.width-menuWidth).clamp(8.0,screen.width-menuWidth-8).toDouble()
   :origin.dx.clamp(8.0,screen.width-menuWidth-8).toDouble();
  if(mounted)setState((){highlightedMessageId=messageId;_messageActionFocusActive=true;});
  await showGeneralDialog<void>(
   context:context,
   barrierDismissible:true,
   barrierLabel:t('إغلاق','Close'),
   // Keep the route barrier transparent so the selected message is never dimmed.
   barrierColor:Colors.transparent,
   transitionDuration:const Duration(milliseconds:140),
   pageBuilder:(dialogContext,animation,secondary)=>SafeArea(child:Stack(clipBehavior:Clip.hardEdge,children:[
    Positioned.fill(child:GestureDetector(behavior:HitTestBehavior.opaque,onTap:()=>Navigator.pop(dialogContext))),
    Positioned(left:reactionLeft,top:reactionTop,width:width,child:Material(
     color:Colors.transparent,
     child:Container(
      padding:const EdgeInsets.all(8),
      decoration:BoxDecoration(
       color:const Color(0xFF211B31),
       borderRadius:BorderRadius.circular(20),
       border:Border.all(color:skin.accent.withValues(alpha:.55)),
       boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:.34),blurRadius:20,offset:const Offset(0,8))],
      ),
      child:Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
       for(final value in const ['❤️','😂','😮','😢','🔥','👍'])
        InkWell(
         onTap:(){Navigator.pop(dialogContext);unawaited(_toggleReaction(message,value));},
         borderRadius:BorderRadius.circular(13),
         child:Container(width:34,height:38,alignment:Alignment.center,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.07),borderRadius:BorderRadius.circular(12)),child:Text(value,style:const TextStyle(fontSize:19))),
        ),
       InkWell(
        onTap:(){Navigator.pop(dialogContext);unawaited(_showFullEmojiPicker(message));},
        borderRadius:BorderRadius.circular(12),
        child:Container(width:34,height:38,alignment:Alignment.center,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.16),borderRadius:BorderRadius.circular(12)),child:Icon(Icons.add_rounded,color:skin.accent,size:22)),
       ),
      ]),
     ),
    )),
    Positioned(left:menuLeft,top:menuTop,width:menuWidth,child:Material(
     color:Colors.transparent,
     child:Container(
      padding:const EdgeInsets.symmetric(vertical:5,horizontal:6),
      decoration:BoxDecoration(
       color:const Color(0xFF211B31),
       borderRadius:BorderRadius.circular(17),
       border:Border.all(color:skin.accent.withValues(alpha:.55)),
       boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:.34),blurRadius:20,offset:const Offset(0,8))],
      ),
      child:Column(
       mainAxisSize:MainAxisSize.min,
       crossAxisAlignment:CrossAxisAlignment.stretch,
       children:[
        SizedBox(height:36,child:Padding(
         padding:const EdgeInsets.symmetric(horizontal:8),
         child:Row(children:[
          Icon(Icons.schedule_rounded,color:skin.accent.withValues(alpha:.9),size:15),
          const SizedBox(width:7),
          Expanded(child:Text(
           sentAt==null?'—':_oursMessageTimestamp(sentAt,Directionality.of(context)==ui.TextDirection.rtl),
           maxLines:1,overflow:TextOverflow.ellipsis,
           style:TextStyle(color:skin.accent,fontSize:10.5,fontWeight:FontWeight.w700),
          )),
         ]),
        )),
        Divider(height:1,color:skin.accent.withValues(alpha:.16)),
        ...actionItems.map((action){
        final color=action['color'] as Color;
        return InkWell(
         onTap:(){
          Navigator.pop(dialogContext);
          unawaited(_messageActions(anchorContext,message,mine,type,body,presetChoice:action['id'] as String));
         },
         borderRadius:BorderRadius.circular(10),
         child:Container(
          height:43,
          padding:const EdgeInsets.symmetric(horizontal:12),
          alignment:Alignment.center,
          child:Row(children:[
           Icon(action['icon'] as IconData,color:color,size:18),
           const SizedBox(width:11),
           Expanded(child:Text(action['label'] as String,textAlign:TextAlign.start,style:TextStyle(color:color,fontSize:13,fontWeight:FontWeight.w700))),
          ]),
         ),
        );
       }),
       ],
      ),
     ),
    )),
   ])),
  );
  if(mounted&&highlightedMessageId==messageId)setState(()=>highlightedMessageId=null);
  if(mounted)setState(()=>_messageActionFocusActive=false);
 }

 Future<void> _messageActions(BuildContext anchorContext,Map<String,dynamic> message,bool mine,String type,String body,{String? presetChoice}) async{
  final id=message['id'].toString();
  final isPinned=pinnedMessageIds.contains(id);
  String? choice=presetChoice;
  if(choice==null){
  final anchor=anchorContext.findRenderObject() as RenderBox?;
  final overlay=Overlay.of(context).context.findRenderObject() as RenderBox?;
  if(anchor==null||overlay==null)return;
  final topLeft=anchor.localToGlobal(Offset.zero,ancestor:overlay);
  final bottomRight=anchor.localToGlobal(anchor.size.bottomRight(Offset.zero),ancestor:overlay);
  final rect=Rect.fromPoints(topLeft,bottomRight);
  final screen=MediaQuery.of(context).size;
  final menuWidth=math.min(158.0,screen.width*.44);
  final right=screen.width-rect.right;
  final menuLeft=right>=menuWidth+10?rect.right+6:math.max(6.0,rect.left-menuWidth-6);
  final itemCount=4+(type=='sticker'&&widget.spaceId!=null?1:0)+(mine&&type=='text'?1:0)+(mine?1:0);
  final menuHeight=itemCount*37.0+8;
  final menuTop=(rect.center.dy-menuHeight/2).clamp(8.0,screen.height-menuHeight-8);
  final position=RelativeRect.fromLTRB(menuLeft,menuTop,screen.width-menuLeft-menuWidth,screen.height-menuTop-1);
  choice=await showMenu<String>(
   context:context,
   position:position,
   elevation:12,
   color:skin.partner,
   shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12),side:BorderSide(color:skin.accent.withValues(alpha:.20),width:.7)),
   constraints:BoxConstraints.tightFor(width:menuWidth),
   items:[
    _messageMenuItem('copy',t('نسخ','Copy'),Icons.copy_rounded),
    _messageMenuItem('pin',isPinned?t('إلغاء التثبيت','Unpin'):t('تثبيت','Pin'),isPinned?Icons.push_pin_outlined:Icons.push_pin_rounded),
    _messageMenuItem('reply',t('رد','Reply'),Icons.reply_rounded),
    if(type=='sticker'&&widget.spaceId!=null)_messageMenuItem('favorite',t('إضافة إلى المفضلة','Add to favorites'),Icons.star_rounded,color:const Color(0xFFFFD66B)),
    if(mine&&type=='text')_messageMenuItem('edit',t('تعديل','Edit'),Icons.edit_rounded),
    _messageMenuItem('local',t('حذف لديك','Delete for me'),Icons.delete_outline_rounded,color:Colors.orangeAccent),
    if(mine)_messageMenuItem('everyone',t('حذف لدى الجميع','Delete for everyone'),Icons.delete_forever_rounded,color:Colors.redAccent),
   ],
  );
  }
  if(choice==null)return;
  if(choice=='copy'){await Clipboard.setData(ClipboardData(text:type=='text'?body:(message['file_name']??body.split('/').last).toString()));_show(t('تم النسخ','Copied'));return;}
  if(choice=='reply'){setState(()=>replyTo=message);return;}
  if(choice=='favorite'){
   try{
    final sticker=await db.from('duo_stickers').select('id').eq('space_id',widget.spaceId!).eq('storage_path',body).maybeSingle();
    if(sticker==null)throw StateError('Sticker is not in the shared library');
    await db.from('duo_sticker_favorites').upsert({'sticker_id':sticker['id'],'user_id':uid},onConflict:'sticker_id,user_id',ignoreDuplicates:true);
    _show(t('أُضيف الملصق إلى المفضلة','Sticker added to favorites'));
   }catch(_){_show(t('تعذر إضافة الملصق للمفضلة؛ تأكد أنه من مكتبة OURS','Could not favorite this sticker; make sure it is from the OURS library'));}
   return;
  }
  if(choice=='pin'){
   try{
    if(isPinned){await db.from('ours_direct_message_pins').delete().eq('message_id',id).eq('user_id',uid);if(mounted)setState(()=>pinnedMessageIds.remove(id));_show(t('تم إلغاء تثبيت الرسالة','Message unpinned'));}
    else{
     // Replace the current pin for this user in this conversation before adding the new one.
     await db.from('ours_direct_message_pins').delete().eq('conversation_id',widget.conversationId).eq('user_id',uid);
     await db.from('ours_direct_message_pins').insert({'message_id':id,'conversation_id':widget.conversationId,'user_id':uid});
     if(mounted)setState(()=>pinnedMessageIds..clear()..add(id));
     _show(t('تم تثبيت الرسالة','Message pinned'));
    }
   }catch(e){_show(t('تعذر تثبيت الرسالة. تأكد من تطبيق تحديث قاعدة البيانات.','Could not pin message. Make sure the database migration is applied.'));}
   return;
  }
  if(choice=='edit'){
   final controller=TextEditingController(text:body);
   final edited=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:skin.partner,title:Text(t('تعديل الرسالة','Edit message'),style:TextStyle(color:skin.accent)),content:TextField(controller:controller,autofocus:true,maxLines:5,minLines:1,decoration:InputDecoration(hintText:t('اكتب التعديل','Edit your message'))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(t('حفظ','Save')))]));
   controller.dispose();if(edited==null||edited.isEmpty||edited==body)return;
   try{final editedAt=DateTime.now().toUtc().toIso8601String();final saved=await db.from('duo_direct_messages').update({'body':edited,'edited_at':editedAt}).eq('id',id).eq('sender_id',uid).select('id,body,edited_at').maybeSingle();if(saved==null)throw StateError('Message was not updated. Check update permissions.');if(mounted){final index=messages.indexWhere((m)=>m['id'].toString()==id);if(index>=0)setState((){messages[index]['body']=saved['body'];messages[index]['edited_at']=saved['edited_at'];});}_show(t('تم تعديل الرسالة','Message edited'));}catch(e){_show(t('تعذر تعديل الرسالة: $e','Could not edit message: $e'));}
   return;
  }
  try{
   if(choice=='local'){
    await db.from('ours_direct_message_hides').insert({'message_id':id,'user_id':uid});
    await db.from('ours_direct_message_pins').delete().eq('message_id',id).eq('user_id',uid);
    hiddenIds.add(id);
    if(mounted)setState((){messages.removeWhere((m)=>m['id'].toString()==id);pinnedMessageIds.remove(id);});
    await _persistChatCache();
   }else{
    await db.from('duo_direct_messages').delete().eq('id',id).eq('sender_id',uid);
    // Remove any pin referencing this message for both participants.
    await db.from('ours_direct_message_pins').delete().eq('message_id',id);
    if(['image','view_once','view_twice','video','audio','file'].contains(type)){try{await db.storage.from(_bucket).remove([body]);}catch(_){}}
    if(mounted)setState((){messages.removeWhere((m)=>m['id'].toString()==id);pinnedMessageIds.remove(id);});
    await _persistChatCache();
   }
  }catch(e){_show(t('تعذر حذف الرسالة: $e','Could not delete message: $e'));}
 }
 PopupMenuItem<String> _messageMenuItem(String value,String label,IconData icon,{Color? color})=>PopupMenuItem<String>(
  value:value,
  height:37,
  padding:const EdgeInsets.symmetric(horizontal:10),
  child:Row(children:[
   Icon(icon,size:15,color:color??skin.accent),
   const SizedBox(width:9),
   Expanded(child:Text(label,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:color??Colors.white,fontSize:12,fontWeight:FontWeight.w600))),
  ]),
 );
 void _jumpToMessage(String id){
  final index=messages.indexWhere((m)=>m['id'].toString()==id);
  if(index<0||!scroll.hasClients)return;
  final target=(index*150.0).clamp(0.0,scroll.position.maxScrollExtent);
  scroll.animateTo(target,duration:const Duration(milliseconds:320),curve:Curves.easeOutCubic);
  setState(()=>highlightedMessageId=id);
  Future<void>.delayed(const Duration(seconds:2),(){if(mounted&&highlightedMessageId==id)setState(()=>highlightedMessageId=null);});
 }
 Future<void> _searchMessages() async{
  final controller=TextEditingController();
  final query=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:const Color(0xFF211D30),title:Text(t('البحث في المحادثة','Search chat')),content:TextField(controller:controller,autofocus:true,decoration:InputDecoration(hintText:t('اكتب كلمة للبحث','Search for a word'))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(t('بحث','Search')))]));
  controller.dispose();if(query==null||query.isEmpty)return;
  final found=messages.where((m)=>(m['message_type']=='text'||m['message_type']=='sticker')&&(m['body']??'').toString().toLowerCase().contains(query.toLowerCase())).toList();
  if(!mounted)return;
  await showModalBottomSheet<void>(context:context,isScrollControlled:true,backgroundColor:const Color(0xFF211D30),builder:(ctx)=>SafeArea(child:SizedBox(height:MediaQuery.of(ctx).size.height*.65,child:Column(children:[
   Padding(padding:const EdgeInsets.all(16),child:Text(t('نتائج البحث','Search results')+' ('+found.length.toString()+')',style:const TextStyle(color:_gold,fontWeight:FontWeight.bold))),
   Expanded(child:found.isEmpty?Center(child:Text(t('لا توجد نتائج','No results'))):ListView(children:found.map((m)=>ListTile(title:Text(m['body'].toString(),maxLines:2,overflow:TextOverflow.ellipsis),subtitle:Text(_time(m['created_at'])),onTap:(){Navigator.pop(ctx);_jumpToMessage(m['id'].toString());})).toList()))
  ]))));
 }
 Future<void> _cacheRecentMedia() async{
  final candidates=messages.where((m)=>['image','video','audio','file','sticker'].contains(m['message_type'])&&!['view_once','view_twice'].contains(m['message_type'])&&(m['body']??'').toString().isNotEmpty&&(m['local_file_path']==null)).toList().reversed.take(24).toList();
  var changed=false;
  for(final row in candidates){
   final file=await _cachedMediaFile(row['body'].toString());
   if(file!=null){row['local_file_path']=file.path;changed=true;}
  }
  if(changed){await _persistChatCache();if(mounted)setState((){});}
 }
 Widget _mediaReplyComposer({required TextEditingController controller,required Map<String,dynamic> message,required VoidCallback onSend}) {
  return StatefulBuilder(builder:(composerContext,refreshComposer)=>SafeArea(top:false,child:Container(
   margin:const EdgeInsets.fromLTRB(10,4,10,6),padding:const EdgeInsets.fromLTRB(9,8,9,7),
   decoration:_oursGlassPanelDecoration(skin),
   child:Row(crossAxisAlignment:CrossAxisAlignment.center,children:[
    if(recording)IconButton(constraints:const BoxConstraints.tightFor(width:38,height:42),padding:EdgeInsets.zero,onPressed:()async{await _cancelRecording();refreshComposer((){});},tooltip:t('إلغاء التسجيل','Cancel recording'),icon:Icon(Icons.close_rounded,color:skin.accent,size:20)),
    if(!recording)IconButton(constraints:const BoxConstraints.tightFor(width:40,height:42),padding:EdgeInsets.zero,onPressed:uploading||sending?null:(){setState(()=>replyTo=message);_showAttachments();},tooltip:t('إرفاق صورة أو فيديو أو ملف أو ملصق','Attach photo, video, file or sticker'),icon:Icon(Icons.add_circle_outline_rounded,color:skin.accent,size:22)),
    Expanded(child:recording
     ?Container(padding:const EdgeInsets.symmetric(horizontal:14,vertical:11),decoration:BoxDecoration(gradient:LinearGradient(begin:AlignmentDirectional.centerStart,end:AlignmentDirectional.centerEnd,colors:[skin.partner.withValues(alpha:.92),skin.partner.withValues(alpha:.58)]),borderRadius:BorderRadius.circular(20),border:Border.all(color:skin.accent.withValues(alpha:.22))),child:Row(children:[
       Icon(Icons.graphic_eq_rounded,color:skin.accent,size:22),const SizedBox(width:10),Expanded(child:Text(t('تسجيل صوتي','Recording audio'),style:TextStyle(color:skin.accent,fontSize:12,fontWeight:FontWeight.w700))),
       Container(padding:const EdgeInsets.symmetric(horizontal:11,vertical:6),decoration:BoxDecoration(color:skin.bg.withValues(alpha:.48),borderRadius:BorderRadius.circular(12),border:Border.all(color:skin.accent.withValues(alpha:.16))),child:ValueListenableBuilder<Duration>(valueListenable:_recordingClock,builder:(context,elapsed,_)=>Text('${elapsed.inMinutes.toString().padLeft(2,'0')}:${(elapsed.inSeconds%60).toString().padLeft(2,'0')}',style:TextStyle(color:skin.accent,fontSize:15,fontWeight:FontWeight.w800,fontFeatures:const [FontFeature.tabularFigures()])))),
      ]))
     :TextField(controller:controller,minLines:1,maxLines:5,textInputAction:TextInputAction.send,textDirection:Directionality.of(context),style:const TextStyle(fontSize:14,height:1.25),textAlignVertical:TextAlignVertical.center,onSubmitted:(_)=>onSend(),decoration:InputDecoration(isDense:true,hintText:t('اكتب رسالة…','Write a message…'),hintStyle:const TextStyle(fontSize:13,height:1.25),filled:true,fillColor:skin.partner.withValues(alpha:.94),border:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.10),width:.7)),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.10),width:.7)),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.48),width:1.1)),contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:12)))),
    if(!recording)IconButton(constraints:const BoxConstraints.tightFor(width:40,height:42),padding:EdgeInsets.zero,onPressed:sending?null:()async{await _startRecording();refreshComposer((){});},tooltip:t('تسجيل صوتي','Record audio'),icon:Icon(Icons.mic_none_rounded,color:skin.accent,size:21)),
    IconButton(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,visualDensity:VisualDensity.standard,onPressed:sending?null:recording?()async{await _sendRecording();refreshComposer((){});}:onSend,style:IconButton.styleFrom(backgroundColor:skin.accent,foregroundColor:skin.bg),icon:const Icon(Icons.send_rounded,size:20),tooltip:t('إرسال','Send')),
   ]),
  )));
 }

 String _mediaSentAt(Map<String,dynamic> message){
  final sent=DateTime.tryParse(message['created_at']?.toString()??'')?.toLocal();
  if(sent==null)return '';
  final today=DateUtils.dateOnly(DateTime.now()),day=DateUtils.dateOnly(sent);
  final days=today.difference(day).inDays;
  final clock=DateFormat('h:mm a',ar?'ar':'en').format(sent);
  if(days<=0)return clock;
  if(days==1)return '${t('أمس','Yesterday')} · $clock';
  if(days<7)return '${DateFormat('EEEE',ar?'ar':'en').format(sent)} · $clock';
  return DateFormat(ar?'d MMM y':'MMM d, y',ar?'ar':'en').format(sent);
 }
 String _mediaSenderName(Map<String,dynamic> message)=>message['sender_id']==uid?t('أنت','You'):(localPartnerName??widget.partnerName);

 Future<void> _mediaViewerAction(String action,Map<String,dynamic> message,{required bool video,String? url,File? localFile,required VoidCallback close})async{
  final id=message['id']?.toString()??'',path=(message['body']??'').toString();
  final type=(message['message_type']??(video?'video':'image')).toString(),mine=message['sender_id']==uid;
  try{
   if(action=='save'){
    if(video){
     if(localFile!=null){final bytes=await localFile.readAsBytes();final ext=(message['file_name']?.toString().split('.').last??'mp4');final tempDir=await getTemporaryDirectory();final temp=File('${tempDir.path}/OURS_video_${DateTime.now().millisecondsSinceEpoch}.$ext');await temp.writeAsBytes(bytes,flush:true);try{await Gal.putVideo(temp.path);}finally{if(await temp.exists())await temp.delete();}_show(t('تم حفظ الفيديو في معرض الجهاز','Video saved to device gallery'));}
     else{await _saveVideoLocally(path,fileName:message['file_name']?.toString());}
    }else if(localFile!=null){final bytes=await localFile.readAsBytes();final ext=(message['file_name']?.toString().split('.').last??'jpg');await Gal.putImageBytes(bytes,name:'OURS_image_${DateTime.now().millisecondsSinceEpoch}');_show(t('تم حفظ الصورة في معرض الجهاز','Image saved to device gallery'));}
    else if(url!=null){await _saveImageLocally(url);}
    return;
   }
   if(action=='chat'){close();if(id.isNotEmpty)_jumpToMessage(id);return;}
   if(action=='reply'){close();if(mounted)setState(()=>replyTo=Map<String,dynamic>.from(message));_bottom();return;}
   if(action=='sticker'&&!video){
    final bytes=localFile!=null?await localFile.readAsBytes():await _downloadImage(url!);
    final sticker=await showDialog<Uint8List>(context:context,barrierDismissible:false,builder:(_)=>_StickerMakerDialog(bytes:bytes,skin:skin,ar:Directionality.of(context)==ui.TextDirection.rtl));
    if(sticker!=null&&sticker.isNotEmpty){
     await _upload(sticker,'OURS_sticker_${DateTime.now().millisecondsSinceEpoch}.png','sticker');
     if(mounted)_show(t('تم إنشاء الملصق وإرساله بخلفية شفافة وبدون إطار','Sticker created and sent with a transparent background and no border'));
    }
    return;
   }
   if(action=='delete'){close();await _messageActions(context,message,mine,type,path,presetChoice:mine?'everyone':'local');}
  }catch(e){if(mounted)_show(t('تعذر تنفيذ الخيار: $e','Could not complete this action: $e'));}
 }

 Widget _mediaViewerHeader(BuildContext dialogContext,Map<String,dynamic> message,{required bool video,String? url,File? localFile,required VoidCallback close}){
  final temporary=['view_once','view_twice'].contains(message['message_type']?.toString());
  final items=<PopupMenuEntry<String>>[
   if(!temporary)PopupMenuItem(value:'save',child:Row(children:[Icon(Icons.download_rounded,color:skin.accent,size:18),const SizedBox(width:10),Text(t('حفظ','Save'),style:const TextStyle(color:Colors.white))])),
   PopupMenuItem(value:'chat',child:Row(children:[Icon(Icons.chat_bubble_outline_rounded,color:skin.accent,size:18),const SizedBox(width:10),Text(t('إظهار في المحادثة','Show in chat'),style:const TextStyle(color:Colors.white))])),
   if(!video&&!temporary)PopupMenuItem(value:'sticker',child:Row(children:[Icon(Icons.sticky_note_2_outlined,color:skin.accent,size:18),const SizedBox(width:10),Text(t('إنشاء ملصق','Create sticker'),style:const TextStyle(color:Colors.white))])),
   PopupMenuItem(value:'reply',child:Row(children:[Icon(Icons.reply_rounded,color:skin.accent,size:18),const SizedBox(width:10),Text(t('رد','Reply'),style:const TextStyle(color:Colors.white))])),
   PopupMenuItem(value:'delete',child:Row(children:[Icon(Icons.delete_outline_rounded,color:Colors.redAccent,size:18),const SizedBox(width:10),Text(t('حذف','Delete'),style:const TextStyle(color:Colors.redAccent))])),
  ];
  return Padding(padding:const EdgeInsets.fromLTRB(8,4,8,5),child:Row(textDirection:Directionality.of(context),children:[
   IconButton(tooltip:t('رجوع','Back'),onPressed:close,padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:40,height:42),icon:const Icon(Icons.arrow_back_ios_new_rounded,color:Colors.white,size:21)),
   const SizedBox(width:7),
   Expanded(child:Directionality(textDirection:Directionality.of(context),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(_mediaSenderName(message),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:14,fontWeight:FontWeight.w800)),
    const SizedBox(height:2),Text(_mediaSentAt(message),maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white.withValues(alpha:.64),fontSize:10.5,fontWeight:FontWeight.w500)),
   ]))),
   if(!video&&!temporary)IconButton(tooltip:t('التعديل والرسم','Edit and draw'),onPressed:()async{try{final bytes=localFile!=null?await localFile.readAsBytes():await _downloadImage(url!);if(!dialogContext.mounted)return;Navigator.pop(dialogContext);await showDialog<void>(context:context,builder:(_)=>_ImageMarkupDialog(bytes:bytes,skin:skin,ar:ar));}catch(_){_show(t('تعذر فتح أدوات التعديل','Could not open image editor'));}},padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:42,height:42),icon:Icon(Icons.draw_rounded,color:skin.accent,size:22)),
   PopupMenuButton<String>(tooltip:t('المزيد','More'),color:skin.partner,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(17),side:BorderSide(color:skin.accent.withValues(alpha:.24))),icon:const Icon(Icons.more_vert_rounded,color:Colors.white,size:24),onSelected:(value)=>unawaited(_mediaViewerAction(value,message,video:video,url:url,localFile:localFile,close:close)),itemBuilder:(_)=>items),
  ]));
 }

 Future<void> _openImageActions(String url,{String? messageId,File? localFile}) async{
  if(!mounted)return;
  final message=messageId==null?null:messages.firstWhere((m)=>m['id'].toString()==messageId,orElse:()=>{});
  if(message==null||message.isEmpty){_show(t('تعذر العثور على الصورة','Image message not found'));return;}
  final replyController=TextEditingController();
  await showDialog<void>(context:context,barrierColor:Colors.black,builder:(dialogContext)=>Dialog.fullscreen(backgroundColor:const Color(0xFF08070D),child:SafeArea(child:Column(children:[
   _mediaViewerHeader(dialogContext,message,video:false,url:url,localFile:localFile,close:()=>Navigator.pop(dialogContext)),
   Expanded(child:LayoutBuilder(builder:(ctx,c)=>InteractiveViewer(minScale:1,maxScale:5,panEnabled:true,child:SizedBox(width:c.maxWidth,height:c.maxHeight,child:localFile!=null?Image.file(localFile,fit:BoxFit.contain,filterQuality:FilterQuality.high,errorBuilder:(_,__,___)=>Center(child:Text(t('تعذر تحميل الصورة','Image failed to load'),style:const TextStyle(color:Colors.white)))):Image.network(url,fit:BoxFit.contain,filterQuality:FilterQuality.high,errorBuilder:(_,__,___)=>Center(child:Text(t('تعذر تحميل الصورة','Image failed to load'),style:const TextStyle(color:Colors.white)))))))),
   _mediaReplyComposer(controller:replyController,message:message,onSend:(){final text=replyController.text.trim();if(text.isEmpty||sending)return;Navigator.pop(dialogContext);if(!mounted)return;setState(()=>replyTo=Map<String,dynamic>.from(message));input.text=text;_sendText();}),
  ]))));
  replyController.dispose();
 }


 Future<Uint8List> _downloadImage(String url)async{
  final client=HttpClient();try{final request=await client.getUrl(Uri.parse(url));final response=await request.close();if(response.statusCode<200||response.statusCode>=300)throw Exception('download');final chunks=<int>[];await for(final chunk in response)chunks.addAll(chunk);return Uint8List.fromList(chunks);}finally{client.close();}
 }
 Future<void> _saveImageLocally(String url)async{
  try{final bytes=await _downloadImage(url);await Gal.putImageBytes(bytes,name:'OURS_image_${DateTime.now().millisecondsSinceEpoch}');if(mounted)_show(t('تم حفظ الصورة في معرض الجهاز','Image saved to device gallery'));}
  catch(_){if(mounted)_show(t('تعذر حفظ الصورة، تحقق من الإذن أو مساحة التخزين','Could not save image. Check permission or storage'));}
 }
 Widget _wallpaperStudioAction(BuildContext ctx,{required IconData icon,required String title,required String subtitle,required Color accent,required VoidCallback onTap,bool danger=false}) {
  return Material(color:Colors.transparent,child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(17),child:Container(
   padding:const EdgeInsets.symmetric(horizontal:13,vertical:12),
   decoration:BoxDecoration(color:accent.withValues(alpha:.075),borderRadius:BorderRadius.circular(17),border:Border.all(color:accent.withValues(alpha:.18))),
   child:Row(children:[Container(width:38,height:38,decoration:BoxDecoration(color:accent.withValues(alpha:.13),borderRadius:BorderRadius.circular(12)),child:Icon(icon,color:accent,size:20)),const SizedBox(width:11),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:TextStyle(color:danger?accent:Colors.white,fontWeight:FontWeight.w800,fontSize:12)),const SizedBox(height:3),Text(subtitle,style:TextStyle(color:Colors.white.withValues(alpha:.55),fontSize:10))])),Icon(Icons.chevron_right_rounded,color:accent.withValues(alpha:.7))])
  )));
 }
 Future<void> _openLibraryItem(Map<String,dynamic> message) async{
  final type=message['message_type']?.toString()??'';
  final path=message['body']?.toString()??'';
  if(type=='view_once'||type=='view_twice'){await _consumeTemporaryMedia(message['id'].toString());return;}
  if(type=='image'){
   try{final local=message['local_file_path']?.toString();if(local!=null&&await File(local).exists()){await _openImageActions('',messageId:message['id'].toString(),localFile:File(local));}else{final cached=await _cachedMediaFile(path);if(cached!=null){message['local_file_path']=cached.path;await _persistChatCache();await _openImageActions('',messageId:message['id'].toString(),localFile:cached);}else{final url=await _signed(path);await _openImageActions(url,messageId:message['id'].toString());}}}
   catch(_){_show(t('تعذر فتح الصورة. تحقق من الاتصال.','Could not open image. Check your connection.'));}
   return;
  }
  if(type=='video'||message['mime_type']?.toString().startsWith('video/')==true){final local=message['local_file_path']?.toString();if(local!=null&&await File(local).exists()){await _playVideo(path,messageId:message['id'].toString(),localFile:File(local));}else{await _playVideo(path,messageId:message['id'].toString());}return;}
  await _openFile(path);
 }
 Future<void> _showChatLibrary(String kind) async{
  final found=messages.where((m){final type=m['message_type']?.toString()??'';final video=m['mime_type']?.toString().startsWith('video/')==true||type=='video';return kind=='media'?(['image','view_once','view_twice'].contains(type)||video):(!video&&['file','audio'].contains(type));}).toList().reversed.toList();
  await showModalBottomSheet<void>(context:context,isScrollControlled:true,backgroundColor:Colors.transparent,builder:(ctx)=>SafeArea(child:Container(
   height:MediaQuery.of(ctx).size.height*.80,margin:const EdgeInsets.fromLTRB(8,0,8,8),
   decoration:BoxDecoration(color:const Color(0xFF211D30),borderRadius:BorderRadius.circular(26),border:Border.all(color:skin.accent.withValues(alpha:.22))),
   child:Column(children:[
    Padding(padding:const EdgeInsets.fromLTRB(18,13,14,12),child:Row(children:[
     Container(width:40,height:40,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.12),borderRadius:BorderRadius.circular(13)),child:Icon(kind=='media'?Icons.photo_library_rounded:Icons.folder_rounded,color:skin.accent)),
     const SizedBox(width:11),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(kind=='media'?t('الوسائط المرسلة','Shared media'):t('الملفات','Files'),style:TextStyle(color:skin.accent,fontWeight:FontWeight.w900,fontSize:16)),
      Text('${found.length} ${t('عنصر','items')}',style:TextStyle(color:Colors.white.withValues(alpha:.55),fontSize:10))
     ])),
     IconButton(onPressed:()=>Navigator.pop(ctx),icon:Icon(Icons.close_rounded,color:skin.accent))
    ])),
    Divider(height:1,color:skin.accent.withValues(alpha:.12)),
    Expanded(child:found.isEmpty?Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
     Icon(kind=='media'?Icons.photo_library_outlined:Icons.folder_open_rounded,size:42,color:skin.accent.withValues(alpha:.5)),
     const SizedBox(height:10),Text(t('لا توجد عناصر بعد','Nothing shared yet'),style:TextStyle(color:Colors.white.withValues(alpha:.65)))
    ])):kind=='media'?GridView.builder(
     padding:const EdgeInsets.all(12),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:3,crossAxisSpacing:9,mainAxisSpacing:9,childAspectRatio:.88),
     itemCount:found.length,itemBuilder:(context,index){
      final m=found[index],type=(m['message_type']??'').toString(),path=(m['body']??'').toString();
      final temporary=type=='view_once'||type=='view_twice';
      final video=type=='video'||m['mime_type']?.toString().startsWith('video/')==true;
      return Material(color:const Color(0xFF302A40),borderRadius:BorderRadius.circular(15),clipBehavior:Clip.antiAlias,child:InkWell(
       onTap:(){Navigator.pop(ctx);_openLibraryItem(m);},
       child:Stack(fit:StackFit.expand,children:[
        if(type=='image'&&!temporary&&path.isNotEmpty)FutureBuilder<String>(future:_signed(path),builder:(context,snapshot)=>snapshot.hasData?Image.network(snapshot.data!,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Container(color:skin.partner,child:Icon(Icons.broken_image_outlined,color:skin.accent))):Container(color:skin.partner,child:Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:1.8))))
        else if(video&&!temporary&&path.isNotEmpty)FutureBuilder<String>(future:_signed(path),builder:(context,snapshot)=>snapshot.hasData?_LibraryVideoPreview(url:snapshot.data!,accent:skin.accent,maxWidth:(MediaQuery.of(context).size.width-42)/3,maxHeight:105):Container(color:skin.partner,child:Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:1.8))))
        else DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[skin.partner,skin.bg,skin.accent.withValues(alpha:.22)])),child:Center(child:Icon(temporary?Icons.timer_outlined:(video?Icons.play_circle_fill_rounded:Icons.insert_drive_file_rounded),color:Colors.white.withValues(alpha:.9),size:35))),
        DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.transparent,Colors.black.withValues(alpha:.68)]))),
        PositionedDirectional(start:7,end:7,bottom:7,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         if(video)Row(children:[const Icon(Icons.play_arrow_rounded,color:Colors.white,size:13),Text(t('فيديو','Video'),style:const TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.w700))])
         else if(temporary)Text(t('مؤقتة','Temporary'),style:const TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.w700)),
         Text(_time(m['created_at']),maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white.withValues(alpha:.85),fontSize:9))
        ]))
       ])
      ));
     }
    ):ListView.separated(
     padding:const EdgeInsets.all(12),itemCount:found.length,separatorBuilder:(_,__)=>Divider(color:skin.accent.withValues(alpha:.10)),
     itemBuilder:(context,index){final m=found[index];return ListTile(
      contentPadding:const EdgeInsets.symmetric(horizontal:8,vertical:3),
      leading:Container(width:44,height:44,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.12),borderRadius:BorderRadius.circular(13)),child:Icon(m['message_type']=='audio'?Icons.audio_file_rounded:Icons.insert_drive_file_outlined,color:skin.accent)),
      title:Text((m['file_name']??(m['body']??'').toString().split('/').last).toString(),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700)),
      subtitle:Text(_time(m['created_at']),style:TextStyle(color:skin.accent.withValues(alpha:.75),fontSize:10)),
      trailing:Icon(Icons.open_in_new_rounded,color:skin.accent,size:18),
      onTap:(){Navigator.pop(ctx);_openLibraryItem(m);}
     );}
    ))
   ])
  )));
 }
   @override void dispose(){_outboxTimer?.cancel();typingTimer?.cancel();recordingTimer?.cancel();if(typingSent&&liveChannel!=null)unawaited(liveChannel!.sendBroadcastMessage(event:'typing',payload:{'user_id':uid,'typing':false}).then<void>((_){}));if(liveChannel!=null){unawaited(liveChannel!.untrack().then<void>((_){}));db.removeChannel(liveChannel!);}input.dispose();scroll.dispose();recorder?.dispose();_recordingClock.dispose();if(channel!=null)db.removeChannel(channel!);if(wallpaperChannel!=null)db.removeChannel(wallpaperChannel!);super.dispose();}
 @override Widget build(BuildContext context){
  final me=db.auth.currentUser!.id;
  return Scaffold(backgroundColor:skin.bg,appBar:AppBar(backgroundColor:Colors.transparent,flexibleSpace:AnimatedOpacity(opacity:_messageActionFocusActive ? 0.16 : 1.0,duration:const Duration(milliseconds:150),child:Padding(padding:const EdgeInsets.fromLTRB(10,4,10,6),child:DecoratedBox(decoration:_oursGlassPanelDecoration(skin)))), elevation:0, scrolledUnderElevation:0, toolbarHeight:66, centerTitle:true, surfaceTintColor:Colors.transparent, 
   leadingWidth:48,
   leading:AnimatedOpacity(opacity:_messageActionFocusActive ? 0.16 : 1.0,duration:const Duration(milliseconds:150),child:Padding(padding:const EdgeInsetsDirectional.only(start:5),child:IconButton(tooltip:t('رجوع','Back'),onPressed:()=>Navigator.maybePop(context),padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:36,height:36),icon:Icon(Icons.arrow_back_ios_new_rounded,color:skin.accent,size:19)))),
   titleSpacing:0,
   title:AnimatedOpacity(opacity:_messageActionFocusActive ? 0.16 : 1.0,duration:const Duration(milliseconds:150),child:InkWell(
    borderRadius:BorderRadius.circular(16),
    onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>OursProfilePage(userId:widget.partnerId))),
    child:Row(children:[
     FutureBuilder<Map<String,dynamic>?>(
      future:db.from('duo_profiles').select('*').eq('user_id',widget.partnerId).maybeSingle(),
      builder:(context,snapshot){
       final profile=snapshot.data??<String,dynamic>{};
       final raw=(profile['avatar_url']??profile['photo_url']??profile['avatar']??profile['profile_image']??'').toString();
       return Stack(clipBehavior:Clip.none,children:[
        CircleAvatar(
         radius:22,
         backgroundColor:skin.partner,
         backgroundImage:raw.startsWith('http')?NetworkImage(raw):null,
         child:raw.startsWith('http')?null:Icon(Icons.person_rounded,color:skin.accent,size:23),
        ),
        PositionedDirectional(end:-1,bottom:-1,child:Container(
         width:11,height:11,
         decoration:BoxDecoration(color:partnerOnline?const Color(0xFF55D98B):const Color(0xFF858594),shape:BoxShape.circle,border:Border.all(color:skin.bg,width:2)),
        )),
       ]);
      }),
     const SizedBox(width:11),
     Expanded(child:Column(
      mainAxisSize:MainAxisSize.min,
      crossAxisAlignment:CrossAxisAlignment.start,
      children:[
       Text(localPartnerName??widget.partnerName,maxLines:1,overflow:TextOverflow.ellipsis,
        style:TextStyle(color:skin.accent,fontSize:15,fontWeight:FontWeight.w800)),
       const SizedBox(height:3),
       Text(_presenceLabel(),maxLines:1,overflow:TextOverflow.ellipsis,
        style:TextStyle(color:skin.accent.withValues(alpha:.72),fontSize:10.5,fontWeight:FontWeight.w500)),
      ],
     )),
    ]),
   )),
   actions:[AnimatedOpacity(opacity:_messageActionFocusActive ? 0.16 : 1.0,duration:const Duration(milliseconds:150),child:Row(mainAxisSize:MainAxisSize.min,children:[
    _oursHeaderCircleButton(icon:Icons.call_outlined,accent:skin.accent,tooltip:t('اتصال صوتي','Voice call'),onPressed:()=>_callInfo(false)),
    _oursHeaderCircleButton(icon:Icons.videocam_outlined,accent:skin.accent,tooltip:t('اتصال مرئي','Video call'),onPressed:()=>_callInfo(true),iconSize:20),
    _oursHeaderCircleButton(icon:Icons.more_vert_rounded,accent:skin.accent,tooltip:t('تفاصيل المحادثة','Chat details'),onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>StatefulBuilder(builder:(detailsContext,refreshDetails)=>_ChatDetailsPage(
     partnerId:widget.partnerId,partnerName:localPartnerName??widget.partnerName,skin:skin,conversationId:widget.conversationId,messageFontFamily:_messageFontFamily,onMessageFontChanged:_setMessageFont,
     profile:()=>OursProfilePage(userId:widget.partnerId),nickname:_changeLocalNickname,
     search:_searchMessages,media:()=>_showChatLibrary('media'),files:()=>_showChatLibrary('files'),
     themes:()async{await _chooseSkin();refreshDetails((){});},wallpaper:_chooseWallpaper)))),iconSize:20),
   ])),],
  ),
  body:Stack(children:[
    if(wallpaperPath==null)Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_ChatAtmospherePainter(skin)))),
    if(wallpaperPath!=null)Positioned.fill(child:IgnorePointer(child:ClipRect(child:Transform.translate(offset:Offset(wallpaperOffsetX,wallpaperOffsetY),child:Transform.rotate(angle:wallpaperRotation,child:Transform.scale(scale:wallpaperZoom,child:Opacity(opacity:(.55+wallpaperOpacity).clamp(.55,1.0),child:Image.file(File(wallpaperPath!),fit:BoxFit.cover,errorBuilder:(_,__,___)=>CustomPaint(painter:_ChatAtmospherePainter(skin)))))))))),
    if(wallpaperPath!=null)Positioned.fill(child:IgnorePointer(child:ColoredBox(color:skin.bg.withValues(alpha:wallpaperDim)))),
    Positioned.fill(child:IgnorePointer(child:_oursAtmosphereDepth(skin))),
    Column(children:[
    if(pinnedMessageIds.isNotEmpty)Padding(padding:const EdgeInsets.fromLTRB(10,6,10,2),child:InkWell(onTap:(){final pinned=messages.where((m)=>pinnedMessageIds.contains(m['id'].toString())).toList();if(pinned.isNotEmpty)_jumpToMessage(pinned.last['id'].toString());},borderRadius:BorderRadius.circular(13),child:Container(width:double.infinity,padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),decoration:BoxDecoration(color:skin.partner.withValues(alpha:.96),borderRadius:BorderRadius.circular(13),border:Border.all(color:skin.accent.withValues(alpha:.28))),child:Row(children:[Icon(Icons.push_pin_rounded,color:skin.accent,size:16),const SizedBox(width:7),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[Text(t('رسالة مثبتة','Pinned message'),style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w800)),Builder(builder:(ctx){final pinned=messages.firstWhere((m)=>pinnedMessageIds.contains(m['id'].toString()),orElse:()=>{});final type=(pinned['message_type']??'text').toString();final mime=(pinned['mime_type']??'').toString().toLowerCase();final media=(type=='view_once'||type=='view_twice')?type:(type=='image'?'image':(type=='video'||(type=='file'&&mime.startsWith('video/')))?'video':(type=='audio'||(type=='file'&&mime.startsWith('audio/')))?'audio':type=='sticker'?'sticker':'text');final label=media=='image'?t('صورة','Photo'):media=='video'?t('مقطع فيديو','Video'):media=='audio'?t('رسالة صوتية','Voice message'):media=='sticker'?t('ملصق','Sticker'):(pinned['file_name']??pinned['body']??'').toString();return _OursMessageMiniPreview(message:pinned,mediaType:media,label:label,signedUrl:media=='image'||media=='video'||(media=='sticker'&&!((pinned['body']??'').toString().startsWith('mssgs:')))||media=='view_once'||media=='view_twice'?_signed((pinned['body']??'').toString()):null,accent:skin.accent);} )])),Icon(Icons.keyboard_arrow_down_rounded,color:skin.accent)])))),
    Expanded(child:loading?Center(child:CircularProgressIndicator(color:skin.accent)):messages.isEmpty
     ?Center(child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
      Icon(Icons.forum_outlined,color:skin.accent,size:52),const SizedBox(height:12),Text(t('ابدأ محادثتكما الخاصة','Start your private conversation'),style:const TextStyle(fontSize:19)),
      const SizedBox(height:7),Text(t('رسائل وصور وملفات وتسجيلات صوتية في مكان واحد.','Messages, photos, files and voice notes in one place.'),textAlign:TextAlign.center,style:TextStyle(color:skin.accent))
     ])))
     :ListView.builder(controller:scroll,padding:const EdgeInsets.all(12),itemCount:messages.length,itemBuilder:(ctx,i){
      final m=messages[i];final mine=m['sender_id']==me;final isRtl=Directionality.of(ctx)==ui.TextDirection.rtl;final swipeSign=mine?(isRtl?1.0:-1.0):(isRtl?-1.0:1.0);final type=m['message_type']?.toString()??'text';final path=m['body']?.toString()??'';final localImagePath=m['local_file_path']?.toString();final isVideoMessage=type=='video'||(type=='file'&&m['mime_type']?.toString().startsWith('video/')==true);final isStickerMessage=type=='sticker';final isVisualMessage=type=='image'||isVideoMessage||isStickerMessage||type=='view_once'||type=='view_twice';final isReplySwipeable=type=='text'||type=='image'||isVideoMessage||type=='sticker'||type=='audio'||type=='view_once'||type=='view_twice';final isOutlinedMedia=type=='image'||isVideoMessage||type=='view_once'||type=='view_twice';
      final createdAt=DateTime.tryParse(m['created_at']?.toString()??'')?.toLocal();
      final previousAt=i>0?DateTime.tryParse(messages[i-1]['created_at']?.toString()??'')?.toLocal():null;
      final showDate=createdAt!=null&&(previousAt==null||DateUtils.dateOnly(createdAt)!=DateUtils.dateOnly(previousAt));
      final showTimeGap=createdAt!=null&&previousAt!=null&&!showDate&&createdAt.difference(previousAt)>const Duration(minutes:5);
      if(type=='wallpaper_event'){final eventBody=(m['body']??'').toString().split('|');final changed=eventBody.length>1?eventBody[1]:t('أحد الطرفين','One of you');final removed=(m['body']??'').toString().startsWith('WALLPAPER_REMOVED');return AnimatedOpacity(opacity:_messageActionFocusActive ? .16 : 1.0,duration:const Duration(milliseconds:150),child:Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Center(child:Container(padding:const EdgeInsets.symmetric(horizontal:14,vertical:8),decoration:BoxDecoration(color:skin.partner.withValues(alpha:.78),borderRadius:BorderRadius.circular(18),border:Border.all(color:skin.accent.withValues(alpha:.2))),child:Text(removed?t('أزال $changed الخلفية المشتركة',' $changed removed the shared wallpaper'):t('غيّر $changed الخلفية المشتركة',' $changed changed the shared wallpaper'),textAlign:TextAlign.center,style:TextStyle(color:skin.accent,fontSize:11,fontWeight:FontWeight.w700))))));}
      return AnimatedOpacity(
       opacity:_messageActionFocusActive&&highlightedMessageId!=m['id'].toString()? .16:1.0,
       duration:const Duration(milliseconds:150),
       curve:Curves.easeOut,
       child:Column(mainAxisSize:MainAxisSize.min,children:[
       if(showDate)Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Center(child:Container(padding:const EdgeInsets.symmetric(horizontal:13,vertical:6),decoration:BoxDecoration(color:skin.partner.withValues(alpha:.82),borderRadius:BorderRadius.circular(18),border:Border.all(color:skin.accent.withValues(alpha:.18))),child:Text(_dateLabel(createdAt),style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w700))))),
       if(showTimeGap)_oursTimeGapPill(_time(createdAt),skin),
       if(m['edited_at']!=null||pinnedMessageIds.contains(m['id'].toString()))Padding(padding:const EdgeInsets.only(bottom:3),child:Align(alignment:mine?AlignmentDirectional.centerEnd:AlignmentDirectional.centerStart,child:Row(mainAxisSize:MainAxisSize.min,children:[if(pinnedMessageIds.contains(m['id'].toString()))Icon(Icons.push_pin_rounded,size:10,color:skin.accent),if(pinnedMessageIds.contains(m['id'].toString()))const SizedBox(width:3),if(pinnedMessageIds.contains(m['id'].toString()))Text(t('مثبّتة','Pinned'),style:TextStyle(color:skin.accent,fontSize:9,fontWeight:FontWeight.w800)),if(pinnedMessageIds.contains(m['id'].toString())&&m['edited_at']!=null)const SizedBox(width:5),if(m['edited_at']!=null)Text(t('تم التعديل','Edited'),style:TextStyle(color:skin.accent.withValues(alpha:.8),fontSize:9,fontWeight:FontWeight.w600))]))),
       Builder(builder:(messageContext)=>GestureDetector(
        onLongPress:()=>_showReactionPicker(messageContext,m,mine,type,path),
        onDoubleTap:()=>_toggleReaction(m,'❤️'),
        onHorizontalDragStart:isReplySwipeable?(_){setState((){_draggingReplyMessageId=m['id'].toString();_replyDragOffset=0;});}:null,
        onHorizontalDragUpdate:isReplySwipeable?(details){
         // Own messages: right in Arabic, left in English. Partner messages: the opposite.
         final delta=(details.primaryDelta??0)*swipeSign;
         if(_draggingReplyMessageId==m['id'].toString()){
          setState(()=>_replyDragOffset=(_replyDragOffset+delta).clamp(0.0,76.0).toDouble());
         }
        }:null,
        onHorizontalDragEnd:isReplySwipeable?(details){
         final velocity=(details.primaryVelocity??0)*swipeSign;
         final shouldReply=_draggingReplyMessageId==m['id'].toString()&&(_replyDragOffset>=58||(_replyDragOffset>=22&&velocity>520));
         setState((){_draggingReplyMessageId=null;_replyDragOffset=0;if(shouldReply)replyTo=m;});
        }:null,
        onHorizontalDragCancel:isReplySwipeable?(){if(_draggingReplyMessageId==m['id'].toString())setState((){_draggingReplyMessageId=null;_replyDragOffset=0;});}:null,
        child:Stack(clipBehavior:Clip.none,alignment:AlignmentDirectional.centerStart,children:[
         if(isReplySwipeable&&_draggingReplyMessageId==m['id'].toString())
          Positioned(left:swipeSign>0?5:null,right:swipeSign<0?5:null,child:Opacity(opacity:(_replyDragOffset/58).clamp(0.0,1.0).toDouble(),child:Transform.scale(scale:(.72+(_replyDragOffset/58).clamp(0.0,1.0).toDouble()*.28),child:Icon(Icons.reply_rounded,color:skin.accent,size:22)))),
         Transform.translate(offset:Offset((_draggingReplyMessageId==m['id'].toString()?_replyDragOffset*swipeSign:0),0),child:Padding(padding:const EdgeInsets.fromLTRB(0,3,0,5),child:Align(alignment:mine?AlignmentDirectional.centerEnd:AlignmentDirectional.centerStart,child:Row(mainAxisSize:MainAxisSize.max,mainAxisAlignment:mine?MainAxisAlignment.end:MainAxisAlignment.start,crossAxisAlignment:CrossAxisAlignment.center,children:[if(mine && m['local_pending']==true && type!='audio')SizedBox(width:11,height:11,child:CircularProgressIndicator(strokeWidth:1.6,color:skin.accent)),const SizedBox(width:5),Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:mine?CrossAxisAlignment.end:CrossAxisAlignment.start,children:[if(m['reply_to']!=null&&messages.any((r)=>r['id'].toString()==m['reply_to'].toString()))Builder(builder:(context){final original=messages.firstWhere((r)=>r['id'].toString()==m['reply_to'].toString());final originalType=(original['message_type']??'text').toString();
         final originalMime=(original['mime_type']??'').toString().toLowerCase();
         
         final originalMedia=originalType=='image'||originalType=='view_once'||originalType=='view_twice'?'image':(originalType=='video'||(originalType=='file'&&originalMime.startsWith('video/')))?'video':(originalType=='audio'||(originalType=='file'&&originalMime.startsWith('audio/')))?'audio':originalType=='sticker'?'sticker':'text';
         final originalPreviewType=(originalType=='view_once'||originalType=='view_twice')?originalType:originalMedia;
         final originalText=originalMedia=='image'?t('صورة','Photo'):originalMedia=='video'?t('مقطع فيديو','Video'):originalMedia=='audio'?t('رسالة صوتية','Voice message'):originalMedia=='sticker'?t('ملصق','Sticker'):(original['file_name']??original['body']??'').toString();
         return InkWell(onTap:()=>_jumpToMessage(original['id'].toString()),borderRadius:BorderRadius.circular(10),child:Container(constraints:BoxConstraints(maxWidth:MediaQuery.of(ctx).size.width*.70),margin:const EdgeInsets.only(bottom:4),padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),decoration:BoxDecoration(color:skin.bg.withValues(alpha:.68),borderRadius:BorderRadius.circular(10),border:Border.all(color:skin.accent.withValues(alpha:.3))),child:Row(mainAxisSize:MainAxisSize.min,children:[Text(original['sender_id']==uid?t('أنت','You'):(localPartnerName??widget.partnerName),style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w800)),const SizedBox(width:6),_OursMessageMiniPreview(message:original,mediaType:originalPreviewType,label:originalText,signedUrl:originalMedia=='image'||originalMedia=='video'||(originalMedia=='sticker'&&!original['body'].toString().startsWith('mssgs:'))?_signed(original['body'].toString()):null,accent:skin.accent)])));}),PhysicalShape(clipper:isOutlinedMedia?_RoundedMediaMessageClipper():(isVisualMessage?_MediaMessageClipper():_MessageBubbleClipper()),color:isOutlinedMedia||isVisualMessage?Colors.transparent:(mine?skin.mine:skin.partner),elevation:isOutlinedMedia||isVisualMessage?0:2.5,shadowColor:Colors.black.withValues(alpha:.22),clipBehavior:Clip.antiAlias,child:Container(
         constraints:BoxConstraints(minWidth:0,maxWidth:MediaQuery.of(context).size.width*.78),padding:isOutlinedMedia||isStickerMessage?EdgeInsets.zero:(isVisualMessage?const EdgeInsets.all(2):const EdgeInsets.symmetric(horizontal:12,vertical:8)),
         decoration:isStickerMessage?null:BoxDecoration(color:isVisualMessage?Colors.transparent:(highlightedMessageId==m['id'].toString()?Color.lerp(skin.accent,skin.mine,.55):(mine?skin.mine:skin.partner)),border:Border.all(color:highlightedMessageId==m['id'].toString()?skin.accent:(isOutlinedMedia?const Color(0xFFB9B4C6).withValues(alpha:.58):(mine?skin.accent.withValues(alpha:.20):_lavender.withValues(alpha:.14))),width:highlightedMessageId==m['id'].toString()?1.5:(isOutlinedMedia ? .8 : (isVisualMessage ? 0 : .55))),borderRadius:isOutlinedMedia?BorderRadius.circular(18):(isVisualMessage?BorderRadius.circular(15):null)),
         child:IntrinsicWidth(child:Column(crossAxisAlignment:CrossAxisAlignment.center,mainAxisSize:MainAxisSize.min,children:[



          if(type=='sticker'&&path.startsWith('mssgs:'))Center(child:Image.asset('assets/ours_stickers/animated/${path.substring(6)}.gif',width:108,height:108,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent,size:42)))
          else if(type=='sticker'&&localImagePath!=null&&File(localImagePath).existsSync())Center(child:Image.file(File(localImagePath),width:108,height:108,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent,size:42)))
          else if(type=='sticker')FutureBuilder<String>(future:_signedSticker(path),builder:(c,s)=>s.hasData?Center(child:Image.network(s.data!,width:108,height:108,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent,size:42))):SizedBox(width:110,height:90,child:Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:2))))
          else if(type=='view_once'||type=='view_twice')
            ((m['view_count'] as num?)?.toInt()??0)>=((m['max_views'] as num?)?.toInt()??1)||m['viewed_at']!=null
             ?Container(
              padding:const EdgeInsets.symmetric(horizontal:13,vertical:9),
              decoration:BoxDecoration(color:skin.accent.withValues(alpha:.10),borderRadius:BorderRadius.circular(15),border:Border.all(color:skin.accent.withValues(alpha:.34),width:1)),
              child:Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.visibility_off_outlined,color:skin.accent,size:16),const SizedBox(width:7),Text(t('تمت المشاهدة','Viewed'),style:TextStyle(color:skin.accent,fontSize:12,fontWeight:FontWeight.w800))]),
             )
             :localImagePath!=null&&File(localImagePath).existsSync()
              ?InkWell(
               onTap:m['local_pending']==true?null:()=>_consumeTemporaryMedia(m['id'].toString()),
               borderRadius:BorderRadius.circular(16),
               child:ConstrainedBox(
                constraints:const BoxConstraints(maxWidth:178,maxHeight:220),
                child:ClipRRect(
                 borderRadius:BorderRadius.circular(16),
                 child:Stack(children:[
                  if(m['mime_type']?.toString().startsWith('video/')==true)
                   _TemporaryVideoAspectPreview(url:'',accent:skin.accent,file:File(localImagePath))
                  else
                   ImageFiltered(imageFilter:ImageFilter.blur(sigmaX:30,sigmaY:30),child:Image.file(File(localImagePath),fit:BoxFit.contain)),
                  Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(colors:[skin.bg.withValues(alpha:.28),skin.accent.withValues(alpha:.14),skin.partner.withValues(alpha:.40)])))),
                  Positioned.fill(child:Center(child:Padding(padding:const EdgeInsets.all(12),child:Column(mainAxisSize:MainAxisSize.min,mainAxisAlignment:MainAxisAlignment.center,children:[
                   Icon(m['mime_type']?.toString().startsWith('video/')==true?Icons.play_circle_fill_rounded:Icons.visibility_rounded,color:Colors.white,size:34),
                   const SizedBox(height:8),
                   Text(m['mime_type']?.toString().startsWith('video/')==true?t('اضغط لمشاهدة الفيديو','Tap to view video'):((m['max_views']==2)?t('اضغط لفتح · مرتين','Tap to open · twice'):t('اضغط لفتح الصورة','Tap to open image')),style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800),textAlign:TextAlign.center)
                  ])))),
                  
                 ]),
                ),
               ),
              )
              :FutureBuilder<String>(future:_signed(path),builder:(c,s)=>s.hasData
               ?InkWell(onTap:()=>_consumeTemporaryMedia(m['id'].toString()),borderRadius:BorderRadius.circular(16),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:178,maxHeight:220),child:ClipRRect(borderRadius:BorderRadius.circular(16),child:Stack(children:[
                if(m['mime_type']?.toString().startsWith('video/')==true)
                 _TemporaryVideoAspectPreview(url:s.data!,accent:skin.accent)
                else
                 ImageFiltered(imageFilter:ImageFilter.blur(sigmaX:30,sigmaY:30),child:Image.network(s.data!,fit:BoxFit.contain,color:skin.accent.withValues(alpha:.16),colorBlendMode:BlendMode.overlay)),
                Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(colors:[skin.bg.withValues(alpha:.28),skin.accent.withValues(alpha:.14),skin.partner.withValues(alpha:.40)])))),
                Positioned.fill(child:Center(child:Padding(padding:const EdgeInsets.all(12),child:Column(mainAxisSize:MainAxisSize.min,mainAxisAlignment:MainAxisAlignment.center,children:[
                 Icon(m['mime_type']?.toString().startsWith('video/')==true?Icons.play_circle_fill_rounded:Icons.visibility_rounded,color:Colors.white,size:34),
                 const SizedBox(height:8),
                 Text(m['mime_type']?.toString().startsWith('video/')==true?t('اضغط لمشاهدة الفيديو','Tap to view video'):((m['max_views']==2)?t('اضغط لفتح · مرتين','Tap to open · twice'):t('اضغط لفتح الصورة','Tap to open image')),style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800),textAlign:TextAlign.center)
                ]))))
               ]))))
               :SizedBox(width:160,height:110,child:Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:2))))
           else if(isVideoMessage&&localImagePath!=null&&File(localImagePath).existsSync())InkWell(onTap:()=>_playVideo(path,messageId:m['id'].toString(),localFile:File(localImagePath)),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:178,maxHeight:220),child:_LibraryVideoPreview(url:'',file:File(localImagePath),accent:skin.accent,maxWidth:178,maxHeight:220)))
          else if(isVideoMessage)FutureBuilder<String>(future:_signed(path),builder:(c,s){
           if(s.hasError)return InkWell(onTap:()=>_playVideo(path,messageId:m['id'].toString()),child:Container(width:180,height:102,decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(16)),child:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.play_circle_fill_rounded,color:skin.accent,size:38),const SizedBox(height:5),Text(t('تشغيل الفيديو','Play video'),style:TextStyle(color:skin.accent,fontSize:11,fontWeight:FontWeight.w700))]))));
           if(!s.hasData)return Container(width:180,height:102,decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(16)),child:Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:2)));
           return InkWell(onTap:()=>_playVideo(path,messageId:m['id'].toString()),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:178,maxHeight:220),child:_LibraryVideoPreview(url:s.data!,accent:skin.accent,maxWidth:178,maxHeight:220)));
          })
          else if(type=='image'&&localImagePath!=null&&File(localImagePath).existsSync())
            GestureDetector(
             onTap:()=>_openImageActions('',messageId:m['id'].toString(),localFile:File(localImagePath)),
             child:ClipRRect(
              borderRadius:BorderRadius.circular(18),
              child:ConstrainedBox(
               constraints:const BoxConstraints(maxWidth:178,maxHeight:220),
               child:Image.file(
                File(localImagePath),fit:BoxFit.contain,
                errorBuilder:(_,__,___)=>Padding(padding:const EdgeInsets.all(18),child:Text(t('تعذر عرض الصورة','Could not load image'),style:TextStyle(color:skin.accent))),
               ),
              ),
             ),
            )
           else if(type=='image')FutureBuilder<String>(future:_signed(path),builder:(c,s){
            if(s.hasError)return Padding(padding:const EdgeInsets.all(18),child:Text(t('تعذر تحميل الصورة','Could not load image'),style:TextStyle(color:skin.accent)));
            if(!s.hasData)return ClipRRect(borderRadius:BorderRadius.circular(18),child:Container(width:160,height:106,decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[skin.partner,skin.bg,skin.accent.withValues(alpha:.12)])),child:Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:2))));
            final url=s.data!;
            return GestureDetector(
             onTap:()=>_openImageActions(url,messageId:m['id'].toString()),
             child:ClipRRect(
              borderRadius:BorderRadius.circular(18),
              child:ConstrainedBox(
               constraints:const BoxConstraints(maxWidth:178,maxHeight:220),
               child:Image.network(
                url,fit:BoxFit.contain,
                loadingBuilder:(context,child,progress){
                 if(progress==null)return child;
                 return SizedBox(width:160,height:106,child:Center(child:CircularProgressIndicator(color:skin.accent,strokeWidth:2)));
                },
                errorBuilder:(_,__,___)=>Padding(padding:const EdgeInsets.all(18),child:Text(t('تعذر عرض الصورة','Image unavailable'),style:TextStyle(color:skin.accent))),
               ),
              ),
             ),
             );
           })
           else if(type=='file')InkWell(onTap:m['local_pending']==true?null:()=>_downloadFile(path,name:m['file_name']?.toString()),child:Row(mainAxisSize:MainAxisSize.min,children:[
           Icon(Icons.insert_drive_file_outlined,color:skin.accent,size:30),const SizedBox(width:8),
           Flexible(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text((m['file_name']??path.split('/').last.replaceFirst(RegExp(r'^\d+_'),'' )).toString(),maxLines:2,overflow:TextOverflow.ellipsis),
            Text('${((m['file_size'] as num?)?.toInt()??0)/1024>=1024?(((m['file_size'] as num?)?.toInt()??0)/1048576).toStringAsFixed(1)+' MB':(((m['file_size'] as num?)?.toInt()??0)/1024).toStringAsFixed(0)+' KB'} · ${(m['mime_type']??'').toString().split('/').last}',style:TextStyle(color:skin.accent,fontSize:10)),
            Text(t('اضغط لفتح الملف','Tap to open file'),style:TextStyle(color:skin.accent,fontSize:10))
           ]))
          ]))
          else if(type=='audio'&&m['local_pending']==true)Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.graphic_eq_rounded,color:skin.accent,size:26),const SizedBox(width:9),Text(t('جارٍ إرسال التسجيل','Sending voice message'),style:TextStyle(color:skin.accent,fontSize:11,fontWeight:FontWeight.w700))])
          else if(type=='audio')_DirectAudioBubble(path:path,skin:skin,signed:_signed,cache:_cachedMediaFile,ar:ar)
          else if(type=='text')Text(path,textAlign:TextAlign.start,textDirection:_oursMessageTextDirection(path,Directionality.of(ctx)),softWrap:true,style:_messageFontFamily=='System'?const TextStyle(color:Colors.white,fontSize:16.5,fontWeight:FontWeight.w500,height:1.32):GoogleFonts.getFont(_messageFontFamily,color:Colors.white,fontSize:16.5,fontWeight:FontWeight.w500,height:1.32))
          else Center(child:Text(path,textAlign:TextAlign.center,style:const TextStyle(color:Colors.white,fontSize:14,height:1.35))),
         ]))
        ))])])))),
         if(mine && m['read_at']!=null)
          PositionedDirectional(end:0,bottom:-15,child:Text(t('تمت المشاهدة','Seen'),style:TextStyle(color:skin.accent.withValues(alpha:.88),fontSize:9,fontWeight:FontWeight.w700))),
       ]),
      )),
      if((messageReactions[m['id'].toString()]??const <Map<String,dynamic>>[]).isNotEmpty)
       Padding(padding:const EdgeInsetsDirectional.only(top:1,bottom:4),child:Align(alignment:mine?AlignmentDirectional.centerEnd:AlignmentDirectional.centerStart,child:Padding(padding:EdgeInsetsDirectional.only(start:mine?0:10,end:mine?10:0),child:_reactionBadges(m['id'].toString())))),
       ]),
      );
     })),
     AnimatedOpacity(
      opacity:_messageActionFocusActive ? 0.16 : 1.0,
      duration:const Duration(milliseconds:150),
      child:OursMusicMiniBar(compact:true,backgroundColor:skin.partner.withValues(alpha:.96),accentColor:skin.accent,secondaryColor:skin.accent.withValues(alpha:.78)),
     ),
     if(replyTo != null && !recording)
      AnimatedOpacity(opacity:_messageActionFocusActive ? 0.16 : 1.0,duration:const Duration(milliseconds:150),child:Padding(padding:const EdgeInsets.fromLTRB(12,0,12,3),child:Container(
       padding:const EdgeInsetsDirectional.fromSTEB(10,6,6,6),decoration:_oursGlassPanelDecoration(skin,radius:15),
       child:Row(children:[
        Container(width:28,height:28,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.13),shape:BoxShape.circle,border:Border.all(color:skin.accent.withValues(alpha:.24))),child:Icon(Icons.reply_rounded,color:skin.accent,size:15)),
        const SizedBox(width:7),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
         Text(t('الرد على رسالة','Replying to message'),style:TextStyle(color:skin.accent,fontSize:9,fontWeight:FontWeight.w800)),
         const SizedBox(height:1),
         Builder(builder:(ctx){
           final replyType=(replyTo!['message_type']??'text').toString();
           final replyBody=(replyTo!['body']??'').toString();
           final isReplyImage=replyType=='image'||replyType=='view_once'||replyType=='view_twice';
           final replyLabel=replyType=='audio'?t('رسالة صوتية','Voice message')
            :isReplyImage?t('صورة','Photo')
            :(replyType=='video'||(replyType=='file'&&(replyTo!['mime_type']??'').toString().startsWith('video/')))?t('مقطع فيديو','Video')
            :replyType=='sticker'?t('ملصق','Sticker')
            :replyType=='file'?(replyTo!['file_name']??t('ملف مرفق','Attachment')).toString()
            :replyBody;
           return Row(mainAxisSize:MainAxisSize.min,children:[
            if(isReplyImage&&replyBody.isNotEmpty)FutureBuilder<String>(future:_signed(replyBody),builder:(ctx,s)=>Container(width:42,height:42,margin:const EdgeInsetsDirectional.only(end:8),decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(8)),clipBehavior:Clip.antiAlias,child:s.hasData?Image.network(s.data!,fit:BoxFit.cover,errorBuilder:(_,__,___)=>Icon(Icons.image_outlined,color:skin.accent,size:18)):Icon(Icons.image_outlined,color:skin.accent,size:18))),
             if((replyType=='video'||(replyType=='file'&&(replyTo!['mime_type']??'').toString().startsWith('video/')))&&replyBody.isNotEmpty)FutureBuilder<String>(future:_signed(replyBody),builder:(ctx,s)=>Container(width:54,height:42,margin:const EdgeInsetsDirectional.only(end:8),clipBehavior:Clip.antiAlias,decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(8)),child:s.hasData?_LibraryVideoPreview(url:s.data!,accent:skin.accent,maxWidth:54,maxHeight:42):Center(child:Icon(Icons.play_circle_outline_rounded,color:skin.accent,size:19)))),
            if(replyType=='audio')Padding(padding:const EdgeInsetsDirectional.only(end:8),child:Icon(Icons.graphic_eq_rounded,color:skin.accent,size:20)),
            if(replyType=='video'||(replyType=='file'&&(replyTo!['mime_type']??'').toString().startsWith('video/')))Padding(padding:const EdgeInsetsDirectional.only(end:8),child:Icon(Icons.play_circle_outline_rounded,color:skin.accent,size:20)),
            Expanded(child:Text(replyLabel,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white.withValues(alpha:.9),fontSize:11,height:1.15)))
           ]);
          }),
        ])),
        IconButton(constraints:const BoxConstraints.tightFor(width:28,height:28),padding:EdgeInsets.zero,onPressed:()=>setState(()=>replyTo=null),icon:Icon(Icons.close_rounded,color:skin.accent,size:15)),
       ]),
      ))),
    AnimatedOpacity(opacity:_messageActionFocusActive ? 0.16 : 1.0,duration:const Duration(milliseconds:150),child:SafeArea(top:false,child:Container(margin:const EdgeInsets.fromLTRB(10,4,10,6),padding:const EdgeInsets.fromLTRB(9,8,9,7),decoration:_oursGlassPanelDecoration(skin),
     child:recording?Row(children:[
      IconButton(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,onPressed:sending?null:_cancelRecording,tooltip:t('إلغاء التسجيل','Cancel recording'),icon:Icon(Icons.close_rounded,color:skin.accent.withValues(alpha:.82),size:21)),
      Expanded(child:Container(padding:const EdgeInsets.symmetric(horizontal:14,vertical:11),decoration:BoxDecoration(gradient:LinearGradient(begin:AlignmentDirectional.centerStart,end:AlignmentDirectional.centerEnd,colors:[skin.partner.withValues(alpha:.92),skin.partner.withValues(alpha:.58)]),borderRadius:BorderRadius.circular(20),border:Border.all(color:skin.accent.withValues(alpha:.22))),child:Row(children:[
       Icon(Icons.graphic_eq_rounded,color:skin.accent,size:22),const SizedBox(width:10),
       Expanded(child:Text(t('تسجيل صوتي','Recording audio'),style:TextStyle(color:skin.accent,fontSize:12,fontWeight:FontWeight.w700))),
       Container(padding:const EdgeInsets.symmetric(horizontal:11,vertical:6),decoration:BoxDecoration(color:skin.bg.withValues(alpha:.48),borderRadius:BorderRadius.circular(12),border:Border.all(color:skin.accent.withValues(alpha:.16))),child:Text('${recordingElapsed.inMinutes.toString().padLeft(2,'0')}:${(recordingElapsed.inSeconds%60).toString().padLeft(2,'0')}',style:TextStyle(color:skin.accent,fontSize:15,fontWeight:FontWeight.w800,fontFeatures:const [FontFeature.tabularFigures()]))),
      ]))),
      IconButton(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,onPressed:sending?null:_sendRecording,tooltip:t('إيقاف وإرسال التسجيل','Stop and send recording'),icon:Icon(Icons.send_rounded,color:skin.accent))
     ]):Column(mainAxisSize:MainAxisSize.min,children:[
      if(downloading)Padding(padding:const EdgeInsets.symmetric(horizontal:14,vertical:4),child:LinearProgressIndicator(value:downloadProgress,color:skin.accent,minHeight:2)),
      if(partnerTyping)Padding(padding:const EdgeInsetsDirectional.fromSTEB(16,0,16,6),child:Align(alignment:AlignmentDirectional.centerStart,child:Text(t('يكتب الآن…','Typing…'),style:TextStyle(color:skin.accent,fontSize:11,fontStyle:FontStyle.italic)))),
       Row(crossAxisAlignment:CrossAxisAlignment.center,children:[
      if(recording)IconButton(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,onPressed:_cancelRecording,tooltip:t('إلغاء التسجيل','Cancel recording'),icon:Icon(Icons.delete_outline_rounded,color:skin.accent,size:22)),
      if(recording)Expanded(child:Container(
       padding:const EdgeInsets.symmetric(horizontal:12,vertical:9),
       decoration:BoxDecoration(color:skin.partner.withValues(alpha:.72),borderRadius:BorderRadius.circular(22),border:Border.all(color:skin.accent.withValues(alpha:.25))),
       child:Column(mainAxisSize:MainAxisSize.min,children:[
        Row(children:[
         Container(width:9,height:9,decoration:const BoxDecoration(color:Colors.redAccent,shape:BoxShape.circle)),
         const SizedBox(width:8),
         Expanded(child:Text(t('تسجيل صوتي','Audio recording'),style:TextStyle(color:skin.accent,fontSize:12,fontWeight:FontWeight.w700))),
         Text('${recordingElapsed.inMinutes.toString().padLeft(2,'0')}:${(recordingElapsed.inSeconds%60).toString().padLeft(2,'0')}',style:TextStyle(color:skin.accent,fontSize:15,fontWeight:FontWeight.w900,fontFeatures:const [FontFeature.tabularFigures()])),
        ]),
        const SizedBox(height:7),
        ClipRRect(borderRadius:BorderRadius.circular(5),child:LinearProgressIndicator(value:null,minHeight:3,backgroundColor:skin.accent.withValues(alpha:.18),color:Colors.redAccent))
       ])
      )),
      if(!recording)IconButton(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,visualDensity:VisualDensity.standard,onPressed:uploading||sending?null:_showAttachments,tooltip:t('إرفاق صورة أو ملف أو ملصق','Attach photo, file or sticker'),icon:Icon(Icons.add_circle_outline_rounded,color:skin.accent,size:22)),
      if(!recording)Expanded(child:TextField(controller:input,minLines:1,maxLines:5,textInputAction:TextInputAction.send,textDirection:Directionality.of(context),style:const TextStyle(fontSize:14,height:1.25),textAlignVertical:TextAlignVertical.center,onChanged:_handleTyping,onSubmitted:(_)=>_sendText(),decoration:InputDecoration(isDense:true,hintText:t('اكتب رسالة…','Write a message…'),hintStyle:const TextStyle(fontSize:13,height:1.25),filled:true,fillColor:skin.partner.withValues(alpha:.94),border:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.10),width:.7)),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.10),width:.7)),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.48),width:1.1)),contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:12)))),
      if(!recording)IconButton(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,visualDensity:VisualDensity.standard,onPressed:uploading||sending?null:_startRecording,tooltip:t('تسجيل صوتي','Record audio'),icon:Icon(Icons.mic_none_rounded,color:skin.accent,size:22)),
      IconButton.filled(constraints:const BoxConstraints.tightFor(width:42,height:42),padding:EdgeInsets.zero,visualDensity:VisualDensity.standard,onPressed:recording?_sendRecording:(sending||uploading?null:_sendText),style:IconButton.styleFrom(backgroundColor:skin.accent,foregroundColor:skin.bg),icon:sending?const SizedBox(width:17,height:17,child:CircularProgressIndicator(strokeWidth:2)):Icon(recording?Icons.send_rounded:Icons.send_rounded,size:20))
     ])]))))
   ]),
  ]));
 }
}

class OursAiPage extends StatefulWidget{
 final String spaceId;const OursAiPage({super.key,required this.spaceId});
 @override State<OursAiPage> createState()=>_OursAiPageState();
}
class _OursAiPageState extends State<OursAiPage>{
 final db=Supabase.instance.client,input=TextEditingController(),scroll=ScrollController();
 final messages=<Map<String,String>>[];
 Map<String,String>? replyToMessage;
 bool sending=false,includeContext=false;String? wallpaperPath;double wallpaperOpacity=.22,wallpaperZoom=1,wallpaperRotation=0,wallpaperDim=.55,wallpaperOffsetX=0,wallpaperOffsetY=0;_ChatSkin skin=_skins.first;
 bool get ar=>Localizations.localeOf(context).languageCode=='ar';String t(String a,String e)=>ar?a:e;
 @override void initState(){super.initState();_restore();_loadAppearance();}
 Future<void> _loadAppearance()async{
  final p=await SharedPreferences.getInstance(),id=_normalizeOursSkinId(p.getString('ours_ai_skin')??'ours');
  final found=_skins.where((x)=>x.id==id);
  if(mounted)setState((){skin=found.isEmpty?_skins.first:found.first;wallpaperPath=p.getString('ours_ai_wallpaper');wallpaperOpacity=p.getDouble('ours_ai_wallpaper_opacity')??.22;wallpaperZoom=p.getDouble('ours_ai_wallpaper_zoom')??1;wallpaperRotation=p.getDouble('ours_ai_wallpaper_rotation')??0;wallpaperDim=p.getDouble('ours_ai_wallpaper_dim')??.55;wallpaperOffsetX=p.getDouble('ours_ai_wallpaper_offset_x')??0;wallpaperOffsetY=p.getDouble('ours_ai_wallpaper_offset_y')??0;});
 }
 Future<void> _chooseTheme()async{
  final selected=await showModalBottomSheet<String>(context:context,backgroundColor:const Color(0xFF100D1B),showDragHandle:true,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(14,8,14,18),child:Column(mainAxisSize:MainAxisSize.min,children:[
   Row(children:[Icon(Icons.palette_rounded,color:skin.accent,size:24),const SizedBox(width:9),Expanded(child:Text(t('أجواء OURS','OURS atmospheres'),style:TextStyle(color:skin.accent,fontSize:19,fontWeight:FontWeight.w900))),Text(t('اختر مزاجك','Choose your mood'),style:const TextStyle(color:_lavender,fontSize:10))]),
   const SizedBox(height:12),Container(width:double.infinity,padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:skin.bg,borderRadius:BorderRadius.circular(20),border:Border.all(color:skin.accent.withValues(alpha:.28))),child:Row(children:[Container(width:42,height:42,decoration:BoxDecoration(gradient:LinearGradient(colors:[skin.mine,skin.partner,skin.accent.withValues(alpha:.5)]),borderRadius:BorderRadius.circular(14)),child:Icon(Icons.chat_bubble_rounded,color:skin.accent)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t('معاينة الثيم الحالي','Current theme preview'),style:TextStyle(color:skin.accent,fontWeight:FontWeight.w800)),Text(ar?skin.ar:skin.en,style:const TextStyle(color:Colors.white,fontSize:12))]))])),
   const SizedBox(height:10),Flexible(child:GridView.builder(shrinkWrap:true,physics:const BouncingScrollPhysics(),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,mainAxisSpacing:10,crossAxisSpacing:10,childAspectRatio:1.55),itemCount:_skins.length,itemBuilder:(ctx,i){final x=_skins[i];final active=x.id==skin.id;return InkWell(onTap:()=>Navigator.pop(ctx,x.id),borderRadius:BorderRadius.circular(18),child:Container(clipBehavior:Clip.antiAlias,padding:const EdgeInsets.all(10),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),border:Border.all(color:active?x.accent:Colors.white.withValues(alpha:.14),width:active?2:1)),child:Stack(children:[Positioned.fill(child:CustomPaint(painter:_ChatAtmospherePainter(x))),Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withValues(alpha:.12),Colors.transparent,Colors.black.withValues(alpha:.42)])))),Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Container(width:9,height:9,decoration:BoxDecoration(color:x.accent,shape:BoxShape.circle)),const Spacer(),if(active)Icon(Icons.check_circle_rounded,color:x.accent,size:17)]),const Spacer(),Row(children:[Container(width:23,height:12,decoration:BoxDecoration(color:x.mine,borderRadius:BorderRadius.circular(8))),const SizedBox(width:4),Container(width:20,height:12,decoration:BoxDecoration(color:x.partner,borderRadius:BorderRadius.circular(8))),const Spacer(),Icon(Icons.auto_awesome_rounded,color:x.accent,size:15)]),const SizedBox(height:5),Text(ar?x.ar:x.en,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:11))])])));})),const SizedBox(height:6),Text(t('ألوان وخلفيات مصممة لكل مزاج','A distinct palette and atmosphere for every mood'),style:const TextStyle(color:_lavender,fontSize:10))
  ]))));
  if(selected==null)return;final p=await SharedPreferences.getInstance();await p.setString('ours_ai_skin',selected);
  if(mounted)setState(()=>skin=_skins.firstWhere((x)=>x.id==selected,orElse:()=>_skins.first));
 }
 Future<void> _chooseWallpaper()async{
  final result=await _openOursWallpaperStudio(context:context,skin:skin,t:t,currentPath:wallpaperPath,preferenceKey:'ours_ai_wallpaper',filePrefix:'ours_ai',currentOpacity:wallpaperOpacity,currentZoom:wallpaperZoom,currentRotation:wallpaperRotation,currentDim:wallpaperDim,currentOffsetX:wallpaperOffsetX,currentOffsetY:wallpaperOffsetY,previewMessages:[{'sender_id':db.auth.currentUser!.id,'message_type':'text','body':t('مرحبًا، كيف أقدر أساعدك؟','Hello, how can I help?')},{'sender_id':'ours-ai','message_type':'text','body':t('هذه معاينة لمحادثة OURS AI','Preview of OURS AI chat')}],currentUserId:db.auth.currentUser!.id,partnerName:'OURS AI');
  if(result==null)return;
  if(mounted)setState((){
   wallpaperPath=result['path'] as String?;
   wallpaperOpacity=(result['opacity'] as num).toDouble();wallpaperZoom=(result['zoom'] as num).toDouble();wallpaperRotation=(result['rotation'] as num).toDouble();wallpaperDim=(result['dim'] as num).toDouble();wallpaperOffsetX=(result['offset_x'] as num).toDouble();wallpaperOffsetY=(result['offset_y'] as num).toDouble();
  });
 }
 Future<List<Map<String,String>>> _context() async{
  final rows=await db.from('duo_messages').select('body,sender_id').eq('space_id',widget.spaceId).eq('message_type','text').isFilter('deleted_at',null).order('created_at',ascending:false).limit(20);
  return List<Map<String,dynamic>>.from(rows).reversed.map((r)=>{'sender':r['sender_id']==db.auth.currentUser!.id?(ar?'أنا':'Me'):(ar?'الشريك':'Partner'),'text':r['body'].toString()}).toList();
 }
 Future<void> _aiMessageActions(Map<String,String> message)async{
  final choice=await showModalBottomSheet<String>(context:context,backgroundColor:const Color(0xFF211B31),showDragHandle:true,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
   ListTile(leading:Icon(Icons.copy_rounded,color:skin.accent),title:Text(t('نسخ','Copy'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'copy')),
   ListTile(leading:Icon(Icons.reply_rounded,color:skin.accent),title:Text(t('رد','Reply'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'reply')),
   if(message['role']=='user')ListTile(leading:Icon(Icons.edit_rounded,color:skin.accent),title:Text(t('تعديل','Edit'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'edit')),
   ListTile(leading:const Icon(Icons.delete_outline_rounded,color:Colors.redAccent),title:Text(t('حذف','Delete'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'delete'))
  ])));
  if(choice=='copy'){await Clipboard.setData(ClipboardData(text:message['content']??''));ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تم النسخ','Copied'))));return;}
  if(choice=='reply'){setState(()=>replyToMessage=Map<String,String>.from(message));return;}
  if(choice=='delete'){setState(()=>messages.remove(message));await _persist();return;}
  if(choice=='edit'){
   final controller=TextEditingController(text:message['content']??'');
   final edited=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:skin.bg,title:Text(t('تعديل الرسالة','Edit message')),content:TextField(controller:controller,maxLines:5,autofocus:true),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(t('حفظ','Save')))]));
   controller.dispose();if(edited==null||edited.isEmpty)return;
   setState(()=>message['content']=edited);await _persist();
  }
 }
 Future<void> _send({String? preset,String task='chat'}) async{
  final text=(preset??input.text).trim();if(text.isEmpty||sending)return;
  final reply = replyToMessage;
  setState(() {
   sending = true;
   messages.add({
    'role': 'user',
    'content': text,
    'created_at': DateTime.now().toIso8601String(),
    if (reply != null) 'reply_to': reply['content'] ?? '',
    if (reply != null) 'reply_role': reply['role'] ?? 'assistant',
   });
   replyToMessage = null;
  });
  input.clear();_persist();_bottom();
  try{
   final ctx=includeContext?await _context():<Map<String,String>>[];
   final history=(messages.length>12?messages.sublist(messages.length-12):messages).map((m)=>({
    'role':m['role']??'user',
    'content':((m['reply_to']?.isNotEmpty==true)?'Replying to: ${m['reply_to']}\\n\\n':'')+(m['content']??'')
   })).toList();
   final r=await db.functions.invoke('ours-ai',body:{'space_id':widget.spaceId,'task':task,'messages':history,'context':ctx});
   final data=r.data is Map?Map<String,dynamic>.from(r.data):<String,dynamic>{};
   if(r.status!=200){final e=data['error']?.toString()??'';if(e=='GEMINI_SETUP_REQUIRED')throw Exception(t('مفتاح الذكاء الاصطناعي غير مضبوط على الخادم.','AI provider key is not configured on the server.'));
    if(e=='AI_LIMIT_REACHED')throw Exception(t('وصلنا لحد الاستخدام الحالي، حاول لاحقًا.','Usage limit reached. Try later.'));if(r.status==403)throw Exception(t('لا تملك صلاحية هذه المحادثة.','Conversation access denied.'));throw Exception(t('تعذر الاتصال بمساعد OURS.','Could not reach OURS AI.'));
   }
   final answer=data['answer']?.toString()??'';if(answer.isEmpty)throw Exception('Empty response');
   if(mounted){messages.add({'role':'assistant','content':answer,'created_at':DateTime.now().toIso8601String()});await _persist();}_bottom();
  }catch(e){
   if(mounted){final raw=e.toString().toLowerCase();final friendly=raw.contains('socket')||raw.contains('network')||raw.contains('connection')||raw.contains('timeout')?t('تعذر الاتصال بمساعد OURS. تحقق من الإنترنت وحاول مجددًا.','Could not reach OURS AI. Check your connection and retry.'):raw.contains('limit')?t('وصلنا إلى حد الاستخدام الحالي. حاول لاحقًا.','Usage limit reached. Please try later.'):t('تعذر إكمال الطلب الآن. حاول مرة أخرى.','Could not complete the request. Please retry.');messages.add({'role':'assistant','content':friendly,'created_at':DateTime.now().toIso8601String()});await _persist();}_bottom();
  }finally{if(mounted)setState(()=>sending=false);}
 }
 void _bottom()=>WidgetsBinding.instance.addPostFrameCallback((_){if(scroll.hasClients)scroll.animateTo(scroll.position.maxScrollExtent,duration:const Duration(milliseconds:220),curve:Curves.easeOut);});
 String _time(String? value){final date=DateTime.tryParse(value??'')?.toLocal();return date==null?'':_oursMessageTimestamp(date,ar);}
 String _dateLabel(DateTime date){final today=DateUtils.dateOnly(DateTime.now()),day=DateUtils.dateOnly(date);if(day==today)return t('اليوم','Today');if(day==today.subtract(const Duration(days:1)))return t('أمس','Yesterday');return _oursDate(day,ar);}
 void _jumpToMessage(int index){if(!scroll.hasClients)return;scroll.animateTo((index*155.0).clamp(0.0,scroll.position.maxScrollExtent),duration:const Duration(milliseconds:320),curve:Curves.easeOutCubic);}
 Future<void> _search()async{
  final controller=TextEditingController();
  final query=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:skin.bg,title:Text(t('البحث في محادثة AI','Search AI chat')),content:TextField(controller:controller,autofocus:true,decoration:InputDecoration(hintText:t('اكتب كلمة للبحث','Search for a word'))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(t('بحث','Search')))]));
  controller.dispose();if(query==null||query.isEmpty)return;
  final found=<int>[];for(var i=0;i<messages.length;i++){if((messages[i]['content']??'').toLowerCase().contains(query.toLowerCase()))found.add(i);}
  if(!mounted)return;
  await showModalBottomSheet<void>(context:context,backgroundColor:skin.bg,isScrollControlled:true,builder:(ctx)=>SafeArea(child:SizedBox(height:MediaQuery.of(ctx).size.height*.6,child:ListView(children:found.reversed.map((i)=>ListTile(title:Text(messages[i]['content']??'',maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white)),subtitle:Text(_time(messages[i]['created_at']),style:TextStyle(color:skin.accent)),onTap:(){Navigator.pop(ctx);_jumpToMessage(i);})).toList()))));
 }

 Future<void> _restore() async{try{final p=await SharedPreferences.getInstance();final raw=p.getString('ours_ai_history_'+db.auth.currentUser!.id);if(raw!=null){final decoded=(jsonDecode(raw) as List).map((e)=>Map<String,String>.from(e)).toList();if(mounted)setState(()=>messages.addAll(decoded));}}catch(_){} }
 Future<void> _persist() async{try{final p=await SharedPreferences.getInstance();await p.setString('ours_ai_history_'+db.auth.currentUser!.id,jsonEncode(messages.take(100).toList()));}catch(_){} }
 @override void dispose(){input.dispose();scroll.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:skin.bg,appBar:AppBar(backgroundColor:Colors.transparent,flexibleSpace:Padding(padding:const EdgeInsets.fromLTRB(10,5,10,8),child:DecoratedBox(decoration:_oursGlassPanelDecoration(skin))),elevation:0,scrolledUnderElevation:0,toolbarHeight:66,centerTitle:false,titleSpacing:0,surfaceTintColor:Colors.transparent,leadingWidth:48,leading:Padding(padding:const EdgeInsetsDirectional.only(start:5),child:IconButton(tooltip:t('رجوع','Back'),onPressed:()=>Navigator.maybePop(context),padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:36,height:36),icon:Icon(Icons.arrow_back_ios_new_rounded,color:skin.accent,size:19))),title:Row(mainAxisSize:MainAxisSize.min,children:[Container(width:40,height:40,decoration:BoxDecoration(color:skin.partner,border:Border.all(color:skin.accent.withValues(alpha:.35)),shape:BoxShape.circle),child:Icon(Icons.auto_awesome_rounded,color:skin.accent,size:20)),const SizedBox(width:9),Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('OURS AI',style:TextStyle(color:skin.accent,letterSpacing:1.3,fontWeight:FontWeight.w800,fontSize:14)),Text(t('مساعدك الذكي','Your private assistant'),style:TextStyle(color:skin.accent.withValues(alpha:.75),fontSize:10))])]),actions:[
  _oursHeaderCircleButton(icon:Icons.search,accent:skin.accent,onPressed:_search),
  _oursHeaderCircleButton(icon:Icons.palette_outlined,accent:skin.accent,onPressed:_chooseTheme),
  _oursHeaderCircleButton(icon:Icons.wallpaper_outlined,accent:skin.accent,onPressed:_chooseWallpaper)
 ]),
  body:Stack(children:[
   if(wallpaperPath==null)Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_ChatAtmospherePainter(skin)))),
   if(wallpaperPath!=null)Positioned.fill(child:IgnorePointer(child:ClipRect(child:Transform.translate(offset:Offset(wallpaperOffsetX,wallpaperOffsetY),child:Transform.rotate(angle:wallpaperRotation,child:Transform.scale(scale:wallpaperZoom,child:Opacity(opacity:(.55+wallpaperOpacity).clamp(.55,1.0),child:Image.file(File(wallpaperPath!),fit:BoxFit.cover,errorBuilder:(_,__,___)=>CustomPaint(painter:_ChatAtmospherePainter(skin)))))))))),
   if(wallpaperPath!=null)Positioned.fill(child:IgnorePointer(child:ColoredBox(color:skin.bg.withValues(alpha:wallpaperDim)))),
    Positioned.fill(child:IgnorePointer(child:_oursAtmosphereDepth(skin))),
   SafeArea(child:Column(children:[
    Container(margin:const EdgeInsets.fromLTRB(12,8,12,4),padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(15)),child:Row(children:[Icon(Icons.lock_outline_rounded,color:skin.accent,size:19),const SizedBox(width:9),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t('سياق المحادثة','Chat context'),style:const TextStyle(fontWeight:FontWeight.w700,fontSize:12,color:Colors.white)),Text(t('اختياري · مغلق افتراضيًا','Optional · off by default'),style:TextStyle(color:skin.accent,fontSize:10))])),Switch(value:includeContext,onChanged:(v)=>setState(()=>includeContext=v),activeColor:skin.accent)])),
    SizedBox(height:40,child:SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(mainAxisSize:MainAxisSize.min,children:[
     ActionChip(label:Text(t('أفكار لنا','Ideas for us')),onPressed:sending?null:()=>_send(preset:t('اقترح أنشطة مناسبة لشخصين.','Suggest activities for two people.'),task:'ideas')),
     ActionChip(label:Text(t('تلخيص المحادثة','Summarize chat')),onPressed:sending||!includeContext?null:()=>_send(preset:t('لخّص آخر محادثاتنا.','Summarize our recent chat.'),task:'summary')),
     ActionChip(label:Text(t('خطط وأهداف','Plans')),onPressed:sending?null:()=>_send(preset:t('ساعدني أضع خطة عملية لأهدافي مع خطوات صغيرة قابلة للتنفيذ.','Help me create a practical plan with small actionable steps.'),task:'organize')),
     ActionChip(label:Text(t('مساعدة دراسية','Study help')),onPressed:sending?null:()=>_send(preset:t('ساعدني أذاكر موضوعًا بطريقة مبسطة مع أسئلة تدريبية.','Help me study a topic simply with practice questions.'),task:'study')),
     ActionChip(label:Text(t('أفكار إبداعية','Brainstorm')),onPressed:sending?null:()=>_send(preset:t('اعطني أفكارًا إبداعية ومختلفة لمشاريع وأنشطة ممتعة.','Give me creative and unusual project and activity ideas.'),task:'brainstorm')),
     ActionChip(label:Text(t('فضفضة وكتابة','Journal')),onPressed:sending?null:()=>_send(preset:t('ساعدني أرتب أفكاري وأكتب ما أشعر به بطريقة واضحة.','Help me organize my thoughts and journal clearly.'),task:'journal'))
    ]))),
    Padding(padding:const EdgeInsets.all(10),child:Text(t('قد تتم معالجة سؤالك عبر مزوّد ذكاء اصطناعي خارجي. لا تفعّل سياق المحادثة إلا إذا رغبت بإرسال الرسائل الأخيرة.','Your prompt may be processed by an external AI provider. Enable chat context only if you want recent messages shared.'),textAlign:TextAlign.center,style:TextStyle(color:skin.accent,fontSize:10))),
    Divider(color:skin.accent.withValues(alpha:.2)),
    Expanded(child:ListView.builder(controller:scroll,padding:const EdgeInsets.all(14),itemCount:messages.length,itemBuilder:(c,i){
     final m=messages[i],mine=m['role']=='user',date=DateTime.tryParse(m['created_at']??'')?.toLocal(),previous=i>0?DateTime.tryParse(messages[i-1]['created_at']??'')?.toLocal():null;
     final showDate=date!=null&&(previous==null||DateUtils.dateOnly(date)!=DateUtils.dateOnly(previous));
     final showTimeGap=date!=null&&previous!=null&&!showDate&&date.difference(previous)>const Duration(minutes:5);
     final aiReplySwipeSign=mine?(Directionality.of(c)==ui.TextDirection.rtl?1.0:-1.0):(Directionality.of(c)==ui.TextDirection.rtl?-1.0:1.0);
     return Column(children:[
      if(showDate)Padding(padding:const EdgeInsets.symmetric(vertical:9),child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:5),decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(14)),child:Text(_dateLabel(date),style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w700)))),
      if(showTimeGap)_oursTimeGapPill(_time(m['created_at']),skin,vertical:8),
      Align(
       alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
       child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
         if (m['reply_to']?.isNotEmpty == true)
          Container(
           constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .72),
           margin: const EdgeInsets.only(bottom: 5),
           padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
           decoration: BoxDecoration(color: skin.partner.withValues(alpha: .82), borderRadius: BorderRadius.circular(13), border: Border.all(color: skin.accent.withValues(alpha: .30), width: .8)),
           child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(t('الرسالة الأصلية', 'Original message'), style: TextStyle(color: skin.accent, fontSize: 9, fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(m['reply_to']!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: .86), fontSize: 11)),
           ]),
          ),
         Stack(
          clipBehavior: Clip.none,
          children: [
           GestureDetector(
            onLongPress: () => _aiMessageActions(m),
            onHorizontalDragEnd: (details) {
             final velocity=(details.primaryVelocity??0)*aiReplySwipeSign;
             if(velocity>350)setState(()=>replyToMessage=Map<String,String>.from(m));
            },
            child: _OursUnifiedMessageSurface(
             skin: skin,
             isMine: mine,
             child: Text(m['content'] ?? '', textAlign: TextAlign.start, textDirection: _oursMessageTextDirection((m['content'] ?? '').toString(), Directionality.of(context)), style: const TextStyle(height: 1.32, fontSize: 14.5, color: Colors.white)),
            ),
           ),
           if (sending && mine && i == messages.length - 1)
            PositionedDirectional(start:-16,top:0,bottom:0,child:Center(child:SizedBox(width:11,height:11,child:CircularProgressIndicator(strokeWidth:1.6,color:skin.accent)))),
          ],
         ),
        ],
       ),
      )
     ]);
    })),
    
    // Keep the music player as its own chat-level row, never inside the reply/composer surface.
    Padding(padding:const EdgeInsets.fromLTRB(0,4,0,7),child:OursMusicMiniBar(compact:true,backgroundColor:skin.partner.withValues(alpha:.96),accentColor:skin.accent,secondaryColor:skin.accent.withValues(alpha:.78))),
      if(replyToMessage!=null)
       Padding(padding:const EdgeInsets.fromLTRB(4,0,4,5),child:Row(children:[
        Container(width:28,height:28,decoration:BoxDecoration(color:skin.accent.withValues(alpha:.13),shape:BoxShape.circle,border:Border.all(color:skin.accent.withValues(alpha:.24))),child:Icon(Icons.reply_rounded,color:skin.accent,size:15)),
        const SizedBox(width:7),
        Expanded(child:Container(padding:const EdgeInsetsDirectional.fromSTEB(9,3,3,3),decoration:BoxDecoration(color:skin.bg.withValues(alpha:.72),borderRadius:BorderRadius.circular(10),border:Border.all(color:skin.accent.withValues(alpha:.22))),child:Row(children:[
         Expanded(child:Text(replyToMessage!['content']??'',maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:skin.accent,fontSize:11,height:1.15))),
         IconButton(constraints:const BoxConstraints.tightFor(width:26,height:26),padding:EdgeInsets.zero,onPressed:()=>setState(()=>replyToMessage=null),icon:Icon(Icons.close,color:skin.accent,size:14)),
        ])))
       ])),
    SafeArea(top:false,child:Container(
     margin:const EdgeInsets.fromLTRB(10,4,10,6),
     padding:const EdgeInsets.fromLTRB(9,8,9,7),
     decoration:_oursGlassPanelDecoration(skin),
     child:Column(mainAxisSize:MainAxisSize.min,children:[
      Row(children:[
      Expanded(child:TextField(controller:input,minLines:1,maxLines:4,textInputAction:TextInputAction.send,onSubmitted:(_)=>_send(),decoration:InputDecoration(isDense:true,hintText:t('اسأل OURS AI…','Ask OURS AI…'),filled:true,fillColor:skin.partner.withValues(alpha:.94),border:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.10),width:.7)),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.10),width:.7)),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(21),borderSide:BorderSide(color:skin.accent.withValues(alpha:.48),width:1.1)),contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:12)))),
      const SizedBox(width:5),IconButton.filled(constraints:const BoxConstraints.tightFor(width:42,height:42),onPressed:sending?null:()=>_send(),style:IconButton.styleFrom(backgroundColor:skin.accent,foregroundColor:skin.bg),icon:sending?const SizedBox(width:17,height:17,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.send_rounded))
      ])
     ])))
   ]))
  ]));
}

class _DirectAudioBubble extends StatefulWidget{
 final String path;final _ChatSkin skin;final Future<String> Function(String) signed;final Future<File?> Function(String) cache;final bool ar;
 const _DirectAudioBubble({required this.path,required this.skin,required this.signed,required this.cache,required this.ar});
 @override State<_DirectAudioBubble> createState()=>_DirectAudioBubbleState();
}
class _DirectAudioBubbleState extends State<_DirectAudioBubble>{
 final player=AudioPlayer();bool loading=false,sourceReady=false;Duration totalDuration=Duration.zero;String? cachedSourcePath;
 String _time(Duration d)=>'${d.inMinutes.toString().padLeft(2,'0')}:${(d.inSeconds%60).toString().padLeft(2,'0')}';
 @override void initState(){super.initState();player.onDurationChanged.listen((duration){if(mounted&&duration>Duration.zero)setState(()=>totalDuration=duration);});_prepareSource();}
 Future<bool> _prepareSource() async{
  try{
   final cached=await widget.cache(widget.path);
   if(cached!=null){
    cachedSourcePath=cached.path;
    await player.setSource(DeviceFileSource(cached.path));
   }else{
    final url=await widget.signed(widget.path);
    await player.setSource(UrlSource(url));
   }
   var duration=await player.getDuration();
   if(duration==null||duration==Duration.zero){await Future<void>.delayed(const Duration(milliseconds:250));duration=await player.getDuration();}
   if(mounted&&duration!=null&&duration>Duration.zero)setState(()=>totalDuration=duration!);
   sourceReady=true;return true;
  }catch(_){sourceReady=false;return false;}
 }
 Future<void> _toggle() async{
  if(player.state==PlayerState.playing){await player.pause();return;}
  if(loading)return;
  setState(()=>loading=true);
  try{
   if(!sourceReady)await _prepareSource();
   if(player.state==PlayerState.paused){
    await player.resume();
   }else{
    // Starting from stopped/completed must call play with a fresh source;
    // resume() only resumes a paused player and can silently do nothing otherwise.
    await player.stop();
    if(cachedSourcePath!=null){
     await player.play(DeviceFileSource(cachedSourcePath!));
    }else{
     final freshUrl=await widget.signed(widget.path);
     await player.play(UrlSource(freshUrl));
    }
    sourceReady=true;
   }
  }catch(_){sourceReady=false;if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(widget.ar?'تعذر تشغيل الصوت، تحقق من الاتصال':'Audio could not play')));}
  finally{if(mounted)setState(()=>loading=false);}
 }
 @override void didUpdateWidget(covariant _DirectAudioBubble oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.path!=widget.path){sourceReady=false;cachedSourcePath=null;totalDuration=Duration.zero;unawaited(() async {await player.stop();await _prepareSource();}());}}
 @override void dispose(){player.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>StreamBuilder<PlayerState>(
  stream:player.onPlayerStateChanged,initialData:player.state,builder:(c,state){
   final playing=state.data==PlayerState.playing;
   return SizedBox(width:194,child:Row(mainAxisSize:MainAxisSize.min,children:[
    StreamBuilder<Duration>(stream:player.onDurationChanged,initialData:Duration.zero,builder:(c,d){
     final streamedDuration=d.data??Duration.zero;
     final duration=streamedDuration>Duration.zero?streamedDuration:totalDuration;
     return StreamBuilder<Duration>(stream:player.onPositionChanged,initialData:Duration.zero,builder:(c,p){
      final position=p.data??Duration.zero;
      return Text(_time(playing?position:duration),style:TextStyle(color:widget.skin.accent,fontSize:9,fontWeight:FontWeight.w700,fontFeatures:const [FontFeature.tabularFigures()]));
     });
    }),
    const SizedBox(width:7),
    Expanded(child:StreamBuilder<Duration>(stream:player.onDurationChanged,initialData:Duration.zero,builder:(c,d){
     final streamedDuration=d.data??Duration.zero;
     final duration=streamedDuration>Duration.zero?streamedDuration:totalDuration;
     return StreamBuilder<Duration>(stream:player.onPositionChanged,initialData:Duration.zero,builder:(c,p){
      final position=p.data??Duration.zero;
      final progress=duration.inMilliseconds==0?0.0:(position.inMilliseconds/duration.inMilliseconds).clamp(0.0,1.0);
      return LayoutBuilder(builder:(ctx,limits)=>GestureDetector(behavior:HitTestBehavior.opaque,onTapDown:(e){final x=(e.localPosition.dx/limits.maxWidth).clamp(0.0,1.0);if(duration>Duration.zero)player.seek(Duration(milliseconds:(duration.inMilliseconds*x).round()));},child:SizedBox(height:20,width:limits.maxWidth,child:CustomPaint(painter:_VoiceWavePainter(widget.skin.accent,progress)))));
     });
    })),
    const SizedBox(width:7),
    Material(color:widget.skin.accent.withValues(alpha:.14),shape:CircleBorder(side:BorderSide(color:widget.skin.accent.withValues(alpha:.30),width:.8)),child:InkWell(customBorder:const CircleBorder(),onTap:loading?null:_toggle,child:SizedBox(width:31,height:31,child:Center(child:loading?SizedBox(width:14,height:14,child:CircularProgressIndicator(strokeWidth:1.7,color:widget.skin.accent)):Icon(playing?Icons.pause_rounded:Icons.play_arrow_rounded,color:widget.skin.accent,size:19))))),
   ]));
  },
 );
}

class _VoiceWavePainter extends CustomPainter{
 final Color accent;final double progress;const _VoiceWavePainter(this.accent,this.progress);
 @override void paint(Canvas canvas,Size size){
  const count=30;const gap=1.65;
  final barWidth=(size.width-gap*(count-1))/count;
  for(var i=0;i<count;i++){
   final value=(math.sin(i*.67).abs()*.48+math.cos(i*.23).abs()*.38+(i%7)*.025).clamp(.16,.94);
   final h=size.height*value;
   final rect=Rect.fromLTWH(i*(barWidth+gap),(size.height-h)/2,barWidth,h);
   canvas.drawRRect(
    RRect.fromRectAndRadius(rect, Radius.circular(barWidth)),
    Paint()..color = (i / count < progress ? accent : accent.withValues(alpha: .30)),
   );
  }
 }
 @override bool shouldRepaint(covariant _VoiceWavePainter old)=>old.progress!=progress||old.accent!=accent;
}

class OursSelfChatPage extends StatefulWidget{
 const OursSelfChatPage({super.key});
 @override State<OursSelfChatPage> createState()=>_OursSelfChatPageState();
}
class _OursSelfChatPageState extends State<OursSelfChatPage>{
 Timer? _selfOutboxTimer;bool _syncingSelfOutbox=false;
 final db=Supabase.instance.client,input=TextEditingController(),scroll=ScrollController(),picker=ImagePicker();
 final Map<String,Future<String>> urls={};final List<Map<String,dynamic>> rows=[];
 RealtimeChannel? channel;AudioRecorder? recorder;Timer? recordingTimer;DateTime? recordingStartedAt;Duration recordingElapsed=Duration.zero;String? recordingPath,wallpaperPath;double wallpaperOpacity=.22,wallpaperZoom=1,wallpaperRotation=0,wallpaperDim=.55,wallpaperOffsetX=0,wallpaperOffsetY=0;
 Map<String,dynamic>? replyTo;_ChatSkin skin=_skins.first;
 bool loading=true,sending=false,uploading=false,recording=false;
 bool get ar=>Localizations.localeOf(context).languageCode=='ar';
 String t(String a,String e)=>ar?a:e;
 String get uid=>db.auth.currentUser!.id;
 @override void initState(){super.initState();_loadSelfSkin();_load();_listen();_selfOutboxTimer=Timer.periodic(const Duration(seconds:15),(_)=>_syncSelfOutbox());}
 Future<void> _loadSelfSkin()async{
  final p=await SharedPreferences.getInstance();
  final id=_normalizeOursSkinId(p.getString('ours_self_skin')??'ours');
  final found=_skins.where((x)=>x.id==id);
  if(mounted)setState((){skin=found.isEmpty?_skins.first:found.first;wallpaperPath=p.getString('ours_self_wallpaper');wallpaperOpacity=p.getDouble('ours_self_wallpaper_opacity')??.22;wallpaperZoom=p.getDouble('ours_self_wallpaper_zoom')??1;wallpaperRotation=p.getDouble('ours_self_wallpaper_rotation')??0;wallpaperDim=p.getDouble('ours_self_wallpaper_dim')??.55;wallpaperOffsetX=p.getDouble('ours_self_wallpaper_offset_x')??0;wallpaperOffsetY=p.getDouble('ours_self_wallpaper_offset_y')??0;});
 }
 Future<void> _chooseTheme()async{
  final selected=await showModalBottomSheet<String>(context:context,backgroundColor:const Color(0xFF100D1B),showDragHandle:true,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(14,8,14,18),child:Column(mainAxisSize:MainAxisSize.min,children:[
   Row(children:[Icon(Icons.palette_rounded,color:skin.accent,size:24),const SizedBox(width:9),Expanded(child:Text(t('أجواء OURS','OURS atmospheres'),style:TextStyle(color:skin.accent,fontSize:19,fontWeight:FontWeight.w900))),Text(t('اختر مزاجك','Choose your mood'),style:const TextStyle(color:_lavender,fontSize:10))]),
   const SizedBox(height:12),Container(width:double.infinity,padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:skin.bg,borderRadius:BorderRadius.circular(20),border:Border.all(color:skin.accent.withValues(alpha:.28))),child:Row(children:[Container(width:42,height:42,decoration:BoxDecoration(gradient:LinearGradient(colors:[skin.mine,skin.partner,skin.accent.withValues(alpha:.5)]),borderRadius:BorderRadius.circular(14)),child:Icon(Icons.chat_bubble_rounded,color:skin.accent)),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t('معاينة الثيم الحالي','Current theme preview'),style:TextStyle(color:skin.accent,fontWeight:FontWeight.w800)),Text(ar?skin.ar:skin.en,style:const TextStyle(color:Colors.white,fontSize:12))]))])),
   const SizedBox(height:10),Flexible(child:GridView.builder(shrinkWrap:true,physics:const BouncingScrollPhysics(),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,mainAxisSpacing:10,crossAxisSpacing:10,childAspectRatio:1.55),itemCount:_skins.length,itemBuilder:(ctx,i){final x=_skins[i];final active=x.id==skin.id;return InkWell(onTap:()=>Navigator.pop(ctx,x.id),borderRadius:BorderRadius.circular(18),child:Container(clipBehavior:Clip.antiAlias,padding:const EdgeInsets.all(10),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),border:Border.all(color:active?x.accent:Colors.white.withValues(alpha:.14),width:active?2:1)),child:Stack(children:[Positioned.fill(child:CustomPaint(painter:_ChatAtmospherePainter(x))),Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withValues(alpha:.12),Colors.transparent,Colors.black.withValues(alpha:.42)])))),Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Container(width:9,height:9,decoration:BoxDecoration(color:x.accent,shape:BoxShape.circle)),const Spacer(),if(active)Icon(Icons.check_circle_rounded,color:x.accent,size:17)]),const Spacer(),Row(children:[Container(width:23,height:12,decoration:BoxDecoration(color:x.mine,borderRadius:BorderRadius.circular(8))),const SizedBox(width:4),Container(width:20,height:12,decoration:BoxDecoration(color:x.partner,borderRadius:BorderRadius.circular(8))),const Spacer(),Icon(Icons.auto_awesome_rounded,color:x.accent,size:15)]),const SizedBox(height:5),Text(ar?x.ar:x.en,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:11))])])));})),const SizedBox(height:6),Text(t('ألوان وخلفيات مصممة لكل مزاج','A distinct palette and atmosphere for every mood'),style:const TextStyle(color:_lavender,fontSize:10))
  ]))));
  if(selected==null)return;final p=await SharedPreferences.getInstance();await p.setString('ours_self_skin',selected);
  if(mounted)setState(()=>skin=_skins.firstWhere((x)=>x.id==selected,orElse:()=>_skins.first));
 }
 Future<void> _chooseWallpaper()async{
  final result=await _openOursWallpaperStudio(context:context,skin:skin,t:t,currentPath:wallpaperPath,preferenceKey:'ours_self_wallpaper',filePrefix:'ours_self',currentOpacity:wallpaperOpacity,currentZoom:wallpaperZoom,currentRotation:wallpaperRotation,currentDim:wallpaperDim,currentOffsetX:wallpaperOffsetX,currentOffsetY:wallpaperOffsetY,previewMessages:[{'sender_id':uid,'message_type':'text','body':t('هذه معاينة لمراسلة نفسك','Preview of Saved messages')},{'sender_id':uid,'message_type':'text','body':t('الخلفية تظهر خلف الرسائل تمامًا','Wallpaper preview behind your notes')}],currentUserId:uid,partnerName:t('مراسلة نفسي','Saved messages'));
  if(result==null)return;
  if(mounted)setState((){
   wallpaperPath=result['path'] as String?;
   wallpaperOpacity=(result['opacity'] as num).toDouble();wallpaperZoom=(result['zoom'] as num).toDouble();wallpaperRotation=(result['rotation'] as num).toDouble();wallpaperDim=(result['dim'] as num).toDouble();wallpaperOffsetX=(result['offset_x'] as num).toDouble();wallpaperOffsetY=(result['offset_y'] as num).toDouble();
  });
 }
 String get _selfCacheKey=>'ours_self_cache_$uid';
 String get _selfOutboxKey=>'ours_self_outbox_$uid';
 String _newSelfMessageId(){
  final random=math.Random.secure(),bytes=List<int>.generate(16,(_)=>random.nextInt(256));
  bytes[6]=(bytes[6]&15)|64;bytes[8]=(bytes[8]&63)|128;
  final h=bytes.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();
  return '${h.substring(0,8)}-${h.substring(8,12)}-${h.substring(12,16)}-${h.substring(16,20)}-${h.substring(20)}';
 }
 Future<void> _persistSelfCache()async{
  try{final p=await SharedPreferences.getInstance();final safe=rows.where((r)=>!['view_once','view_twice'].contains(r['message_type'])).toList();await p.setString(_selfCacheKey,jsonEncode(safe));}catch(_){}
 }
 Future<List<Map<String,dynamic>>> _readSelfOutbox()async{
  try{final p=await SharedPreferences.getInstance(),raw=p.getString(_selfOutboxKey);if(raw==null)return [];return (jsonDecode(raw) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();}catch(_){return [];}
 }
 Future<void> _writeSelfOutbox(List<Map<String,dynamic>> items)async{
  final p=await SharedPreferences.getInstance();if(items.isEmpty){await p.remove(_selfOutboxKey);return;}await p.setString(_selfOutboxKey,jsonEncode(items));
 }
 Future<void> _queueSelfText(String body,String? replyId,{String? id,String? createdAt})async{
  final row=<String,dynamic>{'id':id??_newSelfMessageId(),'user_id':uid,'body':body,'message_type':'text','reply_to':replyId,'created_at':createdAt??DateTime.now().toUtc().toIso8601String(),'local_pending':true};
  final queue=await _readSelfOutbox();if(!queue.any((e)=>e['id'].toString()==row['id'].toString()))queue.add(row);await _writeSelfOutbox(queue);
  if(!mounted)return;final index=rows.indexWhere((e)=>e['id'].toString()==row['id'].toString());
  if(index<0)setState(()=>rows.add(row));else setState(()=>rows[index]=row);
  await _persistSelfCache();_bottom();
 }
 Future<void> _queueSelfMedia(Uint8List bytes,String name,String type,String mime,{String? replyId,String? messageId,String? createdAt})async{
  if(bytes.isEmpty)throw Exception('Empty attachment');
  final root=await getApplicationSupportDirectory();
  final dir=Directory('${root.path}/ours_self_outbox/${uid}');
  await dir.create(recursive:true);
  final id=messageId??_newSelfMessageId();
  final safe=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_').replaceAll('..','_');
  final local=File('${dir.path}/${id}_${safe}');
  await local.writeAsBytes(bytes,flush:true);
  final row=<String,dynamic>{
   'id':id,'user_id':uid,'body':local.path,'message_type':type,
   'file_name':name,'file_size':bytes.length,'mime_type':mime,'reply_to':replyId,
   'created_at':createdAt??DateTime.now().toUtc().toIso8601String(),
   'local_file_path':local.path,'storage_path':'self/${uid}/${id}_${safe}',
   'outbox_kind':'media','local_pending':true,
  };
  final queue=await _readSelfOutbox();
  queue.removeWhere((item)=>item['id'].toString()==id);
  queue.add(row);await _writeSelfOutbox(queue);
  if(!mounted)return;
  final index=rows.indexWhere((item)=>item['id'].toString()==id);
  if(index<0)setState(()=>rows.add(row));else setState(()=>rows[index]=row);
  await _persistSelfCache();_bottom();
  _notice(t('حُفظ المرفق على الجهاز وسيُرسل تلقائيًا عند عودة الاتصال','Attachment saved on this device and will send automatically when connection returns'));
 }
 Future<void> _syncSelfOutbox()async{
  if(_syncingSelfOutbox||!mounted||!OursOfflineService.hasNetworkInterface.value)return;
  _syncingSelfOutbox=true;
  try{
   final queue=await _readSelfOutbox();if(queue.isEmpty)return;
   final remaining=<Map<String,dynamic>>[];
   for(var i=0;i<queue.length;i++){
    final item=queue[i];
    try{
     Map<String,dynamic> payload;
     if(item['outbox_kind']=='media'){
      final local=File(item['local_file_path'].toString());
      if(!await local.exists())throw Exception('Queued attachment missing');
      final remotePath=item['storage_path'].toString();
      await db.storage.from('ours-direct-media').upload(remotePath,local,fileOptions:FileOptions(
       contentType:(item['mime_type']??'application/octet-stream').toString(),upsert:true,cacheControl:'3600',
      ));
      payload=<String,dynamic>{
       'id':item['id'],'user_id':uid,'body':remotePath,'message_type':item['message_type'],
       'file_name':item['file_name'],'file_size':item['file_size'],'mime_type':item['mime_type'],
       'reply_to':item['reply_to'],'created_at':item['created_at'],
      };
      await db.from('ours_self_messages').upsert(payload,onConflict:'id',ignoreDuplicates:true);
      final root=await getApplicationSupportDirectory();
      final cacheDir=Directory('${root.path}/ours_self_media_cache');await cacheDir.create(recursive:true);
      final cached=await local.copy('${cacheDir.path}/${item['id']}_${item['file_name'].toString().replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_')}');
      if(await local.exists())await local.delete();
      payload['local_file_path']=cached.path;
     }else{
      payload=Map<String,dynamic>.from(item)..remove('local_pending');
      await db.from('ours_self_messages').upsert(payload,onConflict:'id',ignoreDuplicates:true);
     }
     final index=rows.indexWhere((r)=>r['id'].toString()==item['id'].toString());
     if(mounted&&index>=0)setState(()=>rows[index]=payload);
    }catch(_){remaining.addAll(queue.skip(i));break;}
   }
   await _writeSelfOutbox(remaining);await _persistSelfCache();
  }finally{_syncingSelfOutbox=false;}
 }
 Future<void> _load()async{
  List<Map<String,dynamic>> cached=[];
  List<Map<String,dynamic>> queued=[];
  try{
   final p=await SharedPreferences.getInstance(),raw=p.getString(_selfCacheKey);
   if(raw!=null){try{cached=(jsonDecode(raw) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();}catch(_){}}
   queued=await _readSelfOutbox();
   if(!OursOfflineService.hasNetworkInterface.value){
    final merged=<String,Map<String,dynamic>>{for(final r in cached)r['id'].toString():r,for(final r in queued)r['id'].toString():r};
    if(mounted)setState(()=>rows..clear()..addAll(merged.values)..sort((a,b)=>(a['created_at']??'').toString().compareTo((b['created_at']??'').toString())));
    return;
   }
   final data=await db.from('ours_self_messages').select().order('created_at',ascending:true).timeout(const Duration(seconds:8));
   final merged=<String,Map<String,dynamic>>{};
   for(final raw in data){
    final row=Map<String,dynamic>.from(raw);
    final cachedRow=cached.where((item)=>item['id'].toString()==row['id'].toString());
    if(cachedRow.isNotEmpty){
     final local=cachedRow.first['local_file_path']?.toString()??'';
     if(local.isNotEmpty&&await File(local).exists())row['local_file_path']=local;
    }
    merged[row['id'].toString()]=row;
   }
   for(final item in queued){merged[item['id'].toString()]=item;}
   if(mounted)setState(()=>rows..clear()..addAll(merged.values)..sort((a,b)=>(a['created_at']??'').toString().compareTo((b['created_at']??'').toString())));
   await _persistSelfCache();await _syncSelfOutbox();
  }catch(_){
   final merged=<String,Map<String,dynamic>>{for(final r in cached)r['id'].toString():r,for(final r in queued)r['id'].toString():r};
   if(mounted)setState(()=>rows..clear()..addAll(merged.values)..sort((a,b)=>(a['created_at']??'').toString().compareTo((b['created_at']??'').toString())));
  }finally{if(mounted)setState(()=>loading=false);}
  _bottom();
 }
 void _listen(){
  final filter=PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'user_id',value:uid);
  channel=db.channel('ours-self-$uid')
   .onPostgresChanges(event:PostgresChangeEvent.insert,schema:'public',table:'ours_self_messages',filter:filter,callback:(p){
    final row=Map<String,dynamic>.from(p.newRecord);
    if(!mounted||rows.any((r)=>r['id'].toString()==row['id'].toString()))return;
    setState(()=>rows.add(row));unawaited(_persistSelfCache());
   })
   .onPostgresChanges(event:PostgresChangeEvent.update,schema:'public',table:'ours_self_messages',filter:filter,callback:(p){
    final row=Map<String,dynamic>.from(p.newRecord),index=rows.indexWhere((r)=>r['id'].toString()==row['id'].toString());
    if(mounted&&index>=0){setState(()=>rows[index]=row);unawaited(_persistSelfCache());}
   })
   .onPostgresChanges(event:PostgresChangeEvent.delete,schema:'public',table:'ours_self_messages',callback:(p){
    final id=p.oldRecord['id']?.toString();if(!mounted||id==null)return;
    setState(()=>rows.removeWhere((r)=>r['id'].toString()==id));unawaited(_persistSelfCache());
   }).subscribe();
 }
 void _notice(String s){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}
 Future<void> _send()async{
  final text=input.text.trim();if(text.isEmpty||sending)return;
  final id=_newSelfMessageId(),created=DateTime.now().toUtc().toIso8601String(),replyId=null;
  final row=<String,dynamic>{'id':id,'user_id':uid,'body':text,'message_type':'text','reply_to':replyId,'created_at':created,'local_pending':true};
  setState((){sending=true;rows.add(row);});_bottom();
  try{
   await db.from('ours_self_messages').upsert({...row}..remove('local_pending'),onConflict:'id',ignoreDuplicates:true).timeout(const Duration(seconds:8));
   if(mounted)setState(()=>rows[rows.indexWhere((r)=>r['id'].toString()==id)]={...row}..remove('local_pending'));
   input.clear();await _persistSelfCache();_bottom();
  }catch(_){
   await _queueSelfText(text,replyId,id:id,createdAt:created);
   input.clear();
   _notice(t('حُفظت الرسالة على هذا الجهاز وستُرسل عند عودة الاتصال','Message saved on this device and will send when connection returns'));
  }finally{if(mounted)setState(()=>sending=false);}
 }
 String _selfMime(String name){
  const types={'jpg':'image/jpeg','jpeg':'image/jpeg','png':'image/png','webp':'image/gif','gif':'image/gif','mp4':'video/mp4','m4v':'video/x-m4v','mov':'video/quicktime','webm':'video/webm','m4a':'audio/mp4','aac':'audio/aac','mp3':'audio/mpeg','ogg':'audio/ogg','pdf':'application/pdf','txt':'text/plain','csv':'text/csv','doc':'application/msword','docx':'application/vnd.openxmlformats-officedocument.wordprocessingml.document','xls':'application/vnd.ms-excel','xlsx':'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet','ppt':'application/vnd.ms-powerpoint','pptx':'application/vnd.openxmlformats-officedocument.presentationml.presentation','zip':'application/zip'};
  return types[name.split('.').last.toLowerCase()]??'';
 }
 Future<void> _uploadSelfFile(File file,String name,String type,{bool showUploading=true})async{
  if(!await file.exists()){_notice(t('الملف غير موجود','File is missing'));return;}
  final size=await file.length(),mime=_selfMime(name);
  if(size<=0||size>100*1024*1024){_notice(size<=0?t('الملف فارغ','File is empty'):t('الحد الأقصى 100 ميجابايت','Maximum size is 100 MB'));return;}
  if(mime.isEmpty){_notice(t('صيغة الملف غير مدعومة','Unsupported file format'));return;}
  if(showUploading&&mounted)setState(()=>uploading=true);
  final bytes=await file.readAsBytes();
  final id=_newSelfMessageId(),created=DateTime.now().toUtc().toIso8601String();
  final safe=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_').replaceAll('..','_');
  final remotePath='self/${uid}/${id}_${safe}';
  try{
   final root=await getApplicationSupportDirectory();
   final cacheDir=Directory('${root.path}/ours_self_media_cache');await cacheDir.create(recursive:true);
   final cached=await file.copy('${cacheDir.path}/${id}_${safe}');
   await db.storage.from('ours-direct-media').upload(remotePath,file,fileOptions:FileOptions(contentType:mime,upsert:true,cacheControl:'3600'));
   final payload=<String,dynamic>{
    'id':id,'user_id':uid,'body':remotePath,'message_type':type,
    'file_name':name,'file_size':size,'mime_type':mime,'reply_to':null,
    'created_at':created,
   };
   await db.from('ours_self_messages').upsert(payload,onConflict:'id',ignoreDuplicates:true);
   final localRow=<String,dynamic>{...payload,'local_file_path':cached.path};
   if(mounted){
    final index=rows.indexWhere((r)=>r['id'].toString()==id);
    if(index<0)setState(()=>rows.add(localRow));else setState(()=>rows[index]=localRow);
    
   }
   await _persistSelfCache();_bottom();
  }catch(_){
   try{await _queueSelfMedia(bytes,name,type,mime,replyId:null,messageId:id,createdAt:created);}
   catch(queueError){_notice(t('تعذر رفع الملف أو حفظه محليًا: $queueError','Could not upload or save the file locally: $queueError'));}
  }finally{if(mounted&&showUploading)setState(()=>uploading=false);}
 }

 Future<void> _uploadSelf(Uint8List bytes,String name,String type,{bool showUploading=true})async{
  if(bytes.isEmpty)return;
  if(bytes.length>100*1024*1024){_notice(t('الحد الأقصى 100 ميجابايت','Maximum size is 100 MB'));return;}
  final mime=_selfMime(name);
  if(mime.isEmpty){_notice(t('نوع الملف غير مدعوم','Unsupported file type'));return;}
  if(showUploading&&mounted)setState(()=>uploading=true);
  final id=_newSelfMessageId(),created=DateTime.now().toUtc().toIso8601String();
  final safe=name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_').replaceAll('..','_');
  final remotePath='self/${uid}/${id}_${safe}';
  try{
   final root=await getApplicationSupportDirectory();
   final cacheDir=Directory('${root.path}/ours_self_media_cache');await cacheDir.create(recursive:true);
   final cached=File('${cacheDir.path}/${id}_${safe}');
   await cached.writeAsBytes(bytes,flush:true);
   await db.storage.from('ours-direct-media').uploadBinary(remotePath,bytes,fileOptions:FileOptions(contentType:mime,upsert:true,cacheControl:'3600'));
   final payload=<String,dynamic>{
    'id':id,'user_id':uid,'body':remotePath,'message_type':type,
    'file_name':name,'file_size':bytes.length,'mime_type':mime,'reply_to':null,
    'created_at':created,
   };
   await db.from('ours_self_messages').upsert(payload,onConflict:'id',ignoreDuplicates:true);
   final localRow=<String,dynamic>{...payload,'local_file_path':cached.path};
   if(mounted){
    final index=rows.indexWhere((r)=>r['id'].toString()==id);
    if(index<0)setState(()=>rows.add(localRow));else setState(()=>rows[index]=localRow);
    
   }
   await _persistSelfCache();_bottom();
  }catch(_){
   try{await _queueSelfMedia(bytes,name,type,mime,replyId:null,messageId:id,createdAt:created);}
   catch(queueError){_notice(t('تعذر حفظ المرفق محليًا: $queueError','Could not save attachment locally: $queueError'));}
  }finally{if(mounted&&showUploading)setState(()=>uploading=false);}
 }
 Future<void> _pickImage({bool sticker=false})async{
  try{
   if(sticker){
    final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['png','jpg','jpeg','webp','gif'],withData:true);
    if(result==null||result.files.isEmpty)return;
    final file=result.files.single,bytes=file.bytes??(file.path==null?null:await File(file.path!).readAsBytes());
    if(bytes==null)throw Exception('sticker');
    await _uploadSelf(bytes,'self_sticker_'+DateTime.now().millisecondsSinceEpoch.toString()+'.'+file.name.split('.').last.toLowerCase(),'sticker');
   }else{
    final f=await picker.pickImage(source:ImageSource.gallery,imageQuality:94,maxWidth:2400,maxHeight:2400);if(f==null)return;
    final ext=f.name.split('.').last.toLowerCase(),name=['png','webp'].contains(ext)?f.name:'self_'+DateTime.now().millisecondsSinceEpoch.toString()+'.jpg';
    await _uploadSelf(await f.readAsBytes(),name,'image');
   }
  }catch(_){_notice(t('تعذر اختيار الصورة','Could not select image'));}
 }
 Future<void> _pickFile()async{
  try{
   final result=await FilePicker.platform.pickFiles(withData:false);
   if(result==null||result.files.isEmpty)return;
   final f=result.files.single,mime=_selfMime(f.name);
   if(mime.startsWith('video/')&&f.path!=null){await _uploadSelfFile(File(f.path!),f.name,'file');return;}
   final bytes=f.bytes??(f.path==null?null:await File(f.path!).readAsBytes());
   if(bytes==null)throw Exception('file');
   await _uploadSelf(bytes,f.name,'file');
  }catch(_){_notice(t('تعذر اختيار الملف','Could not select file'));}
 }
 
 Future<void> _startRecording()async{
  final r=recorder??=AudioRecorder();
  try{if(!await r.hasPermission()){_notice(t('اسمح باستخدام الميكروفون أولًا','Allow microphone access first'));return;}
   final dir=await getTemporaryDirectory(),path='${dir.path}/ours_self_${DateTime.now().microsecondsSinceEpoch}.m4a';
   await r.start(const RecordConfig(encoder:AudioEncoder.aacLc,bitRate:96000,sampleRate:44100,numChannels:1,echoCancel:true,noiseSuppress:true),path:path);
   if(mounted){recordingTimer?.cancel();recordingStartedAt=DateTime.now();recordingElapsed=Duration.zero;setState((){recordingPath=path;recording=true;});recordingTimer=Timer.periodic(const Duration(seconds:1),(_){if(!mounted||recordingStartedAt==null)return;final elapsed=DateTime.now().difference(recordingStartedAt!);setState(()=>recordingElapsed=elapsed);});}
  }catch(_){_notice(t('تعذر بدء التسجيل','Could not start recording'));}
 }
 Future<void> _stopRecording({bool send=true})async{
  final r=recorder;if(r==null||!recording)return;recordingTimer?.cancel();recordingStartedAt=null;recordingElapsed=Duration.zero;
  String? path;
  try{path=await r.stop();if(send&&path!=null){final file=File(path);if(await file.exists())if(mounted)setState(()=>sending=true);await _uploadSelf(await file.readAsBytes(),'voice_${DateTime.now().millisecondsSinceEpoch}.m4a','audio',showUploading:false);}}
  catch(_){_notice(t('تعذر إرسال التسجيل','Could not send recording'));}
  finally{if(path!=null){try{final file=File(path);if(await file.exists())await file.delete();}catch(_){}}
   if(mounted)setState((){recording=false;recordingPath=null;sending=false;});}
 }
 Future<void> _playSelfVideo(String path)async{
  if(!mounted||path.isEmpty)return;
  try{
   final local=File(path);final exists=await local.exists();
   final url=exists?'':await _signedSelf(path);if(!mounted)return;
   await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>_OursVideoPlayerScreen(url:url,file:exists?local:null,accent:skin.accent,ar:ar)));
  }catch(_){_notice(t('تعذر تشغيل الفيديو. تحقق من الاتصال.','Could not play video. Check your connection.'));}
 }
 Future<void> _pickVideo()async{
  try{
   final picked=await picker.pickVideo(source:ImageSource.gallery,maxDuration:const Duration(minutes:2));
   if(picked==null)return;
   final file=File(picked.path),name=picked.name.isNotEmpty?picked.name:File(picked.path).uri.pathSegments.last;
   final extension=name.split('.').last.toLowerCase();
   if(!['mp4','mov','webm'].contains(extension)){_notice(t('صيغة الفيديو غير مدعومة','Unsupported video format'));return;}
   await _uploadSelfFile(file,name,'file');
  }catch(e){_notice(t('تعذر اختيار الفيديو: $e','Could not select video: $e'));}
 }
 Future<void> _showAttachments()async{
  final choice=await showModalBottomSheet<String>(context:context,backgroundColor:skin.bg,showDragHandle:true,isScrollControlled:true,builder:(ctx)=>SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(18,8,18,22),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text(t('إرسال الوسائط','Share media'),style:TextStyle(color:skin.accent,fontSize:18,fontWeight:FontWeight.w800)),
   const SizedBox(height:5),Text(t('اختر ما تريد مشاركته','Choose what you want to share'),style:TextStyle(color:skin.accent.withValues(alpha:.65),fontSize:12)),
   const SizedBox(height:16),
   Row(children:[
    Expanded(child:_selfAttachmentTile(ctx,'image',Icons.photo_rounded,t('صورة','Photo'),t('إرسال الصور','Send photos'),const Color(0xFF9C83F5))),
    const SizedBox(width:10),Expanded(child:_selfAttachmentTile(ctx,'video',Icons.play_circle_rounded,t('فيديو','Video'),t('إرسال المقاطع','Send videos'),const Color(0xFFDB9D58)))
   ]),
   const SizedBox(height:10),
   Row(children:[
    Expanded(child:_selfAttachmentTile(ctx,'file',Icons.insert_drive_file_rounded,t('ملف','File'),t('مستندات وملفات','Documents'),const Color(0xFF67B9D4))),
    const SizedBox(width:10),Expanded(child:_selfAttachmentTile(ctx,'sticker',Icons.stars_rounded,t('ملصقات','Stickers'),t('ملصقات OURS','OURS stickers'),const Color(0xFFE58BB7)))
   ])
  ]))));
  if(choice==null)return;
  switch(choice){case 'image':await _pickImage();break;case 'video':await _pickVideo();break;case 'file':await _pickFile();break;case 'sticker':await _pickImage(sticker:true);break;}
 }
 Widget _selfAttachmentTile(BuildContext ctx,String value,IconData icon,String title,String subtitle,Color color)=>InkWell(onTap:()=>Navigator.pop(ctx,value),borderRadius:BorderRadius.circular(18),child:Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:color.withValues(alpha:.11),border:Border.all(color:color.withValues(alpha:.27)),borderRadius:BorderRadius.circular(18)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Container(width:44,height:44,decoration:BoxDecoration(color:color.withValues(alpha:.2),borderRadius:BorderRadius.circular(14)),child:Icon(icon,color:color,size:24)),const SizedBox(height:11),Text(title,style:TextStyle(color:skin.accent,fontWeight:FontWeight.w800)),const SizedBox(height:4),Text(subtitle,style:TextStyle(color:skin.accent.withValues(alpha:.65),fontSize:11))])));
 Future<String> _signedSelf(String path){
  final old=urls[path];if(old!=null)return old;
  final future=db.storage.from('ours-direct-media').createSignedUrl(path,900);urls[path]=future;
  future.then((_){Future<void>.delayed(const Duration(minutes:10),(){if(identical(urls[path],future)){urls.remove(path);if(mounted)setState((){});}});},onError:(_){if(identical(urls[path],future))urls.remove(path);});
  return future;
 }
 Future<File?> _cachedSelfMediaFile(String path)async{
  if(path.isEmpty||path=='[viewed]')return null;
  try{
   final direct=File(path);if(await direct.exists()&&await direct.length()>0)return direct;
   final root=await getApplicationSupportDirectory();
   final dir=Directory('${root.path}/ours_self_media_cache');
   await dir.create(recursive:true);
   final safe=path.split('/').last.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');
   final file=File('${dir.path}/${safe}');
   if(await file.exists()&&await file.length()>0)return file;
   final url=await _signedSelf(path),client=HttpClient();
   try{
    final request=await client.getUrl(Uri.parse(url));
    final response=await request.close();
    if(response.statusCode<200||response.statusCode>=300)return null;
    final sink=file.openWrite();await response.pipe(sink);await sink.flush();await sink.close();
   }finally{client.close(force:true);}
   if(await file.exists()&&await file.length()>0)return file;
  }catch(_){}
  return null;
 }
 Future<void> _openSelfImage(String path)async{
  try{
   final local=File(path);final isLocal=await local.exists();
   final url=isLocal?null:await _signedSelf(path);if(!mounted)return;
   final row=rows.firstWhere((r)=>(r['body']??'').toString()==path||(r['local_file_path']??'').toString()==path,orElse:()=>{});
   await showDialog<void>(context:context,barrierColor:Colors.black,builder:(ctx)=>Dialog.fullscreen(backgroundColor:const Color(0xFF08070D),child:SafeArea(child:Column(children:[
    Padding(padding:const EdgeInsets.fromLTRB(10,7,10,7),child:Row(children:[
     IconButton(onPressed:()=>Navigator.pop(ctx),icon:const Icon(Icons.close_rounded,color:Colors.white)),
     const Spacer(),
     IconButton(tooltip:t('حفظ الصورة','Save image'),onPressed:()async{try{final bytes=isLocal?await local.readAsBytes():await _downloadSelfImage(url!);await Gal.putImageBytes(bytes,name:'OURS_image_${DateTime.now().millisecondsSinceEpoch}');_notice(t('تم حفظ الصورة في معرض الجهاز','Image saved to device gallery'));}catch(_){_notice(t('تعذر حفظ الصورة','Could not save image'));}},icon:Icon(Icons.download_rounded,color:skin.accent)),
     IconButton(tooltip:t('تعديل الصورة','Edit image'),onPressed:()async{try{final bytes=isLocal?await local.readAsBytes():await _downloadSelfImage(url!);if(!ctx.mounted)return;Navigator.pop(ctx);await showDialog<void>(context:context,builder:(_)=>_ImageMarkupDialog(bytes:bytes,skin:skin,ar:ar));}catch(_){_notice(t('تعذر فتح أدوات التعديل','Could not open image editor'));}},icon:Icon(Icons.tune_rounded,color:skin.accent)),
    ])),
    Expanded(child:Center(child:InteractiveViewer(minScale:.5,maxScale:5,child:isLocal?Image.file(local,fit:BoxFit.contain):Image.network(url!,fit:BoxFit.contain)))),
    Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:skin.partner,border:Border(top:BorderSide(color:skin.accent.withValues(alpha:.18)))),child:SafeArea(top:false,child:Row(children:[
     Expanded(child:Text(t('صورة محفوظة في مراسلة نفسك','Saved message image'),style:TextStyle(color:skin.accent,fontSize:12,fontWeight:FontWeight.w700))),
    ]))),
   ]))));
  }catch(_){_notice(t('تعذر فتح الصورة','Could not open image'));}
 }
 Future<Uint8List> _downloadSelfImage(String url)async{
  final client=HttpClient();try{final request=await client.getUrl(Uri.parse(url));final response=await request.close();if(response.statusCode<200||response.statusCode>=300)throw Exception('download');final chunks=<int>[];await for(final chunk in response)chunks.addAll(chunk);return Uint8List.fromList(chunks);}finally{client.close();}
 }
 Future<void> _openSelfFile(String path)async{
  try{
   final local=File(path);
   final uri=await local.exists()?Uri.file(path):Uri.parse(await _signedSelf(path));
   if(!await launchUrl(uri,mode:LaunchMode.externalApplication))_notice(t('تعذر فتح الملف','Could not open file'));
  }catch(_){_notice(t('تعذر فتح الملف','Could not open file'));}
 }
 Future<void> _noteActions(Map<String,dynamic> row)async{
  final body=(row['body']??'').toString(),type=(row['message_type']??'text').toString();
  final choice=await showModalBottomSheet<String>(context:context,backgroundColor:const Color(0xFF211B31),showDragHandle:true,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
   ListTile(leading:Icon(Icons.copy_rounded,color:skin.accent),title:Text(t('نسخ','Copy'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'copy')),
   ListTile(leading:Icon(Icons.push_pin_rounded,color:skin.accent),title:Text(row['pinned']==true?t('إلغاء التثبيت','Unpin'):t('تثبيت','Pin'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'pin')),
   if(type=='text')ListTile(leading:Icon(Icons.edit_rounded,color:skin.accent),title:Text(t('تعديل','Edit'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'edit')),
   ListTile(leading:const Icon(Icons.delete_outline_rounded,color:Colors.redAccent),title:Text(t('حذف','Delete'),style:const TextStyle(color:Colors.white)),onTap:()=>Navigator.pop(ctx,'delete'))
  ])));
  if(choice=='copy'){await Clipboard.setData(ClipboardData(text:body));_notice(t('تم النسخ','Copied'));return;}
  if(choice=='pin')await _togglePin(row);
  if(choice=='delete')await _delete(row);
  if(choice=='edit'){
   final controller=TextEditingController(text:body);
   final edited=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:skin.bg,title:Text(t('تعديل الرسالة','Edit message')),content:TextField(controller:controller,maxLines:5,autofocus:true),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(t('حفظ','Save')))]));
   controller.dispose();if(edited==null||edited.isEmpty)return;
   try{await db.from('ours_self_messages').update({'body':edited}).eq('id',row['id']);if(mounted)setState(()=>row['body']=edited);await _persistSelfCache();}
   catch(_){_notice(t('تعذر تعديل الرسالة','Could not edit message'));}
  }
 }
 Future<void> _togglePin(Map<String,dynamic> row)async{
  try{final value=!(row['pinned']==true);await db.from('ours_self_messages').update({'pinned':value}).eq('id',row['id']);if(mounted)setState(()=>row['pinned']=value);}
  catch(_){_notice(t('تعذر تحديث التثبيت','Could not update pin'));}
 }
 Future<void> _delete(Map<String,dynamic> row)async{
  try{
   await db.from('ours_self_messages').delete().eq('id',row['id']);
   final type=row['message_type']?.toString()??'text',path=row['body']?.toString()??'';
   if(['image','file','audio','sticker'].contains(type)){try{await db.storage.from('ours-direct-media').remove([path]);}catch(_){}}
   if(mounted)setState(()=>rows.removeWhere((r)=>r['id'].toString()==row['id'].toString()));
  }catch(_){_notice(t('تعذر حذف الرسالة','Could not delete message'));}
 }
 void _jumpSelfMessage(String id){
  final index=rows.indexWhere((r)=>r['id'].toString()==id);if(index<0||!scroll.hasClients)return;
  scroll.animateTo((index*150.0).clamp(0.0,scroll.position.maxScrollExtent),duration:const Duration(milliseconds:320),curve:Curves.easeOutCubic);
 }
 Future<void> _searchSelf()async{
  final controller=TextEditingController();
  final query=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:skin.bg,title:Text(t('البحث في رسائلك','Search saved messages')),content:TextField(controller:controller,autofocus:true,decoration:InputDecoration(hintText:t('اكتب كلمة للبحث','Search for a word'))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(t('بحث','Search')))]));
  controller.dispose();if(query==null||query.isEmpty)return;
  final found=rows.where((r)=>(r['body']??'').toString().toLowerCase().contains(query.toLowerCase())||(r['file_name']??'').toString().toLowerCase().contains(query.toLowerCase())).toList();
  if(!mounted)return;
  await showModalBottomSheet<void>(context:context,backgroundColor:skin.bg,isScrollControlled:true,builder:(ctx)=>SafeArea(child:SizedBox(height:MediaQuery.of(ctx).size.height*.6,child:ListView(children:found.map((r)=>ListTile(title:Text((r['file_name']??r['body']).toString(),maxLines:2,overflow:TextOverflow.ellipsis),subtitle:Text(_selfTime(r['created_at'])),onTap:(){Navigator.pop(ctx);_jumpSelfMessage(r['id'].toString());})).toList()))));
 }
 String _selfTime(dynamic value){final date=DateTime.tryParse(value?.toString()??'')?.toLocal();return date==null?'':_oursMessageTimestamp(date,ar);}
 String _selfDate(DateTime date){final today=DateUtils.dateOnly(DateTime.now()),day=DateUtils.dateOnly(date);if(day==today)return t('اليوم','Today');if(day==today.subtract(const Duration(days:1)))return t('أمس','Yesterday');return _oursDate(day,ar);}
 void _bottom()=>WidgetsBinding.instance.addPostFrameCallback((_){if(scroll.hasClients)scroll.animateTo(scroll.position.maxScrollExtent,duration:const Duration(milliseconds:220),curve:Curves.easeOut);});
 @override void dispose(){_selfOutboxTimer?.cancel();recordingTimer?.cancel();if(channel!=null)db.removeChannel(channel!);recorder?.dispose();input.dispose();scroll.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  return Scaffold(backgroundColor:skin.bg,appBar:AppBar(backgroundColor:Colors.transparent,flexibleSpace:Padding(padding:const EdgeInsets.fromLTRB(10,5,10,8),child:DecoratedBox(decoration:_oursGlassPanelDecoration(skin))),elevation:0,scrolledUnderElevation:0,toolbarHeight:66,centerTitle:false,titleSpacing:0,surfaceTintColor:Colors.transparent,leadingWidth:48,leading:Padding(padding:const EdgeInsetsDirectional.only(start:5),child:IconButton(tooltip:t('رجوع','Back'),onPressed:()=>Navigator.maybePop(context),padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:36,height:36),icon:Icon(Icons.arrow_back_ios_new_rounded,color:skin.accent,size:19))),title:Row(mainAxisSize:MainAxisSize.min,children:[Container(width:40,height:40,decoration:BoxDecoration(color:skin.partner,border:Border.all(color:skin.accent.withValues(alpha:.35)),shape:BoxShape.circle),child:Icon(Icons.bookmark_rounded,color:skin.accent,size:20)),const SizedBox(width:9),Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t('مراسلة نفسي','Saved messages'),style:TextStyle(color:skin.accent,fontSize:14,fontWeight:FontWeight.w800)),Text(t('مساحة لا يراها غيرك','Private to you'),style:TextStyle(color:skin.accent.withValues(alpha:.75),fontSize:10))])]),actions:[
   _oursHeaderCircleButton(icon:Icons.search,accent:skin.accent,onPressed:_searchSelf),
   _oursHeaderCircleButton(icon:Icons.palette_outlined,accent:skin.accent,onPressed:_chooseTheme),
   _oursHeaderCircleButton(icon:Icons.wallpaper_outlined,accent:skin.accent,onPressed:_chooseWallpaper)
  ]),
  body:Stack(children:[
   if(wallpaperPath==null)Positioned.fill(child:IgnorePointer(child:CustomPaint(painter:_ChatAtmospherePainter(skin)))),
   if(wallpaperPath!=null)Positioned.fill(child:IgnorePointer(child:ClipRect(child:Transform.translate(offset:Offset(wallpaperOffsetX,wallpaperOffsetY),child:Transform.rotate(angle:wallpaperRotation,child:Transform.scale(scale:wallpaperZoom,child:Opacity(opacity:(.55+wallpaperOpacity).clamp(.55,1.0),child:Image.file(File(wallpaperPath!),fit:BoxFit.cover,errorBuilder:(_,__,___)=>CustomPaint(painter:_ChatAtmospherePainter(skin)))))))))),
   if(wallpaperPath!=null)Positioned.fill(child:IgnorePointer(child:ColoredBox(color:skin.bg.withValues(alpha:wallpaperDim)))),
    Positioned.fill(child:IgnorePointer(child:_oursAtmosphereDepth(skin))),
   Column(children:[
    Expanded(child:loading?Center(child:CircularProgressIndicator(color:skin.accent)):rows.isEmpty
     ?Center(child:Padding(padding:const EdgeInsets.all(28),child:Column(mainAxisSize:MainAxisSize.min,children:[
      Icon(Icons.bookmark_add_outlined,color:skin.accent,size:46),const SizedBox(height:12),
      Text(t('ابدأ أول رسالة لنفسك','Write your first note'),style:const TextStyle(color:Colors.white,fontSize:17,fontWeight:FontWeight.w700)),
      const SizedBox(height:6),Text(t('احفظ أفكارك ورسائلك وصورك وملفاتك هنا.','Keep your ideas, messages, photos and files here.'),style:TextStyle(color:skin.accent),textAlign:TextAlign.center)
     ])))
     :ListView.builder(controller:scroll,padding:const EdgeInsets.fromLTRB(14,14,14,18),itemCount:rows.length,itemBuilder:(c,i){
      final row=rows[i],type=(row['message_type']??'text').toString(),body=(row['body']??'').toString();
      final localPath=(row['local_file_path']??(File(body).existsSync()?body:null))?.toString()??'';
      final hasLocalMedia=localPath.isNotEmpty&&File(localPath).existsSync();
      final date=DateTime.tryParse(row['created_at']?.toString()??'')?.toLocal();
      final previous=i>0?DateTime.tryParse(rows[i-1]['created_at']?.toString()??'')?.toLocal():null;
      final showDate=date!=null&&(previous==null||DateUtils.dateOnly(date)!=DateUtils.dateOnly(previous));
      final showTimeGap=date!=null&&previous!=null&&!showDate&&date.difference(previous).abs()>const Duration(minutes:5);

      return Column(children:[
       if(showDate)Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:5),decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(14)),child:Text(_selfDate(date),style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w700)))),
       if(showTimeGap)_oursTimeGapPill(_selfTime(row['created_at']),skin,vertical:8),
       Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Column(
         mainAxisSize: MainAxisSize.min,
         crossAxisAlignment: CrossAxisAlignment.end,
         children: [
          Stack(
           clipBehavior: Clip.none,
           children: [
            GestureDetector(
             onLongPress: () => _noteActions(row),

             child: _OursUnifiedMessageSurface(
              skin: skin,
              isMine: true,
              isVisual: type == 'image' || type == 'sticker' || (type == 'file' && (row['mime_type'] ?? '').toString().startsWith('video/')),
              child: IntrinsicWidth(
               child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                 if (type == 'image' || type == 'sticker')
                  hasLocalMedia
                   ? GestureDetector(
                      onTap:()=>_openSelfImage(localPath),
                      child:type=='sticker'
                       ? Image.file(File(localPath),width:108,height:108,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent,size:38))
                       : ClipRRect(borderRadius:BorderRadius.circular(18),child:ConstrainedBox(
                          constraints:const BoxConstraints(maxWidth:178,maxHeight:220),
                          child:Image.file(File(localPath),fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent,size:38)),
                         )),
                     )
                   : FutureBuilder<String>(
                      future:_signedSelf(body),
                      builder:(c,s)=>s.hasData
                       ? GestureDetector(
                          onTap:()=>_openSelfImage(body),
                          child:type=='sticker'
                           ? Image.network(s.data!,width:108,height:108,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent,size:38))
                           : ClipRRect(borderRadius:BorderRadius.circular(18),child:ConstrainedBox(
                              constraints:const BoxConstraints(maxWidth:178,maxHeight:220),
                              child:Image.network(s.data!,fit:BoxFit.contain,errorBuilder:(_,__,___)=>Icon(Icons.broken_image_outlined,color:skin.accent,size:38)),
                             )),
                         )
                       : SizedBox(width:160,height:110,child:Center(child:CircularProgressIndicator(color:skin.accent))),
                     )
                 else if (type == 'file' && (row['mime_type'] ?? '').toString().startsWith('video/'))
                  hasLocalMedia
                   ? GestureDetector(
                      onTap:()=>_playSelfVideo(localPath),
                      child:ClipRRect(borderRadius:BorderRadius.circular(18),child:ConstrainedBox(
                       constraints:const BoxConstraints(maxWidth:178,maxHeight:220),
                       child:_LibraryVideoPreview(url:'',file:File(localPath),accent:skin.accent),
                      )),
                     )
                   : FutureBuilder<String>(
                      future:_signedSelf(body),
                      builder:(c,s)=>s.hasError
                       ? InkWell(onTap:()=>_playSelfVideo(body),child:Container(width:180,height:102,decoration:BoxDecoration(color:skin.partner,borderRadius:BorderRadius.circular(16)),child:Center(child:Text(t('تعذر تحميل المعاينة · اضغط للتشغيل','Preview unavailable · tap to play'),textAlign:TextAlign.center,style:TextStyle(color:skin.accent,fontSize:10,fontWeight:FontWeight.w700)))))
                       : s.hasData
                        ? GestureDetector(onTap:()=>_playSelfVideo(body),child:ClipRRect(borderRadius:BorderRadius.circular(18),child:ConstrainedBox(
                           constraints:const BoxConstraints(maxWidth:178,maxHeight:220),
                           child:_LibraryVideoPreview(url:s.data!,accent:skin.accent,maxWidth:178,maxHeight:220),
                          )))
                        : SizedBox(width:160,height:96,child:Center(child:CircularProgressIndicator(color:skin.accent))),
                     )
                 else if (type == 'file')
                  InkWell(
                   onTap:()=>_openSelfFile(hasLocalMedia?localPath:body),
                   child:Row(mainAxisSize:MainAxisSize.min,children:[
                    Icon(Icons.insert_drive_file_outlined,color:skin.accent,size:30),
                    const SizedBox(width:8),
                    Flexible(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                     Text((row['file_name']??body.split('/').last).toString(),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white)),
                     Text('${((row['file_size'] as num?)?.toInt()??0)/1024>1024?(((row['file_size'] as num?)?.toInt()??0)/1048576).toStringAsFixed(1)+' MB':(((row['file_size'] as num?)?.toInt()??0)/1024).toStringAsFixed(0)+' KB'} · ${(row['mime_type']??'').toString()}',style:TextStyle(color:skin.accent,fontSize:10)),
                    ])),
                   ]),
                  )
                 else if (type == 'audio')
                  _DirectAudioBubble(path:hasLocalMedia?localPath:body,skin:skin,signed:_signedSelf,cache:_cachedSelfMediaFile,ar:ar)
                 else
                  Text(body, textAlign: TextAlign.start, textDirection: _oursMessageTextDirection(body, Directionality.of(c)), style: const TextStyle(color: Colors.white, fontSize: 16.5, height: 1.32)),
                 if (row['pinned'] == true)
                  Padding(padding: const EdgeInsets.only(top: 4), child: Icon(Icons.push_pin_rounded, color: skin.accent, size: 12)),
                ],
               ),
              ),
             ),
            ),
            if (row['local_pending'] == true)
             PositionedDirectional(start: -16, top: 0, bottom: 0, child: Center(child: SizedBox(width: 11, height: 11, child: CircularProgressIndicator(strokeWidth: 1.6, color: skin.accent)))),
           ],
          ),
         ],
        ),
       )
      ]);
     })),
     OursMusicMiniBar(compact:true,backgroundColor:skin.partner.withValues(alpha:.96),accentColor:skin.accent,secondaryColor:skin.accent.withValues(alpha:.78)),
    SafeArea(
     top: false,
     child: Container(
      margin: const EdgeInsets.fromLTRB(10, 5, 10, 8),
      padding: const EdgeInsets.fromLTRB(9, 10, 9, 9),
      decoration: _oursGlassPanelDecoration(skin),
      child: recording
       ? Row(children: [
        IconButton(
         constraints: const BoxConstraints.tightFor(width: 42, height: 42),
         padding: EdgeInsets.zero,
         onPressed: sending ? null : () => _stopRecording(send: false),
         tooltip: t('إلغاء التسجيل', 'Cancel recording'),
         icon: Icon(Icons.close_rounded, color: skin.accent.withValues(alpha: .82), size: 21),
        ),
        Expanded(
         child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
           gradient: LinearGradient(begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd, colors: [skin.partner.withValues(alpha: .92), skin.partner.withValues(alpha: .58)]),
           borderRadius: BorderRadius.circular(20),
           border: Border.all(color: skin.accent.withValues(alpha: .22)),
          ),
          child: Row(children: [
           Icon(Icons.graphic_eq_rounded, color: skin.accent, size: 22),
           const SizedBox(width: 10),
           Expanded(child: Text(t('تسجيل صوتي', 'Recording audio'), style: TextStyle(color: skin.accent, fontSize: 12, fontWeight: FontWeight.w700))),
           Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(color: skin.bg.withValues(alpha: .48), borderRadius: BorderRadius.circular(12), border: Border.all(color: skin.accent.withValues(alpha: .16))),
            child: Text('${recordingElapsed.inMinutes.toString().padLeft(2, '0')}:${(recordingElapsed.inSeconds % 60).toString().padLeft(2, '0')}', style: TextStyle(color: skin.accent, fontSize: 15, fontWeight: FontWeight.w800, fontFeatures: const [FontFeature.tabularFigures()])),
           ),
          ]),
         ),
        ),
        IconButton(
         constraints: const BoxConstraints.tightFor(width: 42, height: 42),
         padding: EdgeInsets.zero,
         onPressed: sending ? null : () => _stopRecording(),
         tooltip: t('إيقاف وإرسال التسجيل', 'Stop and send recording'),
         icon: Icon(Icons.send_rounded, color: skin.accent),
        ),
       ])
       : Column(
        mainAxisSize: MainAxisSize.min,
        children: [
         if (uploading)
          Padding(
           padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
           child: LinearProgressIndicator(color: skin.accent, minHeight: 2),
          ),
         Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
           IconButton(
            constraints: const BoxConstraints.tightFor(width: 42, height: 42),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.standard,
            onPressed: uploading || sending ? null : _showAttachments,
            tooltip: t('إرفاق صورة أو ملف أو ملصق', 'Attach photo, file or sticker'),
            icon: uploading ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: skin.accent)) : Icon(Icons.add_circle_outline_rounded, color: skin.accent, size: 22),
           ),
           Expanded(
            child: TextField(
             controller: input,
             minLines: 1,
             maxLines: 5,
             textInputAction: TextInputAction.send,
             textDirection: Directionality.of(context),
             style: const TextStyle(fontSize: 14, height: 1.25),
             textAlignVertical: TextAlignVertical.center,
             onSubmitted: (_) => _send(),
             decoration: InputDecoration(
              isDense: true,
              hintText: t('اكتب لنفسك…', 'Write a note…'),
              hintStyle: const TextStyle(fontSize: 13, height: 1.25),
              filled: true,
              fillColor: skin.partner.withValues(alpha: .94),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(21), borderSide: BorderSide(color: skin.accent.withValues(alpha: .10), width: .7)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(21), borderSide: BorderSide(color: skin.accent.withValues(alpha: .10), width: .7)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(21), borderSide: BorderSide(color: skin.accent.withValues(alpha: .48), width: 1.1)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
             ),
            ),
           ),
           IconButton(
            constraints: const BoxConstraints.tightFor(width: 42, height: 42),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.standard,
            onPressed: uploading || sending ? null : _startRecording,
            tooltip: t('تسجيل صوتي', 'Record audio'),
            icon: Icon(Icons.mic_none_rounded, color: skin.accent, size: 22),
           ),
           IconButton.filled(
            constraints: const BoxConstraints.tightFor(width: 42, height: 42),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.standard,
            onPressed: sending || uploading ? null : _send,
            style: IconButton.styleFrom(backgroundColor: skin.accent, foregroundColor: skin.bg),
            icon: sending ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_rounded, size: 20),
           ),
          ],
         ),
        ],
       ),
     ),
    ),
   ])
  ]));
 }
}

Future<ui.Image> _decodeUiImage(Uint8List bytes){final completer=Completer<ui.Image>();ui.decodeImageFromList(bytes,completer.complete);return completer.future;}
class _StickerMakerDialog extends StatefulWidget{
 final Uint8List bytes;final String sourceName;final _ChatSkin skin;final bool ar;
 final Future<Uint8List> Function(Uint8List,String)? onAutoCutout;
 const _StickerMakerDialog({required this.bytes,required this.skin,required this.ar,this.sourceName='sticker-source.png',this.onAutoCutout});
 @override State<_StickerMakerDialog> createState()=>_StickerMakerDialogState();
}
class _StickerMakerDialogState extends State<_StickerMakerDialog>{
 late Uint8List workingBytes;
 bool aiProcessing=false;
 final List<Offset> points=[];
 final List<List<Offset>> doodles=[];
 final List<Color> doodleStrokeColors=[];
 List<Offset> activeDoodle=[];
 String mode='lasso',shape='circle',overlayText='',overlayEmoji='',textFontFamily='System';
 Color outlineColor=Colors.white,doodleColor=const Color(0xFFFFD66B),textColor=Colors.white;
 static const stickerFonts=['System','Cairo','Tajawal','Amiri','Noto Sans Arabic','Almarai','Changa','Lemonada','Roboto','Lobster','Playfair Display','Pacifico','Oswald','Merriweather'];
 double textScale=1.0;
 bool textBold=true;
 static const symbolSet=['✦','✧','★','☆','♡','♥','❥','❖','✿','❀','☾','☼','⚡','✓','✪','♛','♕','∞','☁','☻','!','?','♫','➳','واو ✦','تمام ✓','شكراً ♡','رائع ★','أحبها ♥','ممتاز ✧','يا سلام ❖','حلوة ✿','تم ✓','أبدعت ✦','WOW ★','NICE ✧','LOVE ♡','THANKS ❀','GREAT ❖'];
 double outline=5,shadow=5,brush=4;
 bool exporting=false,showOutline=true,showShadow=true;
 late Future<ui.Image> decoded;
 String t(String a,String e)=>widget.ar?a:e;
 static const palette=[Colors.white,Color(0xFFFFD66B),Color(0xFFFF5C8A),Color(0xFF7CFFF1),Color(0xFF8B72FF),Color(0xFF7FE08D),Color(0xFFFF9F43),Color(0xFF54A0FF),Color(0xFFFF6B81),Color(0xFF5F27CD),Color(0xFF01A3A4),Color(0xFFF368E0),Color(0xFF222F3E),Color(0xFF8395A7),Color(0xFFC8D6E5),Color(0xFF10AC84),Color(0xFFEE5253),Color(0xFF2E86DE),Color(0xFF341F97),Color(0xFFFFC312),Color(0xFF12CBC4),Color(0xFFED4C67),Color(0xFF9980FA),Color(0xFFBADC58)];
 @override void initState(){super.initState();workingBytes=Uint8List.fromList(widget.bytes);decoded=_decodeUiImage(workingBytes);}
 Future<void> _runAiCutout()async{
  final action=widget.onAutoCutout;
  if(action==null||aiProcessing)return;
  setState(()=>aiProcessing=true);
  try{
   final cutout=await action(workingBytes,widget.sourceName);
   if(!mounted)return;
   if(cutout.isEmpty)throw Exception('Empty AI cutout');
   setState((){
    workingBytes=cutout;
    decoded=_decodeUiImage(cutout);
    points.clear();
    mode='lasso';
   });
   ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تم عزل العنصر بنجاح، ويمكنك الآن تنقيح القص.','Subject isolated. You can now refine the cutout.'))));
  }catch(e){
   if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تعذر القص الذكي: $e','AI cutout failed: $e'))));
  }finally{if(mounted)setState(()=>aiProcessing=false);}
 }
 Path _selectionPath(double w,double h){
  if(mode=='shape'){
   final rect=Rect.fromLTWH(0,0,w,h).deflate(math.min(w,h)*.06);
   if(shape=='circle')return Path()..addOval(rect);
   if(shape=='square')return Path()..addRect(rect);
   if(shape=='heart'){
    final p=Path();final x=rect.left,y=rect.top,rw=rect.width,rh=rect.height;
    p.moveTo(x+rw*.5,y+rh*.92);p.cubicTo(x+rw*.35,y+rh*.78,x,y+rh*.52,x,y+rh*.29);p.cubicTo(x,y+rh*.02,x+rw*.34,y-rh*.02,x+rw*.5,y+rh*.23);p.cubicTo(x+rw*.66,y-rh*.02,x+rw,y+rh*.02,x+rw,y+rh*.29);p.cubicTo(x+rw,y+rh*.52,x+rw*.65,y+rh*.78,x+rw*.5,y+rh*.92);p.close();return p;
   }
   final p=Path();final cx=rect.center.dx,cy=rect.center.dy,outer=math.min(rect.width,rect.height)*.49,inner=outer*.43;
   for(int i=0;i<10;i++){final a=-math.pi/2+i*math.pi/5,r=i.isEven?outer:inner,pt=Offset(cx+math.cos(a)*r,cy+math.sin(a)*r);if(i==0)p.moveTo(pt.dx,pt.dy);else p.lineTo(pt.dx,pt.dy);}p.close();return p;
  }
  if(points.length<3)return Path()..addRect(Rect.fromLTWH(0,0,w,h));
  final p=Path()..moveTo(points.first.dx*w,points.first.dy*h);
  for(final v in points.skip(1)){p.lineTo(v.dx*w,v.dy*h);}p.close();return p;
 }
 Offset _normalized(Offset p,double w,double h)=>Offset((p.dx/w).clamp(0,1),(p.dy/h).clamp(0,1));
 Future<void> _create()async{
  if(exporting)return;
  if(mode=='lasso'&&points.length<3){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('ارسم تحديدًا حول العنصر أولًا','Trace around the subject first'))));return;}
  setState(()=>exporting=true);
  try{
   final source=await decoded;final sw=source.width.toDouble(),sh=source.height.toDouble();
   final path=_selectionPath(sw,sh);
   final bounds=path.getBounds().inflate(math.max(8.0,math.min(sw,sh)*.025)).intersect(Rect.fromLTWH(0,0,sw,sh));
   if(bounds.isEmpty)throw Exception('Empty selection');
   const target=512;final scale=math.min(target/bounds.width,target/bounds.height);
   final outW=math.max(1,(bounds.width*scale).round()),outH=math.max(1,(bounds.height*scale).round());
   final recorder=ui.PictureRecorder();final canvas=Canvas(recorder);
   canvas.scale(scale);canvas.translate(-bounds.left,-bounds.top);
   final paintPath=Path()..addPath(path,Offset.zero);
   if(showShadow&&shadow>0)canvas.drawShadow(paintPath,Colors.black.withValues(alpha:.45),shadow,true);
   canvas.save();canvas.clipPath(paintPath,doAntiAlias:true);
   canvas.drawImage(source,Offset.zero,Paint()..filterQuality=FilterQuality.high..isAntiAlias=true);
   canvas.restore();
   if(showOutline&&outline>0){canvas.drawPath(paintPath,Paint()..color=outlineColor..style=PaintingStyle.stroke..strokeWidth=outline*2..strokeJoin=StrokeJoin.round..isAntiAlias=true);}
   for(var i=0;i<doodles.length;i++){final stroke=doodles[i];if(stroke.length<2)continue;final p=Path()..moveTo(stroke.first.dx*sw,stroke.first.dy*sh);for(final v in stroke.skip(1)){p.lineTo(v.dx*sw,v.dy*sh);}canvas.drawPath(p,Paint()..color=(i<doodleStrokeColors.length?doodleStrokeColors[i]:doodleColor)..strokeWidth=brush*2..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round..style=PaintingStyle.stroke..isAntiAlias=true);}
   if(overlayText.trim().isNotEmpty){final tp=TextPainter(text:TextSpan(text:overlayText,style:(textFontFamily=='System'?const TextStyle():GoogleFonts.getFont(textFontFamily)).copyWith(color:textColor,fontSize:math.max(18,sw*.055)*textScale,fontWeight:textBold?FontWeight.w900:FontWeight.w500,shadows:[Shadow(color:Colors.black.withValues(alpha:.8),blurRadius:5,offset:const Offset(1,2))])),textDirection:widget.ar?ui.TextDirection.rtl:ui.TextDirection.ltr,textAlign:TextAlign.center,maxLines:3);tp.layout(maxWidth:bounds.width*.9);tp.paint(canvas,Offset(bounds.center.dx-tp.width/2,bounds.bottom-tp.height-bounds.height*.08));}
   if(overlayEmoji.isNotEmpty){final tp=TextPainter(text:TextSpan(text:overlayEmoji,style:TextStyle(color:doodleColor,fontSize:math.min(bounds.width,bounds.height)*.24,fontWeight:FontWeight.w900)),textDirection:ui.TextDirection.ltr);tp.layout();tp.paint(canvas,Offset(bounds.center.dx-tp.width/2,bounds.top+bounds.height*.08));}
   final rendered=await recorder.endRecording().toImage(outW,outH);
   final data=await rendered.toByteData(format:ui.ImageByteFormat.png);rendered.dispose();source.dispose();
   if(data==null)throw Exception('Sticker export failed');
   if(mounted)Navigator.pop(context,data.buffer.asUint8List());
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تعذر إنشاء الملصق','Could not create sticker'))));}
  finally{if(mounted)setState(()=>exporting=false);}
 }
 Widget _tool(String value,String ar,String en,IconData icon)=>ChoiceChip(label:Text(t(ar,en)),avatar:Icon(icon,size:15),selected:mode==value,onSelected:(_)=>setState(()=>mode=value),selectedColor:widget.skin.accent,backgroundColor:widget.skin.partner,labelStyle:const TextStyle(color:Colors.white,fontSize:10));
 @override
 Widget build(BuildContext context) {
  return Dialog.fullscreen(
   backgroundColor:const Color(0xFF090811),
   child:SafeArea(
    child:Column(
     children:[
      Padding(
       padding:const EdgeInsets.fromLTRB(14,8,8,8),
       child:Row(children:[
        Icon(Icons.auto_awesome_rounded,color:widget.skin.accent),
        const SizedBox(width:9),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         Text(t('استوديو إنشاء الملصقات','Sticker creation studio'),style:TextStyle(color:widget.skin.accent,fontSize:16,fontWeight:FontWeight.w900)),
         Text(t('قصّ، زيّن، ثم صدّر ملصقًا شفافًا','Cut, decorate, and export a transparent sticker'),style:TextStyle(color:Colors.white.withValues(alpha:.62),fontSize:10)),
        ])),
        IconButton(onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close_rounded,color:Colors.white)),
       ]),
      ),
      SingleChildScrollView(
       scrollDirection:Axis.horizontal,
       padding:const EdgeInsets.symmetric(horizontal:10),
       child:Row(children:[
        if(widget.onAutoCutout!=null)Padding(padding:const EdgeInsets.only(right:6),child:ActionChip(avatar:aiProcessing?const SizedBox(width:14,height:14,child:CircularProgressIndicator(strokeWidth:2)):Icon(Icons.auto_awesome_rounded,color:widget.skin.bg,size:16),label:Text(t('قص ذكي','AI cutout')),backgroundColor:widget.skin.accent,onPressed:aiProcessing?null:_runAiCutout)),
        _tool('lasso','حر','Freehand',Icons.gesture_rounded),
        const SizedBox(width:6),
        _tool('shape','أشكال','Shapes',Icons.category_outlined),
        const SizedBox(width:6),
        _tool('brush','رسم','Doodle',Icons.brush_rounded),
       ]),
      ),
      Expanded(
       child:Center(
        child:FutureBuilder<ui.Image>(
         future:decoded,
         builder:(ctx,s){
          if(!s.hasData)return CircularProgressIndicator(color:widget.skin.accent);
          final img=s.data!;
          final ratio=img.width/img.height;
          return LayoutBuilder(builder:(ctx,c){
           final width=math.min<double>(c.maxWidth,c.maxHeight*ratio);
           final height=width/ratio;
           return Container(
            width:width,
            height:height,
            decoration:BoxDecoration(color:const Color(0xFF20202B),borderRadius:BorderRadius.circular(18),border:Border.all(color:widget.skin.accent.withValues(alpha:.22))),
            child:ClipRRect(
             borderRadius:BorderRadius.circular(18),
             child:Stack(
              fit:StackFit.expand,
              children:[
               Image.memory(workingBytes,fit:BoxFit.contain),
               if(overlayText.isNotEmpty)Positioned(left:12,right:12,bottom:16,child:IgnorePointer(child:Text(overlayText,textAlign:TextAlign.center,maxLines:3,style:(textFontFamily=='System'?const TextStyle():GoogleFonts.getFont(textFontFamily)).copyWith(color:textColor,fontSize:math.max(18,width*.055)*textScale,fontWeight:textBold?FontWeight.w900:FontWeight.w500,shadows:const [Shadow(color:Colors.black,blurRadius:5)])))),
               if(overlayEmoji.isNotEmpty)Positioned(top:12,left:0,right:0,child:IgnorePointer(child:Text(overlayEmoji,textAlign:TextAlign.center,style:TextStyle(color:doodleColor,fontSize:math.min(width,height)*.18,fontWeight:FontWeight.w900)))),
               if(mode=='lasso'&&points.length>1)CustomPaint(painter:_StickerTracePainter(points)),
               if(mode=='shape')CustomPaint(painter:_StickerShapePainter(shape,widget.skin.accent)),
               if(mode=='brush')CustomPaint(painter:_StickerDoodlePainter(doodles,activeDoodle,doodleStrokeColors,doodleColor,brush)),
               GestureDetector(
                behavior:HitTestBehavior.opaque,
                onPanStart:(e)=>setState(()=>mode=='lasso'?points.add(_normalized(e.localPosition,width,height)):mode=='brush'?activeDoodle=[_normalized(e.localPosition,width,height)]:null),
                onPanUpdate:(e)=>setState(()=>mode=='lasso'?points.add(_normalized(e.localPosition,width,height)):mode=='brush'?activeDoodle.add(_normalized(e.localPosition,width,height)):null),
                onPanEnd:(_){
                 if(mode=='brush'&&activeDoodle.length>1){
                  setState((){
                   doodles.add(List<Offset>.from(activeDoodle));
                   doodleStrokeColors.add(doodleColor);
                   activeDoodle=[];
                  });
                 }
                },
               ),
              ],
             ),
            ),
           );
          });
         },
        ),
       ),
      ),
      Container(
       width:double.infinity,
       padding:const EdgeInsets.fromLTRB(12,8,12,12),
       decoration:BoxDecoration(color:widget.skin.partner,border:Border(top:BorderSide(color:widget.skin.accent.withValues(alpha:.2)))),
       child:Column(
        mainAxisSize:MainAxisSize.min,
        children:[
         if(mode=='shape')Row(
          mainAxisAlignment:MainAxisAlignment.spaceEvenly,
          children:[
           for(final entry in const [('circle',Icons.circle_outlined),('heart',Icons.favorite_border),('star',Icons.star_border),('square',Icons.crop_square)])
            IconButton(onPressed:()=>setState(()=>shape=entry.$1),tooltip:entry.$1,icon:Icon(entry.$2,color:shape==entry.$1?widget.skin.accent:Colors.white54)),
          ],
         ),
         if(mode=='lasso')Row(children:[
          Expanded(child:Text(t('ارسم بإصبعك حول العنصر. ما خارج المسار يصبح شفافًا.','Trace around the subject. Everything outside the path becomes transparent.'),style:TextStyle(color:Colors.white.withValues(alpha:.68),fontSize:10))),
          IconButton(onPressed:()=>setState(points.clear),tooltip:t('مسح التحديد','Clear selection'),icon:Icon(Icons.refresh_rounded,color:widget.skin.accent)),
          IconButton(onPressed:()=>setState(()=>points.isNotEmpty?points.removeLast():null),tooltip:t('تراجع','Undo'),icon:Icon(Icons.undo_rounded,color:widget.skin.accent)),
         ]),
         if(mode=='brush')Column(children:[
          Align(alignment:AlignmentDirectional.centerStart,child:Text(t('لون الرسم','Drawing color'),style:TextStyle(color:Colors.white70,fontSize:10))),
          SizedBox(height:38,child:ListView(scrollDirection:Axis.horizontal,children:[for(final color in palette)GestureDetector(onTap:()=>setState(()=>doodleColor=color),child:Container(width:26,height:26,margin:const EdgeInsetsDirectional.only(end:8,top:4),decoration:BoxDecoration(color:color,shape:BoxShape.circle,border:Border.all(color:doodleColor==color?widget.skin.accent:Colors.white38,width:doodleColor==color?3:1))))])),
          Row(children:[Expanded(child:Text(t('ارسم خطوطًا وزخارف فوق الملصق','Draw freehand decorations'),style:TextStyle(color:Colors.white70,fontSize:10))),
          IconButton(onPressed:()=>setState((){doodles.clear();doodleStrokeColors.clear();}),icon:Icon(Icons.delete_outline,color:widget.skin.accent)),
          ]),
         ]),
         Row(children:[
          Text(t('الإطار','Outline'),style:const TextStyle(color:Colors.white70,fontSize:10)),
          Switch(value:showOutline,onChanged:(v)=>setState(()=>showOutline=v),activeColor:widget.skin.accent),
          Expanded(child:Slider(value:outline,min:1,max:14,onChanged:(v)=>setState(()=>outline=v),activeColor:widget.skin.accent)),
          SizedBox(width:104,height:30,child:ListView(scrollDirection:Axis.horizontal,children:[for(final color in palette)GestureDetector(onTap:()=>setState(()=>outlineColor=color),child:Container(width:19,height:19,margin:const EdgeInsets.symmetric(horizontal:3,vertical:5),decoration:BoxDecoration(color:color,shape:BoxShape.circle,border:Border.all(color:outlineColor==color?widget.skin.accent:Colors.white54,width:outlineColor==color?3:1))))])),
         ]),
         Row(children:[
          Text(t('الظل','Shadow'),style:const TextStyle(color:Colors.white70,fontSize:10)),
          Switch(value:showShadow,onChanged:(v)=>setState(()=>showShadow=v),activeColor:widget.skin.accent),
          Expanded(child:Slider(value:shadow,min:0,max:16,onChanged:(v)=>setState(()=>shadow=v),activeColor:widget.skin.accent)),
          IconButton(
           tooltip:t('إضافة نص','Add text'),
           onPressed:()async{
            final ctrl=TextEditingController(text:overlayText);
            var pickedColor=textColor;var pickedScale=textScale;var pickedBold=textBold;var pickedFont=textFontFamily;
            final result=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(
             backgroundColor:widget.skin.bg,
             title:Text(t('تنسيق النص','Text styling'),style:TextStyle(color:widget.skin.accent)),
             content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
              TextField(controller:ctrl,maxLength:80,maxLines:2,style:const TextStyle(color:Colors.white),decoration:InputDecoration(hintText:t('اكتب النص الذي سيظهر على الملصق','Type text to place on your sticker'),hintStyle:const TextStyle(color:Colors.white38))),
              const SizedBox(height:10),
              DropdownButtonFormField<String>(value:pickedFont,dropdownColor:widget.skin.partner,decoration:InputDecoration(labelText:t('نوع الخط','Font family'),labelStyle:TextStyle(color:widget.skin.accent),enabledBorder:OutlineInputBorder(borderSide:BorderSide(color:widget.skin.accent.withValues(alpha:.35)),borderRadius:BorderRadius.circular(12))),items:[for(final font in stickerFonts)DropdownMenuItem(value:font,child:Text(font=='System'?t('الافتراضي','System'):font,style:TextStyle(color:Colors.white,fontFamily:font=='System'?null:font)))],onChanged:(value){if(value!=null)refresh(()=>pickedFont=value);}),
              const SizedBox(height:10),
              Wrap(spacing:7,runSpacing:7,children:[for(final color in palette)GestureDetector(onTap:()=>refresh(()=>pickedColor=color),child:Container(width:25,height:25,decoration:BoxDecoration(color:color,shape:BoxShape.circle,border:Border.all(color:pickedColor==color?widget.skin.accent:Colors.white30,width:pickedColor==color?3:1))))]),
              Row(children:[Text(t('الحجم','Size'),style:const TextStyle(color:Colors.white70)),Expanded(child:Slider(value:pickedScale,min:.65,max:2.2,onChanged:(v)=>refresh(()=>pickedScale=v),activeColor:widget.skin.accent))]),
              SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(t('خط عريض','Bold type'),style:const TextStyle(color:Colors.white)),value:pickedBold,onChanged:(v)=>refresh(()=>pickedBold=v),activeColor:widget.skin.accent),
             ])),
             actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(t('إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(t('تطبيق','Apply')))],
            )));
            if(result==true&&mounted)setState((){overlayText=ctrl.text.trim();textColor=pickedColor;textScale=pickedScale;textBold=pickedBold;textFontFamily=pickedFont;});
            ctrl.dispose();
           },
           icon:Icon(Icons.text_fields_rounded,color:widget.skin.accent),
          ),
          IconButton(
           tooltip:t('إضافة رمز','Add symbol'),
           onPressed:()async{
            final picked=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
             backgroundColor:widget.skin.bg,
             title:Text(t('رموز وزخارف','Symbols & ornaments'),style:TextStyle(color:widget.skin.accent)),
             content:SizedBox(width:320,child:SingleChildScrollView(child:Wrap(spacing:9,runSpacing:9,children:[for(final symbol in symbolSet)InkWell(onTap:()=>Navigator.pop(ctx,symbol),child:Container(height:44,padding:const EdgeInsets.symmetric(horizontal:9),alignment:Alignment.center,decoration:BoxDecoration(color:widget.skin.partner,borderRadius:BorderRadius.circular(12),border:Border.all(color:widget.skin.accent.withValues(alpha:.18))),child:Text(symbol,style:TextStyle(color:widget.skin.accent,fontSize:symbol.length>3?13:25,fontWeight:FontWeight.w900))))]))),
            ));
            if(picked!=null)setState(()=>overlayEmoji=picked);
           },
           icon:Icon(Icons.auto_awesome_mosaic_outlined,color:widget.skin.accent),
          ),
         ]),
         Row(children:[
          Expanded(child:OutlinedButton(onPressed:()=>Navigator.pop(context),child:Text(t('إلغاء','Cancel')))),
          const SizedBox(width:10),
          Expanded(child:FilledButton.icon(
           onPressed:exporting?null:_create,
           icon:exporting?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.auto_awesome_rounded),
           label:Text(t('إنشاء الملصق','Create sticker')),
           style:FilledButton.styleFrom(backgroundColor:widget.skin.accent,foregroundColor:widget.skin.bg),
          )),
         ]),
        ],
       ),
      ),
     ],
    ),
   ),
  );
 }

}

class _StickerTracePainter extends CustomPainter {
 final List<Offset> points;
 const _StickerTracePainter(this.points);
 @override
 void paint(Canvas canvas, Size size) {
  if(points.length<2)return;
  final path=Path()..moveTo(points.first.dx*size.width,points.first.dy*size.height);
  for(final point in points.skip(1)) {
   path.lineTo(point.dx*size.width,point.dy*size.height);
  }
  final paint=Paint()
   ..color=const Color(0xFF8BE7E1)
   ..strokeWidth=2.5
   ..strokeCap=StrokeCap.round
   ..style=PaintingStyle.stroke;
  canvas.drawPath(path,paint);
 }
 @override
 bool shouldRepaint(covariant _StickerTracePainter old)=>old.points!=points;
}

class _StickerShapePainter extends CustomPainter {
 final String shape;
 final Color color;
 const _StickerShapePainter(this.shape,this.color);
 @override
 void paint(Canvas canvas,Size size) {
  final rect=Rect.fromLTWH(size.width*.06,size.height*.06,size.width*.88,size.height*.88);
  final paint=Paint()
   ..color=color
   ..style=PaintingStyle.stroke
   ..strokeWidth=2.5;
  if(shape=='circle') {
   canvas.drawOval(rect,paint);
  } else if(shape=='square') {
   canvas.drawRect(rect,paint);
  } else if(shape=='heart') {
   final p=Path()
    ..moveTo(rect.center.dx,rect.bottom)
    ..cubicTo(rect.left,rect.height*.58,rect.left,rect.top,rect.center.dx,rect.top+rect.height*.28)
    ..cubicTo(rect.right,rect.top,rect.right,rect.height*.58,rect.center.dx,rect.bottom)
    ..close();
   canvas.drawPath(p,paint);
  } else {
   final p=Path();
   final outer=math.min(rect.width,rect.height)*.5;
   final inner=outer*.43;
   for(var i=0;i<10;i++) {
    final angle=-math.pi/2+i*math.pi/5;
    final radius=i.isEven?outer:inner;
    final point=Offset(rect.center.dx+math.cos(angle)*radius,rect.center.dy+math.sin(angle)*radius);
    if(i==0)p.moveTo(point.dx,point.dy);else p.lineTo(point.dx,point.dy);
   }
   p.close();
   canvas.drawPath(p,paint);
  }
 }
 @override
 bool shouldRepaint(covariant _StickerShapePainter old)=>old.shape!=shape||old.color!=color;
}

class _StickerDoodlePainter extends CustomPainter {
 final List<List<Offset>> strokes;
 final List<Offset> active;
 final List<Color> colors;
 final Color activeColor;
 final double width;
 const _StickerDoodlePainter(this.strokes,this.active,this.colors,this.activeColor,this.width);
 @override
 void paint(Canvas canvas,Size size) {
  for(var i=0;i<strokes.length+1;i++) {
   final stroke=i<strokes.length?strokes[i]:active;
   if(stroke.length<2)continue;
   final path=Path()..moveTo(stroke.first.dx*size.width,stroke.first.dy*size.height);
   for(final point in stroke.skip(1)) {
    path.lineTo(point.dx*size.width,point.dy*size.height);
   }
   final paint=Paint()
    ..color=i<strokes.length&&i<colors.length?colors[i]:activeColor
    ..strokeWidth=width
    ..strokeCap=StrokeCap.round
    ..style=PaintingStyle.stroke;
   canvas.drawPath(path,paint);
  }
 }
 @override
 bool shouldRepaint(covariant _StickerDoodlePainter old)=>old.strokes!=strokes||old.active!=active||old.colors!=colors||old.activeColor!=activeColor||old.width!=width;
}

class _ImageMarkupDialog extends StatefulWidget{
 final Uint8List bytes;final _ChatSkin skin;final bool ar;
 const _ImageMarkupDialog({required this.bytes,required this.skin,required this.ar});
 @override State<_ImageMarkupDialog> createState()=>_ImageMarkupDialogState();
}
class _ImageMarkupDialogState extends State<_ImageMarkupDialog>{
 final List<_MarkupStroke> strokes=[];List<Offset> current=[];Color color=const Color(0xFFFFD66B);
 double brush=5;bool highlighter=false,saving=false;late final Future<ui.Image> decodedFuture;
 static const colors=[Color(0xFFFFD66B),Color(0xFFFF5C8A),Color(0xFF7CFFF1),Colors.white,Color(0xFF8B72FF),Color(0xFF7FE08D)];
 @override void initState(){super.initState();decodedFuture=_decodeUiImage(widget.bytes);}
 String t(String a,String e)=>widget.ar?a:e;
 void _finishStroke(){if(current.length>1)strokes.add(_MarkupStroke(List<Offset>.from(current),color,brush,highlighter ? .48 : 1));current=[];}
 Future<void> _save()async{
  if(saving)return;setState(()=>saving=true);
  try{
   final decoded=await _decodeUiImage(widget.bytes);final recorder=ui.PictureRecorder();final canvas=Canvas(recorder);canvas.drawImage(decoded,Offset.zero,Paint());
   final sx=decoded.width.toDouble(),sy=decoded.height.toDouble();final all=[...strokes,if(current.length>1)_MarkupStroke(List<Offset>.from(current),color,brush,highlighter ? .48 : 1)];
   for(final stroke in all){if(stroke.points.length<2)continue;final path=Path()..moveTo(stroke.points.first.dx*sx,stroke.points.first.dy*sy);for(final p in stroke.points.skip(1)){path.lineTo(p.dx*sx,p.dy*sy);}canvas.drawPath(path,Paint()..color=stroke.color.withValues(alpha:stroke.opacity)..strokeWidth=math.max(stroke.width,decoded.width/900)..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round..style=PaintingStyle.stroke);}
   final image=await recorder.endRecording().toImage(decoded.width,decoded.height);final data=await image.toByteData(format:ui.ImageByteFormat.png);decoded.dispose();image.dispose();if(data==null)throw Exception('encode');
   final output=data.buffer.asUint8List();await Gal.putImageBytes(output,name:'OURS_edit_${DateTime.now().millisecondsSinceEpoch}');
   if(mounted){Navigator.pop(context);ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تم حفظ الصورة المعدلة في معرض الجهاز','Edited image saved to device gallery'))));}
  }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تعذر حفظ التعديلات','Could not save edits'))));}
  finally{if(mounted)setState(()=>saving=false);}
 }
 @override Widget build(BuildContext context)=>Dialog.fullscreen(backgroundColor:widget.skin.bg,child:SafeArea(child:Column(children:[
  Padding(padding:const EdgeInsets.fromLTRB(12,5,8,5),child:Row(children:[Icon(Icons.draw_rounded,color:widget.skin.accent),const SizedBox(width:8),Expanded(child:Text(t('استوديو تعديل الصور','Photo editing studio'),style:TextStyle(color:widget.skin.accent,fontWeight:FontWeight.w900,fontSize:16))),IconButton(onPressed:()=>setState(()=>strokes.clear()),tooltip:t('مسح الكل','Clear all'),icon:Icon(Icons.delete_outline_rounded,color:widget.skin.accent)),IconButton(onPressed:()=>setState(()=>strokes.isNotEmpty?strokes.removeLast():null),tooltip:t('تراجع','Undo'),icon:Icon(Icons.undo_rounded,color:widget.skin.accent))])),
  Expanded(child:Center(child:LayoutBuilder(builder:(ctx,box)=>FutureBuilder<ui.Image>(future:decodedFuture,builder:(ctx,s){
   if(!s.hasData)return CircularProgressIndicator(color:widget.skin.accent);final img=s.data!,ratio=img.width/img.height;final w=math.min<double>(box.maxWidth,box.maxHeight*ratio),h=w/ratio;
   return SizedBox(width:w,height:h,child:Stack(fit:StackFit.expand,children:[Image.memory(widget.bytes,fit:BoxFit.fill),CustomPaint(painter:_MarkupPainter([...strokes,if(current.length>1)_MarkupStroke(current,color,brush,highlighter ? .48 : 1)])),GestureDetector(behavior:HitTestBehavior.translucent,onPanStart:(e)=>setState(()=>current=[Offset((e.localPosition.dx/w).clamp(0,1),(e.localPosition.dy/h).clamp(0,1))]),onPanUpdate:(e)=>setState(()=>current.add(Offset((e.localPosition.dx/w).clamp(0,1),(e.localPosition.dy/h).clamp(0,1)))),onPanEnd:(_)=>setState(_finishStroke))]));
  })))),
  Container(padding:const EdgeInsets.fromLTRB(12,8,12,12),decoration:BoxDecoration(color:widget.skin.partner,border:Border(top:BorderSide(color:widget.skin.accent.withValues(alpha:.2)))),child:Column(mainAxisSize:MainAxisSize.min,children:[
   Row(children:[ChoiceChip(label:Text(t('قلم','Pen')),selected:!highlighter,onSelected:(_)=>setState(()=>highlighter=false),selectedColor:widget.skin.accent.withValues(alpha:.24),labelStyle:const TextStyle(color:Colors.white)),const SizedBox(width:8),ChoiceChip(label:Text(t('تمييز','Highlighter')),selected:highlighter,onSelected:(_)=>setState(()=>highlighter=true),selectedColor:widget.skin.accent.withValues(alpha:.24),labelStyle:const TextStyle(color:Colors.white)),const Spacer(),Text(t('السُمك','Size'),style:TextStyle(color:Colors.white.withValues(alpha:.7),fontSize:10)),SizedBox(width:105,child:Slider(value:brush,min:2,max:18,onChanged:(v)=>setState(()=>brush=v),activeColor:widget.skin.accent))]),
   Row(children:[for(final c in colors)Expanded(child:GestureDetector(onTap:()=>setState(()=>color=c),child:Center(child:AnimatedContainer(duration:const Duration(milliseconds:120),width:color==c?29:24,height:color==c?29:24,decoration:BoxDecoration(color:c,shape:BoxShape.circle,border:Border.all(color:color==c?widget.skin.accent:Colors.white54,width:color==c?3:1)))))),const Spacer(),FilledButton.icon(onPressed:saving?null:_save,icon:saving?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.save_alt_rounded),label:Text(t('حفظ الصورة','Save image')),style:FilledButton.styleFrom(backgroundColor:widget.skin.accent,foregroundColor:widget.skin.bg))])
  ]))
 ])));
}
class _MarkupStroke{final List<Offset> points;final Color color;final double width,opacity;const _MarkupStroke(this.points,this.color,this.width,this.opacity);}
class _MarkupPainter extends CustomPainter{
 final List<_MarkupStroke> strokes;const _MarkupPainter(this.strokes);
 @override void paint(Canvas canvas,Size size){for(final stroke in strokes){if(stroke.points.length<2)continue;final path=Path()..moveTo(stroke.points.first.dx*size.width,stroke.points.first.dy*size.height);for(final p in stroke.points.skip(1)){path.lineTo(p.dx*size.width,p.dy*size.height);}canvas.drawPath(path,Paint()..color=stroke.color.withValues(alpha:stroke.opacity)..strokeWidth=stroke.width..strokeCap=StrokeCap.round..strokeJoin=StrokeJoin.round..style=PaintingStyle.stroke);}}
 @override bool shouldRepaint(covariant _MarkupPainter old)=>old.strokes!=strokes;
}
class _ChatDetailsPage extends StatefulWidget{
 final String partnerId,partnerName,conversationId,messageFontFamily;final _ChatSkin skin;final Widget Function() profile;final VoidCallback nickname,search,media,files;final Future<void> Function() themes,wallpaper;final Future<void> Function(String) onMessageFontChanged;
 const _ChatDetailsPage({required this.partnerId,required this.partnerName,required this.conversationId,required this.messageFontFamily,required this.onMessageFontChanged,required this.skin,required this.profile,required this.nickname,required this.search,required this.media,required this.files,required this.themes,required this.wallpaper});
 @override State<_ChatDetailsPage> createState()=>_ChatDetailsPageState();
}
class _ChatDetailsPageState extends State<_ChatDetailsPage>{
 late String selectedFont;
 bool showAllFonts=false;
 static const fonts=['System',...OursMessageFonts.names];
 @override void initState(){super.initState();selectedFont=widget.messageFontFamily;}
 @override void didUpdateWidget(covariant _ChatDetailsPage oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.messageFontFamily!=widget.messageFontFamily)selectedFont=widget.messageFontFamily;}
 @override Widget build(BuildContext context){final ar=Localizations.localeOf(context).languageCode=='ar';String t(String a,String e)=>ar?a:e;
 Widget section(String title)=>Padding(padding:const EdgeInsets.fromLTRB(5,20,5,9),child:Text(title,style:TextStyle(color:widget.skin.accent,fontSize:12,fontWeight:FontWeight.w800,letterSpacing:.4)));
 Widget tile(IconData icon,String title,String subtitle,VoidCallback action)=>_ChatDetailTile(icon:icon,title:title,subtitle:subtitle,accent:widget.skin.accent,onTap:action);
 final skin=widget.skin;
 return Scaffold(backgroundColor:skin.bg,appBar:AppBar(backgroundColor:Colors.transparent,flexibleSpace:Padding(padding:const EdgeInsets.fromLTRB(10,6,10,4),child:DecoratedBox(decoration:_oursGlassPanelDecoration(skin,radius:22))),title:Text(t('تفاصيل المحادثة','Chat details')),centerTitle:true),body:ListView(padding:const EdgeInsets.fromLTRB(16,12,16,28),children:[
  Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[skin.mine,skin.partner,skin.bg]),borderRadius:BorderRadius.circular(26),border:Border.all(color:skin.accent.withValues(alpha:.3))),child:Column(children:[
   Container(width:86,height:86,decoration:BoxDecoration(shape:BoxShape.circle,color:skin.accent.withValues(alpha:.14),border:Border.all(color:skin.accent.withValues(alpha:.6),width:2)),child:Icon(Icons.person_rounded,color:skin.accent,size:44)),
   const SizedBox(height:12),Text(widget.partnerName,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:21)),Text(t('مساحتكما الخاصة','Your private space'),style:TextStyle(color:skin.accent,fontSize:11)),
   const SizedBox(height:14),FilledButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>widget.profile())),icon:const Icon(Icons.person_outline_rounded),label:Text(t('الملف الشخصي','Profile')),style:FilledButton.styleFrom(backgroundColor:skin.accent,foregroundColor:skin.bg))
  ])),
  section(t('المحتوى المشترك','Shared content')),
  Row(children:[Expanded(child:_ChatDetailTile(icon:Icons.photo_library_rounded,title:t('الوسائط','Media'),subtitle:t('صور ومقاطع','Photos & videos'),accent:skin.accent,onTap:widget.media)),const SizedBox(width:10),Expanded(child:_ChatDetailTile(icon:Icons.folder_rounded,title:t('الملفات','Files'),subtitle:t('ملفات ومرفقات','Files & attachments'),accent:skin.accent,onTap:widget.files))]),
  section(t('مظهر الرسائل','Message appearance')),
  Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:10),decoration:BoxDecoration(color:const Color(0xFF211D30),borderRadius:BorderRadius.circular(16),border:Border.all(color:skin.accent.withValues(alpha:.18))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Row(children:[Icon(Icons.text_fields_rounded,color:skin.accent,size:19),const SizedBox(width:8),Expanded(child:Text(t('الخط الحالي: ','Current font: ')+(selectedFont=='System'?t('الافتراضي','System default'):selectedFont),style:TextStyle(color:skin.accent,fontSize:11,fontWeight:FontWeight.w700))),TextButton.icon(onPressed:()=>setState(()=>showAllFonts=!showAllFonts),icon:Icon(showAllFonts?Icons.expand_less_rounded:Icons.expand_more_rounded,size:16),label:Text(showAllFonts?t('إخفاء','Hide'):t('الخطوط','Fonts')),style:TextButton.styleFrom(foregroundColor:skin.accent,padding:const EdgeInsets.symmetric(horizontal:7),minimumSize:Size.zero))]),
   Container(width:double.infinity,padding:const EdgeInsets.symmetric(horizontal:10,vertical:7),decoration:BoxDecoration(color:skin.mine.withValues(alpha:.25),borderRadius:BorderRadius.circular(11)),child:Text(t('أجمل التفاصيل هي التي نتشاركها معًا','The little things are better when shared'),maxLines:1,overflow:TextOverflow.ellipsis,style:selectedFont=='System'?const TextStyle(color:Colors.white,fontSize:13.5,fontWeight:FontWeight.w600):GoogleFonts.getFont(selectedFont,color:Colors.white,fontSize:13.5,fontWeight:FontWeight.w600))),
   if(showAllFonts)Padding(padding:const EdgeInsets.only(top:9),child:Wrap(spacing:6,runSpacing:6,children:fonts.map((name){final selected=selectedFont==name;return ChoiceChip(label:Text(name=='System'?t('الافتراضي','System default'):name,style:TextStyle(color:selected?skin.bg:Colors.white,fontSize:9.5,fontWeight:FontWeight.w700)),selected:selected,showCheckmark:false,selectedColor:skin.accent,backgroundColor:skin.bg.withValues(alpha:.75),side:BorderSide(color:selected?skin.accent:skin.accent.withValues(alpha:.18)),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),visualDensity:VisualDensity.compact,onSelected:(_ )async{setState(()=>selectedFont=name);await widget.onMessageFontChanged(name);});}).toList())),
   if(showAllFonts)Align(alignment:AlignmentDirectional.centerEnd,child:TextButton.icon(onPressed:selectedFont=='System'?null:()async{setState(()=>selectedFont='System');await widget.onMessageFontChanged('System');},icon:const Icon(Icons.restart_alt_rounded,size:15),label:Text(t('استعادة الافتراضي','Restore default')),style:TextButton.styleFrom(foregroundColor:skin.accent,padding:const EdgeInsets.symmetric(horizontal:6),minimumSize:Size.zero)))
  ])),
  section(t('إدارة المحادثة','Conversation')),
  tile(Icons.search_rounded,t('البحث في الرسائل','Search messages'),t('اعثر على رسالة بسرعة','Find a message quickly'),widget.search),
  tile(Icons.person_pin_rounded,t('اسم خاص للطرف الآخر','Private nickname'),t('اسم يظهر في جهازك فقط','Only on your device'),widget.nickname),
  tile(Icons.palette_rounded,t('أجواء المحادثة','Chat atmosphere'),t('ثيمات حية وألوان مميزة','Vibrant themes and colors'),()=>widget.themes()),
  tile(Icons.wallpaper_rounded,t('خلفية المحادثة','Chat wallpaper'),t('اختر صورة واضبط وضوحها بشكل مستقل عن الثيم','Choose a photo and adjust visibility independently'),()=>widget.wallpaper()),
 ]));
 }
}
class _ChatDetailTile extends StatelessWidget{
 final IconData icon;final String title,subtitle;final Color accent;final VoidCallback onTap;
 const _ChatDetailTile({required this.icon,required this.title,required this.subtitle,required this.accent,required this.onTap});
 @override Widget build(BuildContext c)=>InkWell(onTap:onTap,borderRadius:BorderRadius.circular(17),child:Container(height:84,margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.symmetric(horizontal:14,vertical:13),decoration:BoxDecoration(color:const Color(0xFF211D30),borderRadius:BorderRadius.circular(17),border:Border.all(color:accent.withValues(alpha:.15))),child:Row(children:[Container(width:38,height:38,decoration:BoxDecoration(color:accent.withValues(alpha:.12),borderRadius:BorderRadius.circular(12)),child:Icon(icon,color:accent,size:21)),const SizedBox(width:11),Expanded(child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800)),const SizedBox(height:3),Text(subtitle,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:accent.withValues(alpha:.8),fontSize:11))])),Icon(Icons.chevron_right_rounded,color:accent.withValues(alpha:.6))])));}



class _PreviewStrokePainter extends CustomPainter{
 final List<List<Offset>> strokes;
 const _PreviewStrokePainter(this.strokes);
 @override void paint(Canvas canvas,Size size){
  for(final stroke in strokes){if(stroke.length<2)continue;final path=Path()..moveTo(stroke.first.dx*size.width,stroke.first.dy*size.height);for(final point in stroke.skip(1)){path.lineTo(point.dx*size.width,point.dy*size.height);}canvas.drawPath(path,Paint()..color=const Color(0xFFFFD66B)..strokeWidth=4..strokeCap=StrokeCap.round..style=PaintingStyle.stroke);}
 }
 @override bool shouldRepaint(covariant _PreviewStrokePainter old)=>old.strokes!=strokes;
}


class _TemporaryVideoAspectPreview extends StatefulWidget {
 final String url;final Color accent;final File? file;
 const _TemporaryVideoAspectPreview({required this.url,required this.accent,this.file});
 @override State<_TemporaryVideoAspectPreview> createState()=>_TemporaryVideoAspectPreviewState();
}
class _TemporaryVideoAspectPreviewState extends State<_TemporaryVideoAspectPreview>{
 VideoPlayerController? controller;
 @override void initState(){super.initState();_initialize();}
 @override void didUpdateWidget(covariant _TemporaryVideoAspectPreview oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.url!=widget.url||oldWidget.file?.path!=widget.file?.path){controller?.dispose();controller=null;_initialize();}}
 Future<void> _initialize()async{
  final player=widget.file!=null?VideoPlayerController.file(widget.file!):VideoPlayerController.networkUrl(Uri.parse(widget.url));
  controller=player;
  try{await player.initialize().timeout(const Duration(seconds:30));await player.pause();if(mounted)setState((){});}
  catch(_){await player.dispose();if(identical(controller,player))controller=null;if(mounted)setState((){});}
 }
 @override void dispose(){controller?.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  final player=controller;
  final ratio=player!=null&&player.value.isInitialized&&player.value.aspectRatio>0?player.value.aspectRatio:16/9;
  return AspectRatio(aspectRatio:ratio,child:Stack(fit:StackFit.expand,children:[
   DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[widget.accent.withValues(alpha:.30),const Color(0xFF302A40),widget.accent.withValues(alpha:.18)]))),
   if(player!=null&&player.value.isInitialized)ImageFiltered(imageFilter:ImageFilter.blur(sigmaX:30,sigmaY:30),child:VideoPlayer(player)),
  ]));
 }
}

class _OursVideoPlayerScreen extends StatefulWidget{
 final String url;final File? file;final Color accent;final bool ar;
 const _OursVideoPlayerScreen({required this.url,required this.accent,required this.ar,this.file});
 @override State<_OursVideoPlayerScreen> createState()=>_OursVideoPlayerScreenState();
}
class _OursVideoPlayerScreenState extends State<_OursVideoPlayerScreen>{
 VideoPlayerController? controller;String? error;
 String _clock(Duration d)=>'${d.inMinutes.toString().padLeft(2,'0')}:${(d.inSeconds%60).toString().padLeft(2,'0')}';
 @override void initState(){super.initState();_initialize();}
 Future<void> _initialize()async{
  final player=widget.file!=null?VideoPlayerController.file(widget.file!):VideoPlayerController.networkUrl(Uri.parse(widget.url));controller=player;
  try{await player.initialize();await player.setLooping(false);if(!mounted)return;setState((){});await player.play();}
  catch(e){await player.dispose();if(mounted)setState(()=>error=e.toString());}
 }
 @override void dispose(){final old=controller;controller=null;old?.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  final t=(String ar,String en)=>widget.ar?ar:en;final player=controller;
  return Scaffold(backgroundColor:const Color(0xFF08070D),appBar:AppBar(backgroundColor:const Color(0xFF08070D),foregroundColor:Colors.white,title:Text(t('مشاهدة الفيديو','Watch video'),style:const TextStyle(fontSize:16,fontWeight:FontWeight.w800))),body:error!=null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.error_outline_rounded,color:widget.accent,size:42),const SizedBox(height:12),Text(t('تعذر تشغيل هذا الفيديو. تحقق من الاتصال أو صيغة الملف.','This video could not be played. Check the connection or file format.'),textAlign:TextAlign.center,style:const TextStyle(color:Colors.white)),const SizedBox(height:10),TextButton(onPressed:()=>Navigator.pop(context),child:Text(t('إغلاق','Close'),style:TextStyle(color:widget.accent)))]))):player==null||!player.value.isInitialized?Center(child:CircularProgressIndicator(color:widget.accent)):ValueListenableBuilder<VideoPlayerValue>(valueListenable:player,builder:(context,value,_){
   final duration=value.duration,current=value.position,max=duration.inMilliseconds>0?duration.inMilliseconds.toDouble():1.0,progress=current.inMilliseconds.toDouble().clamp(0.0,max).toDouble(),ratio=value.aspectRatio>0?value.aspectRatio:16/9;
   return Column(children:[
    Expanded(child:Center(child:Padding(padding:const EdgeInsets.all(8),child:AspectRatio(aspectRatio:ratio,child:VideoPlayer(player))))),
    Container(width:double.infinity,padding:const EdgeInsets.fromLTRB(14,12,14,20),decoration:BoxDecoration(color:const Color(0xFF171421),border:Border(top:BorderSide(color:widget.accent.withValues(alpha:.22)))),child:Column(children:[
     Row(children:[Text(_clock(current),style:const TextStyle(color:Colors.white,fontSize:11)),Expanded(child:Slider(value:progress,min:0,max:max,activeColor:widget.accent,inactiveColor:Colors.white24,onChanged:(v)=>player.seekTo(Duration(milliseconds:v.round())))),Text(_clock(duration),style:TextStyle(color:Colors.white.withValues(alpha:.65),fontSize:11))]),
     Row(mainAxisAlignment:MainAxisAlignment.center,children:[IconButton(onPressed:()=>player.seekTo(Duration(seconds:(current.inSeconds-10).clamp(0,duration.inSeconds).toInt())),icon:const Icon(Icons.replay_10_rounded,color:Colors.white,size:27)),const SizedBox(width:16),IconButton(onPressed:()=>value.isPlaying?player.pause():player.play(),icon:Icon(value.isPlaying?Icons.pause_circle_filled_rounded:Icons.play_circle_fill_rounded,color:widget.accent,size:48)),const SizedBox(width:16),IconButton(onPressed:()=>player.seekTo(Duration(seconds:(current.inSeconds+10).clamp(0,duration.inSeconds).toInt())),icon:const Icon(Icons.forward_10_rounded,color:Colors.white,size:27))])
    ]))
   ]);
  }));
 }
}
class _LibraryVideoPreview extends StatefulWidget {
 final String url;final Color accent;final File? file;final double? maxWidth,maxHeight;
 const _LibraryVideoPreview({required this.url,required this.accent,this.file,this.maxWidth,this.maxHeight});
 @override State<_LibraryVideoPreview> createState()=>_LibraryVideoPreviewState();
}
class _LibraryVideoPreviewState extends State<_LibraryVideoPreview> {
 VideoPlayerController? controller;bool failed=false;
 @override void initState(){super.initState();_initialize();}
 @override void didUpdateWidget(covariant _LibraryVideoPreview oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.url!=widget.url||oldWidget.file?.path!=widget.file?.path){final old=controller;controller=null;failed=false;old?.dispose();_initialize();}}
 Future<void> _initialize()async{
  final player=widget.file!=null?VideoPlayerController.file(widget.file!):VideoPlayerController.networkUrl(Uri.parse(widget.url));controller=player;
  try{await player.initialize().timeout(const Duration(seconds:30));await player.setVolume(0);await player.seekTo(Duration.zero);await player.pause();if(mounted&&identical(controller,player))setState(()=>failed=false);}
  catch(_){await player.dispose();if(identical(controller,player)){controller=null;if(mounted)setState(()=>failed=true);}}
 }
 @override void dispose(){final old=controller;controller=null;old?.dispose();super.dispose();}
 @override Widget build(BuildContext context){
  final player=controller;
  final maxWidth=widget.maxWidth??math.min(280.0,MediaQuery.of(context).size.width*.78);
  final maxHeight=widget.maxHeight??math.min(360.0,MediaQuery.of(context).size.height*.48);
  final ratio=player!=null&&player.value.isInitialized&&player.value.aspectRatio>0?player.value.aspectRatio:16/9;
  var width=maxWidth,height=width/ratio;
  if(height>maxHeight){height=maxHeight;width=height*ratio;}
  if(width>maxWidth){width=maxWidth;height=width/ratio;}
  return SizedBox(width:width,height:height,child:ClipRRect(borderRadius:BorderRadius.circular(14),child:Stack(fit:StackFit.expand,children:[
   if(player!=null&&player.value.isInitialized)Center(child:AspectRatio(aspectRatio:ratio,child:VideoPlayer(player)))
   else DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[widget.accent.withValues(alpha:.30),const Color(0xFF302A40),widget.accent.withValues(alpha:.18)])),child:Center(child:failed?Icon(Icons.movie_outlined,color:widget.accent,size:30):SizedBox(width:22,height:22,child:CircularProgressIndicator(color:widget.accent,strokeWidth:2)))),
   Center(child:Container(width:38,height:38,decoration:BoxDecoration(color:Colors.black.withValues(alpha:.52),shape:BoxShape.circle,border:Border.all(color:Colors.white.withValues(alpha:.78))),child:const Icon(Icons.play_arrow_rounded,color:Colors.white,size:27)))
  ])));
 }
}
