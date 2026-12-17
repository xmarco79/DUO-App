import 'dart:async';
import 'dart:math' as math;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/ours_offline_service.dart';
import 'ours_direct_chat_page.dart';
import 'ours_profile_page.dart';
import 'ours_music_page.dart';
import 'ours_watch_chat_panel.dart';
import 'ours_studio_page.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../notifications/ours_notifications.dart';

const _p=Color(0xFF29213D), _l=Color(0xFFB9A2D5), _g=Color(0xFFD9BC86), _gold=_g, _navy=Color(0xFF10101C), _lavender=_l;
String _t(BuildContext c,String a,String e)=>Localizations.localeOf(c).languageCode=='ar'?a:e;

class OursIncomingWatchMedia {
  static final ValueNotifier<String?> pending = ValueNotifier<String?>(null);
}

class OursSocialHomePage extends StatefulWidget {
 final VoidCallback onProfileTap; final ValueChanged<String> onChatTap;
 const OursSocialHomePage({super.key,required this.onProfileTap,required this.onChatTap});
 @override State<OursSocialHomePage> createState()=>_OursSocialHomePageState();
}
class _OursSocialHomePageState extends State<OursSocialHomePage> with WidgetsBindingObserver{
 final db=Supabase.instance.client; int tab=0,unreadMessages=0; String? spaceId,error,conversationId,partnerId,partnerName,partnerAlias,partnerAvatarUrl; bool loading=true;RealtimeChannel? unreadChannel,presenceChannel;
 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);_load();}
 String get _homeCacheKey=>'ours_home_offline_${db.auth.currentUser!.id}';
 Future<void> _load() async {
  var restored=false;
  try{
   final prefs=await SharedPreferences.getInstance();
   final cached=prefs.getString(_homeCacheKey);
   if(cached!=null){
    final data=Map<String,dynamic>.from(jsonDecode(cached) as Map);
    if(mounted){
     setState((){
      spaceId=data['space_id']?.toString();conversationId=data['conversation_id']?.toString();
      partnerId=data['partner_id']?.toString();partnerName=data['partner_name']?.toString();
      partnerAlias=data['partner_alias']?.toString();partnerAvatarUrl=data['partner_avatar_url']?.toString();
      loading=false;
     });
     restored=spaceId!=null&&conversationId!=null&&partnerId!=null;
    }
   }
  }catch(_){}
  try{
  final raw=await db.rpc('ensure_ours_pair_space').timeout(const Duration(seconds:7)); final m=Map<String,dynamic>.from(raw as Map);
  final me=db.auth.currentUser!.id;
  String? foundConversation=m['conversation_id']?.toString(),foundPartner,foundName,foundAvatar;
  if(foundConversation!=null&&foundConversation.isNotEmpty){
   final members=await db.from('duo_conversation_members').select('user_id').eq('conversation_id',foundConversation).timeout(const Duration(seconds:7));
   final others=members.where((row)=>row['user_id'].toString()!=me).toList();
   if(others.isNotEmpty){
    foundPartner=others.first['user_id'].toString();
    final profile=await db.from('duo_profiles').select('username,display_name,avatar_path').eq('user_id',foundPartner).maybeSingle().timeout(const Duration(seconds:7));
    final display=profile?['display_name']?.toString().trim()??'';
    foundName=display.isNotEmpty?display:(profile?['username']?.toString()??'zoi');
    final avatar=profile?['avatar_path']?.toString();
    if(avatar!=null&&avatar.isNotEmpty){try{foundAvatar=db.storage.from('ours-avatars').getPublicUrl(avatar);}catch(_){}}
   }
  }
  final prefs=await SharedPreferences.getInstance();
  final alias=foundPartner==null?null:prefs.getString('ours_partner_alias_${me}_$foundPartner');
  if(mounted)setState(() { spaceId=m['space_id'].toString(); conversationId=foundConversation; partnerId=foundPartner; partnerName=foundName; partnerAlias=alias; partnerAvatarUrl=foundAvatar; loading=false; });
  try{await prefs.setString(_homeCacheKey,jsonEncode({'space_id':spaceId,'conversation_id':conversationId,'partner_id':partnerId,'partner_name':partnerName,'partner_alias':partnerAlias,'partner_avatar_url':partnerAvatarUrl}));}catch(_){}
  if(foundConversation!=null){await _refreshUnread();_listenUnread();}
  _startPresence();
 }catch(e){if(mounted){if(restored){setState(()=>loading=false);}else{setState(() { error=e.toString(); loading=false; });}}}}
 Future<void> _refreshUnread()async{
  final id=conversationId;if(id==null||db.auth.currentUser==null)return;
  try{
   final rows=await db.from('duo_direct_messages').select('id').eq('conversation_id',id).neq('sender_id',db.auth.currentUser!.id).isFilter('read_at',null);
   if(mounted)setState(()=>unreadMessages=rows.length);
  }catch(_){}
 }
 void _listenUnread(){
  final id=conversationId;if(id==null)return;
  if(unreadChannel!=null)db.removeChannel(unreadChannel!);
  unreadChannel=db.channel('ours-home-unread-$id')
   .onPostgresChanges(event:PostgresChangeEvent.all,schema:'public',table:'duo_direct_messages',filter:PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'conversation_id',value:id),callback:(_)=>_refreshUnread())
   .subscribe();
 }
 void _startPresence(){
  final id=spaceId;if(id==null||db.auth.currentUser==null)return;
  if(presenceChannel!=null)db.removeChannel(presenceChannel!);
  presenceChannel=db.channel('duo-space:${id}:live',opts:const RealtimeChannelConfig(private:true));
  presenceChannel!.subscribe((status,error)async{
   if(status==RealtimeSubscribeStatus.subscribed){
    await presenceChannel?.track({'user_id':db.auth.currentUser!.id,'online_at':DateTime.now().toIso8601String()});
    await db.rpc('touch_ours_presence');
   }
  });
 }
 @override void didChangeAppLifecycleState(AppLifecycleState state){
  if(state==AppLifecycleState.paused||state==AppLifecycleState.inactive||state==AppLifecycleState.detached){
   if(presenceChannel!=null)unawaited(presenceChannel!.untrack().then<void>((_){}));
   unawaited(db.rpc('touch_ours_presence').then<void>((_){}));
  }else if(state==AppLifecycleState.resumed){
   _startPresence();
  }
 }
 @override void dispose(){WidgetsBinding.instance.removeObserver(this);if(unreadChannel!=null)db.removeChannel(unreadChannel!);if(presenceChannel!=null)db.removeChannel(presenceChannel!);super.dispose();}
 String get _partnerLabel=>partnerAlias?.trim().isNotEmpty==true?partnerAlias!.trim():(partnerName??'zoi');
 Future<void> _editPartnerAlias() async{
  if(partnerId==null)return;
  final controller=TextEditingController(text:partnerAlias??'');
  final value=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:_p,title:Text(_t(context,'تخصيص اسم الطرف الآخر','Set a nickname')),content:TextField(controller:controller,maxLength:24,autofocus:true,decoration:InputDecoration(hintText:_t(context,'اسم يظهر لك فقط','Only visible to you'))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(_t(context,'إلغاء','Cancel'))),TextButton(onPressed:()=>Navigator.pop(ctx,controller.text.trim()),child:Text(_t(context,'حفظ','Save')))]));
  controller.dispose();if(value==null)return;
  final prefs=await SharedPreferences.getInstance();final key='ours_partner_alias_${db.auth.currentUser!.id}_$partnerId';
  if(value.isEmpty)await prefs.remove(key);else await prefs.setString(key,value);
  if(mounted)setState(()=>partnerAlias=value.isEmpty?null:value);
 }
 void _openChat(){
  if(conversationId!=null&&partnerId!=null){
   setState(()=>unreadMessages=0);
   Navigator.push(context,MaterialPageRoute(builder:(_)=>OursDirectChatPage(conversationId:conversationId!,partnerId:partnerId!,partnerName:_partnerLabel,spaceId:spaceId))).then((_)=>_refreshUnread());
  }else if(spaceId!=null){widget.onChatTap(spaceId!);}
 }
 @override Widget build(BuildContext context){
  final labels=[_t(context,'مساحتنا','Space'),_t(context,'مرسمنا','Studio'),_t(context,'المشاهدة','Watch'),_t(context,'موسيقانا','Music'),_t(context,'التقرير','Report')];
  final icons=[Icons.forum_outlined,Icons.brush_outlined,Icons.live_tv_outlined,Icons.music_note_outlined,Icons.insights_outlined];
  return Scaffold(appBar:AppBar(title:const Text('OURS',style:TextStyle(color:_g,letterSpacing:5)),leadingWidth:56,leading:Center(child:Container(width:36,height:36,margin:const EdgeInsetsDirectional.only(start:9),decoration:BoxDecoration(color:_l.withValues(alpha:.24),borderRadius:BorderRadius.circular(14),border:Border.all(color:_l.withValues(alpha:.55)),boxShadow:[BoxShadow(color:_l.withValues(alpha:.12),blurRadius:10,offset:const Offset(0,3))]),child:IconButton(constraints:const BoxConstraints.tightFor(width:36,height:36),tooltip:_t(context,'الإعدادات','Settings'),padding:EdgeInsets.zero,onPressed:widget.onProfileTap,icon:const Icon(Icons.settings_rounded,color:_g,size:17)))),actions:[if(spaceId!=null) Container(width:36,height:36,margin:const EdgeInsetsDirectional.only(end:9),decoration:BoxDecoration(color:_l.withValues(alpha:.24),borderRadius:BorderRadius.circular(14),border:Border.all(color:_l.withValues(alpha:.55)),boxShadow:[BoxShadow(color:_l.withValues(alpha:.12),blurRadius:10,offset:const Offset(0,3))]),child:OursNotificationBell(spaceId:spaceId,onOpenMessage:_openChat,iconColor:_g))]),
   body:loading?const Center(child:CircularProgressIndicator(color:_g)):error!=null?Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Text(_t(context,'تعذر تجهيز مساحتنا','Could not load space')),Text(error!,style:const TextStyle(color:_l)),TextButton(onPressed:()=>setState(() { loading=true; error=null; _load(); }),child:Text(_t(context,'إعادة المحاولة','Retry')))])):
   IndexedStack(index:tab,children:[
    _SpaceView(partnerName:_partnerLabel,username:partnerName??'zoi',avatarUrl:partnerAvatarUrl,unreadMessages:unreadMessages,onChat:_openChat,onPartnerProfile:partnerId==null?null:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>OursProfilePage(userId:partnerId!))),onEditAlias:_editPartnerAlias,onSelf:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const OursSelfChatPage())),onAi:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>OursAiPage(spaceId:spaceId!)))),
    OursStudioHomePage(spaceId:spaceId!),
    _WatchView(spaceId:spaceId!,active:tab==2),
    const OursMusicPage(),
    const _ReportView(),
   ]),
   bottomNavigationBar:Column(mainAxisSize:MainAxisSize.min,children:[OursMusicMiniBar(onOpen:()=>setState(()=>tab=3)),NavigationBar(backgroundColor:_p,selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),destinations:List.generate(5,(i)=>NavigationDestination(icon:Icon(icons[i]),label:labels[i])))]));
 }
}
class _SpaceView extends StatelessWidget{
 final String partnerName,username;final String? avatarUrl;final int unreadMessages;
 final VoidCallback onChat,onSelf,onAi,onEditAlias;
 final VoidCallback? onPartnerProfile;
 const _SpaceView({required this.partnerName,required this.username,this.avatarUrl,this.unreadMessages=0,required this.onChat,required this.onSelf,required this.onAi,required this.onEditAlias,this.onPartnerProfile});
 @override Widget build(BuildContext c)=>ListView(padding:const EdgeInsets.fromLTRB(18,18,18,26),children:[
  InkWell(onTap:onPartnerProfile,borderRadius:BorderRadius.circular(25),child:Container(
   padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFF3A2C50),Color(0xFF171725),Color(0xFF18343A)]),borderRadius:BorderRadius.circular(25),border:Border.all(color:_g.withValues(alpha:.35)),boxShadow:[BoxShadow(color:_g.withValues(alpha:.08),blurRadius:24)]),
   child:Row(children:[
    Container(width:66,height:66,decoration:BoxDecoration(shape:BoxShape.circle,gradient:LinearGradient(colors:[_g.withValues(alpha:.35),_l.withValues(alpha:.2)]),border:Border.all(color:_g,width:1.4)),child:avatarUrl==null?const Icon(Icons.person_rounded,color:Colors.white,size:34):ClipOval(child:Image.network(avatarUrl!,fit:BoxFit.cover,width:66,height:66,errorBuilder:(_,__,___)=>const Icon(Icons.person_rounded,color:Colors.white,size:34)))),
    const SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text(partnerName,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:19),maxLines:1,overflow:TextOverflow.ellipsis),
     const SizedBox(height:3),Text('@$username',style:const TextStyle(color:_l,fontSize:12)),
     const SizedBox(height:8),Text(_t(c,'مساحتكما الخاصة','Your private space'),style:const TextStyle(color:_g,fontSize:11,letterSpacing:.3))
    ])),
    Column(children:[IconButton(tooltip:_t(c,'تخصيص الاسم عندك فقط','Set your private nickname'),onPressed:onEditAlias,icon:const Icon(Icons.edit_rounded,color:_g)),Stack(clipBehavior:Clip.none,children:[IconButton(tooltip:_t(c,'فتح المحادثة','Open chat'),onPressed:onChat,icon:const Icon(Icons.chat_bubble_outline_rounded,color:_l)),if(unreadMessages>0)Positioned(top:0,right:0,child:Container(constraints:const BoxConstraints(minWidth:18,minHeight:18),padding:const EdgeInsets.symmetric(horizontal:5,vertical:2),decoration:BoxDecoration(color:const Color(0xFFE65C70),borderRadius:BorderRadius.circular(12),border:Border.all(color:_navy,width:1.5)),child:Text(unreadMessages>99?'99+':unreadMessages.toString(),style:const TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.w900))))])])
   ])
  )),
  const SizedBox(height:24),Text(_t(c,'مساحاتك','YOUR SPACES'),style:const TextStyle(color:_g,fontSize:12,fontWeight:FontWeight.w800,letterSpacing:1.5)),
  const SizedBox(height:10),
  _conversationTile(c,icon:Icons.bookmark_outline_rounded,title:_t(c,'مراسلة نفسي','Saved messages'),subtitle:_t(c,'ملاحظاتك ورسائلك المحفوظة — خاصة بك','Your private notes and saved messages'),accent:const Color(0xFFE6C28B),onTap:onSelf),
  _conversationTile(c,icon:Icons.auto_awesome_rounded,title:'OURS AI',subtitle:_t(c,'مساعدك الذكي داخل عالمك','Your AI companion inside OURS'),accent:const Color(0xFFC3A5F3),onTap:onAi),
 ]);
}
Widget _conversationTile(BuildContext c,{required IconData icon,required String title,required String subtitle,required Color accent,required VoidCallback onTap,VoidCallback? onAvatarTap})=>Container(
 margin:const EdgeInsets.only(bottom:10),
 decoration:BoxDecoration(color:_p.withValues(alpha:.82),borderRadius:BorderRadius.circular(19),border:Border.all(color:accent.withValues(alpha:.18))),
 child:ListTile(
  contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:7),
  leading:InkWell(onTap:onAvatarTap,borderRadius:BorderRadius.circular(30),child:CircleAvatar(backgroundColor:accent.withValues(alpha:.14),child:Icon(icon,color:accent))),
  title:Text(title,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700,fontSize:14)),
  subtitle:Text(subtitle,style:const TextStyle(color:_l,fontSize:11,height:1.4)),
  trailing:const Icon(Icons.chevron_right_rounded,color:_l),
  onTap:onTap,
 ),
);

class _StudioView extends StatefulWidget{final String spaceId;const _StudioView({required this.spaceId});@override State<_StudioView> createState()=>_StudioState();}
class _StudioState extends State<_StudioView> {
  final db = Supabase.instance.client;
  String scope = 'personal';
  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  bool studioOpened = false;
  String canvasPreset = 'midnight';
  String toolMode = 'pen';
  Offset? gestureStart;
  Color color = _l;
  double strokeWidth = 4;
  bool erasing = false;
  bool marker = false;
  bool showGrid = true;
  double opacity = 1.0;
  Color canvasBackground = const Color(0xFF171522);
  List<Offset> points = [];
  final List<Map<String, dynamic>> redoStack = [];
  final TransformationController zoomController = TransformationController();
  Size canvasSize = Size.zero;
  RealtimeChannel? channel;
  Timer? _studioOutboxTimer;
  bool _syncingStudioOutbox = false;

  String get _studioCacheKey => 'ours_studio_cache_${db.auth.currentUser!.id}_${widget.spaceId}_$scope';
  String get _studioOutboxKey => 'ours_studio_outbox_${db.auth.currentUser!.id}_${widget.spaceId}';

  @override
  void initState() {
    super.initState();
    _load();
    _studioOutboxTimer = Timer.periodic(const Duration(seconds: 15), (_) => _syncStudioOutbox());
    channel = db
        .channel('ours-studio-live-${widget.spaceId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'ours_canvas_strokes',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'space_id',
            value: widget.spaceId,
          ),
          callback: (_) => _load(),
        )
      ..subscribe();
  }

  Future<List<Map<String, dynamic>>> _readStudioOutbox() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_studioOutboxKey);
      if (raw == null) return [];
      return (jsonDecode(raw) as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeStudioOutbox(List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    if (items.isEmpty) {
      await prefs.remove(_studioOutboxKey);
    } else {
      await prefs.setString(_studioOutboxKey, jsonEncode(items));
    }
  }

  Future<void> _persistStudioCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_studioCacheKey, jsonEncode(rows));
    } catch (_) {}
  }

  String _newStudioId() {
    final random = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((value) => value.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<void> _queueStudioOperation(Map<String, dynamic> operation) async {
    final queue = await _readStudioOutbox();
    queue.add(operation);
    await _writeStudioOutbox(queue);
    await _persistStudioCache();
  }

  Future<void> _syncStudioOutbox() async {
    if (_syncingStudioOutbox || !mounted || !OursOfflineService.hasNetworkInterface.value) return;
    _syncingStudioOutbox = true;
    try {
      final queue = await _readStudioOutbox();
      if (queue.isEmpty) return;
      final remaining = <Map<String, dynamic>>[];
      for (var index = 0; index < queue.length; index++) {
        final operation = queue[index];
        try {
          if (operation['op'] == 'delete') {
            await db.from('ours_canvas_strokes').delete().eq('id', operation['id']);
          } else {
            final row = Map<String, dynamic>.from(operation['row'] as Map)
              ..remove('local_pending');
            await db.from('ours_canvas_strokes').upsert(row, onConflict: 'id', ignoreDuplicates: true);
            final rowIndex = rows.indexWhere((item) => item['id'].toString() == row['id'].toString());
            if (rowIndex >= 0) rows[rowIndex] = row;
          }
        } catch (_) {
          remaining.addAll(queue.skip(index));
          break;
        }
      }
      await _writeStudioOutbox(remaining);
      await _persistStudioCache();
      if (mounted) setState(() {});
    } finally {
      _syncingStudioOutbox = false;
    }
  }

  Future<void> _load() async {
    List<Map<String, dynamic>> cached = [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_studioCacheKey);
      if (raw != null) {
        try {
          cached = (jsonDecode(raw) as List)
              .map((item) => Map<String, dynamic>.from(item as Map))
              .toList();
        } catch (_) {}
      }
      final queue = (await _readStudioOutbox()).where((operation) =>
          (operation['op'] == 'delete' ? operation['scope'] : (operation['row'] as Map)['scope'])?.toString() == scope).toList();
      if (!OursOfflineService.hasNetworkInterface.value) {
        final local = <String, Map<String, dynamic>>{
          for (final row in cached) row['id'].toString(): row,
        };
        for (final operation in queue) {
          final id = operation['op'] == 'delete'
              ? operation['id'].toString()
              : (operation['row'] as Map)['id'].toString();
          if (operation['op'] == 'delete') {
            local.remove(id);
          } else {
            local[id] = Map<String, dynamic>.from(operation['row'] as Map);
          }
        }
        if (mounted) {
          setState(() {
            rows = local.values.toList()
              ..sort((a, b) => (a['created_at'] ?? '').toString().compareTo((b['created_at'] ?? '').toString()));
            loading = false;
          });
        }
        return;
      }
      var query = db.from('ours_canvas_strokes').select().eq('space_id', widget.spaceId);
      query = scope == 'personal'
          ? query.eq('owner_id', db.auth.currentUser!.id)
          : query.eq('scope', 'shared');
      final result = await query.order('created_at').timeout(const Duration(seconds: 8));
      final merged = <String, Map<String, dynamic>>{
        for (final row in result) row['id'].toString(): Map<String, dynamic>.from(row),
      };
      for (final operation in queue) {
        final id = operation['op'] == 'delete'
            ? operation['id'].toString()
            : (operation['row'] as Map)['id'].toString();
        if (operation['op'] == 'delete') {
          merged.remove(id);
        } else {
          merged[id] = Map<String, dynamic>.from(operation['row'] as Map);
        }
      }
      if (mounted) {
        setState(() {
          rows = merged.values.toList()
            ..sort((a, b) => (a['created_at'] ?? '').toString().compareTo((b['created_at'] ?? '').toString()));
          loading = false;
        });
      }
      await _persistStudioCache();
      await _syncStudioOutbox();
    } catch (error) {
      final queue = await _readStudioOutbox();
      final local = <String, Map<String, dynamic>>{
        for (final row in cached) row['id'].toString(): row,
      };
      for (final operation in queue) {
        final id = operation['op'] == 'delete'
            ? operation['id'].toString()
            : (operation['row'] as Map)['id'].toString();
        if (operation['op'] == 'delete') {
          local.remove(id);
        } else {
          local[id] = Map<String, dynamic>.from(operation['row'] as Map);
        }
      }
      if (mounted) {
        setState(() {
          rows = local.values.toList();
          loading = false;
        });
      }
    }
  }

  Offset _normalized(Offset point) {
    if (canvasSize.width <= 0 || canvasSize.height <= 0) return point;
    return Offset(
      (point.dx / canvasSize.width).clamp(0.0, 1.0).toDouble(),
      (point.dy / canvasSize.height).clamp(0.0, 1.0).toDouble(),
    );
  }

  List<Offset> _shapePoints(Offset start,Offset end){
    if(toolMode=='line'){
      return List.generate(28,(i){final t=i/27;return Offset(start.dx+(end.dx-start.dx)*t,start.dy+(end.dy-start.dy)*t);});
    }
    final left=math.min(start.dx,end.dx),right=math.max(start.dx,end.dx);
    final top=math.min(start.dy,end.dy),bottom=math.max(start.dy,end.dy);
    if(toolMode=='circle'){
      final center=Offset((left+right)/2,(top+bottom)/2),rx=(right-left)/2,ry=(bottom-top)/2;
      return List.generate(72,(i){final a=2*math.pi*i/71;return Offset(center.dx+rx*math.cos(a),center.dy+ry*math.sin(a));});
    }
    final corners=[Offset(left,top),Offset(right,top),Offset(right,bottom),Offset(left,bottom),Offset(left,top)];
    final result=<Offset>[];
    for(var edge=0;edge<4;edge++){
      final a=corners[edge],b=corners[edge+1];
      for(var i=0;i<14;i++){final t=i/14;result.add(Offset(a.dx+(b.dx-a.dx)*t,a.dy+(b.dy-a.dy)*t));}
    }
    result.add(corners.last);
    return result;
  }

  Future<void> _save() async {
    if (points.isEmpty) {
      setState(() => points = []);
      return;
    }
    final row = <String, dynamic>{
      'id': _newStudioId(),
      'space_id': widget.spaceId,
      'owner_id': db.auth.currentUser!.id,
      'scope': scope,
      'points': points.map((point) => {'x': point.dx, 'y': point.dy}).toList(),
      'color': erasing ? canvasBackground.toARGB32() : color.withValues(alpha: marker ? opacity * 0.42 : opacity).toARGB32(),
      'stroke_width': erasing ? 28 : marker ? strokeWidth * 2.2 : strokeWidth,
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'local_pending': true,
    };
    try {
      if (!OursOfflineService.hasNetworkInterface.value) {
        await _queueStudioOperation({'op': 'upsert', 'row': row});
        if (mounted) setState(() { rows.add(row); points = []; redoStack.clear(); });
        _message(_t(context, 'حُفظ الرسم على الجهاز وسيُزامن عند عودة الاتصال', 'Drawing saved on this device and will sync when connection returns'));
        return;
      }
      final payload = Map<String, dynamic>.from(row)..remove('local_pending');
      await db.from('ours_canvas_strokes').upsert(payload, onConflict: 'id', ignoreDuplicates: true)
          .timeout(const Duration(seconds: 8));
      if (mounted) setState(() { rows.add(payload); points = []; redoStack.clear(); });
      await _persistStudioCache();
    } catch (_) {
      await _queueStudioOperation({'op': 'upsert', 'row': row});
      if (mounted) setState(() { rows.add(row); points = []; redoStack.clear(); });
      _message(_t(context, 'حُفظ الرسم محليًا وسيُزامن عند عودة الاتصال', 'Drawing saved locally and will sync when connection returns'));
    }
  }

  Future<void> _undoLastStroke() async {
    try {
      if (!OursOfflineService.hasNetworkInterface.value) {
        final own = rows.where((row) => row['owner_id'].toString() == db.auth.currentUser!.id &&
            row['scope'].toString() == scope).toList()
          ..sort((a, b) => (b['created_at'] ?? '').toString().compareTo((a['created_at'] ?? '').toString()));
        if (own.isEmpty) return;
        final last = Map<String, dynamic>.from(own.first);
        await _queueStudioOperation({'op': 'delete', 'id': last['id'], 'scope': scope});
        if (mounted) setState(() { rows.removeWhere((row) => row['id'].toString() == last['id'].toString()); redoStack.add(last); });
        await _persistStudioCache();
        return;
      }
      var query = db.from('ours_canvas_strokes').select().eq('space_id', widget.spaceId).eq('scope', scope);
      query = query.eq('owner_id', db.auth.currentUser!.id);
      final last = await query.order('created_at', ascending: false).limit(1).maybeSingle();
      if (last == null) return;
      await db.from('ours_canvas_strokes').delete().eq('id', last['id']);
      if (mounted) setState(() => redoStack.add(Map<String, dynamic>.from(last)));
      await _load();
    } catch (error) {
      _message(error.toString());
    }
  }

  Future<void> _redoLastStroke() async {
    if (redoStack.isEmpty) return;
    final stroke = redoStack.removeLast();
    try {
      final row = <String, dynamic>{
        'id': _newStudioId(),
        'space_id': widget.spaceId,
        'owner_id': db.auth.currentUser!.id,
        'scope': scope,
        'points': stroke['points'],
        'color': stroke['color'],
        'stroke_width': stroke['stroke_width'],
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'local_pending': true,
      };
      if (!OursOfflineService.hasNetworkInterface.value) {
        await _queueStudioOperation({'op': 'upsert', 'row': row});
        if (mounted) setState(() => rows.add(row));
      } else {
        final payload = Map<String, dynamic>.from(row)..remove('local_pending');
        await db.from('ours_canvas_strokes').upsert(payload, onConflict: 'id', ignoreDuplicates: true);
        if (mounted) setState(() => rows.add(payload));
      }
      await _persistStudioCache();
    } catch (error) {
      if (mounted) setState(() => redoStack.add(stroke));
      _message(error.toString());
    }
  }

  void _resetZoom() {
    zoomController.value = Matrix4.identity();
  }

  Future<void> _clearBoard() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _p,
        title: Text(_t(context, 'مسح اللوحة؟', 'Clear canvas?')),
        content: Text(_t(
          context,
          scope == 'personal' ? 'سيتم حذف رسومات مرسمك الشخصي.' : 'سيتم حذف رسوماتك أنت فقط من اللوحة المشتركة، وستبقى رسومات الطرف الآخر.',
          scope == 'personal' ? 'This removes the drawings in your personal studio.' : 'This removes only your drawings from the shared canvas. The other person’s drawings stay.',
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(_t(context, 'إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(_t(context, 'مسح', 'Clear'))),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      if (!OursOfflineService.hasNetworkInterface.value) {
        final own = rows.where((row) =>
            row['owner_id'].toString() == db.auth.currentUser!.id &&
            row['scope'].toString() == scope).toList();
        for (final row in own) {
          await _queueStudioOperation({'op': 'delete', 'id': row['id'], 'scope': scope});
        }
        if (mounted) setState(() {
          rows.removeWhere((row) =>
              row['owner_id'].toString() == db.auth.currentUser!.id &&
              row['scope'].toString() == scope);
          points = [];
          redoStack.clear();
        });
        await _persistStudioCache();
        return;
      }
      var query = db.from('ours_canvas_strokes').delete().eq('space_id', widget.spaceId).eq('scope', scope);
      query = query.eq('owner_id', db.auth.currentUser!.id);
      await query;
      if (mounted) setState(() { points = []; redoStack.clear(); });
      await _load();
    } catch (error) {
      _message(error.toString());
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  @override
  void dispose() {
    _studioOutboxTimer?.cancel();
    zoomController.dispose();
    if (channel != null) db.removeChannel(channel!);
    super.dispose();
  }

  Widget _studioLobby(BuildContext context) {
    final presets = <(String, String, Color, bool, IconData)>[
      ('midnight', 'ليل بنفسجي', const Color(0xFF171522), true, Icons.nights_stay_rounded),
      ('paper', 'ورق عاجي', const Color(0xFFF2EBDD), true, Icons.article_outlined),
      ('grid', 'شبكة هندسية', const Color(0xFF202838), true, Icons.grid_4x4_rounded),
      ('canvas', 'لوحة نقية', const Color(0xFFFAFAF7), false, Icons.crop_square_rounded),
    ];
    Widget section(String title, String subtitle, Widget child) => Container(
      margin: const EdgeInsets.only(top: 18),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _p.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: _l.withValues(alpha: .14)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: _l, fontSize: 10, height: 1.4)),
        const SizedBox(height: 13),
        child,
      ]),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(21),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topRight, end: Alignment.bottomLeft,
              colors: [Color(0xFF654A87), Color(0xFF29213D), Color(0xFF142F3B)],
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: _gold.withValues(alpha: .34)),
            boxShadow: [BoxShadow(color: _gold.withValues(alpha: .08), blurRadius: 24, spreadRadius: 1)],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 48, height: 48,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.palette_rounded, color: _gold, size: 27)),
              const Spacer(),
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: .18), borderRadius: BorderRadius.circular(20)),
                child: Text(_t(context, 'مساحة إبداعية', 'CREATIVE SPACE'),
                  style: const TextStyle(color: _gold, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1))),
            ]),
            const SizedBox(height: 17),
            Text(_t(context, 'مرسمنا', 'OURS STUDIO'),
              style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w900, letterSpacing: .4)),
            const SizedBox(height: 6),
            Text(_t(context,
              'مساحتك للإبداع بحرية؛ أنشئ لوحاتك الخاصة أو شارك الطرف الآخر لوحة تتطور مع كل لمسة.',
              'A creative space for your ideas. Make personal artwork or share a canvas that grows with every stroke.'),
              style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.65)),
            const SizedBox(height: 17),
            Row(children: [
              Expanded(child: _studioMetric(Icons.layers_outlined, rows.length.toString(), _t(context, 'أعمال محفوظة', 'Saved strokes'))),
              const SizedBox(width: 9),
              Expanded(child: _studioMetric(Icons.people_alt_outlined, '2', _t(context, 'مساحة مشتركة', 'Collaborators'))),
            ]),
          ]),
        ),
        section(
          _t(context, 'ابدأ من المساحة المناسبة', 'Choose your creative space'),
          _t(context, 'يمكنك الانتقال بين أعمالك الخاصة واللوحة المشتركة في أي وقت.', 'Switch between your private work and the shared canvas whenever you like.'),
          Column(children: [
            _studioWorkspaceCard(
              icon: Icons.person_rounded,
              title: _t(context, 'مرسمي الخاص', 'My private studio'),
              detail: _t(context, 'مساحة هادئة لأفكارك ورسوماتك الشخصية', 'A quiet space for your own ideas and artwork'),
              tag: _t(context, 'خاص بك', 'PRIVATE'),
              selected: scope == 'personal',
              onTap: () => setState(() => scope = 'personal'),
            ),
            const SizedBox(height: 9),
            _studioWorkspaceCard(
              icon: Icons.diversity_3_rounded,
              title: _t(context, 'مرسمنا المشترك', 'Our shared studio'),
              detail: _t(context, 'ارسموا معًا وشاهدوا التغييرات مباشرة', 'Create together and see changes live'),
              tag: _t(context, 'مباشر', 'LIVE'),
              selected: scope == 'shared',
              onTap: () => setState(() => scope = 'shared'),
            ),
          ]),
        ),
        section(
          _t(context, 'اختر أجواء لوحتك', 'Set the canvas mood'),
          _t(context, 'يمكن تغيير الخلفية أثناء الرسم أيضًا.', 'You can change the canvas background while drawing.'),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: presets.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, mainAxisSpacing: 9, crossAxisSpacing: 9, childAspectRatio: 1.65,
            ),
            itemBuilder: (context, index) {
              final preset = presets[index];
              final selected = canvasPreset == preset.$1;
              final dark = preset.$1 != 'paper' && preset.$1 != 'canvas';
              return InkWell(
                onTap: () => setState(() {
                  canvasPreset = preset.$1;
                  canvasBackground = preset.$3;
                  showGrid = preset.$4;
                }),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  decoration: BoxDecoration(
                    color: preset.$3, borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: selected ? _gold : _l.withValues(alpha: .22), width: selected ? 2 : 1),
                  ),
                  child: Stack(children: [
                    if (preset.$4) Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.circular(15), child: CustomPaint(painter: _StudioPreviewGrid()))),
                    PositionedDirectional(start: 11, bottom: 10, child: Row(children: [
                      Icon(preset.$5, size: 15, color: dark ? Colors.white70 : _p),
                      const SizedBox(width: 6),
                      Text(preset.$2, style: TextStyle(color: dark ? Colors.white : _p, fontWeight: FontWeight.w800, fontSize: 11)),
                    ])),
                    if (selected) const PositionedDirectional(end: 8, top: 8, child: Icon(Icons.check_circle_rounded, color: _gold, size: 19)),
                  ]),
                ),
              );
            },
          ),
        ),
        section(
          _t(context, 'أدواتك الإبداعية', 'Your creative toolkit'),
          _t(context, 'كل ما تحتاجه لصناعة لوحة متكاملة.', 'Everything you need to shape your canvas.'),
          Wrap(spacing: 8, runSpacing: 9, children: [
            _StudioFeature(Icons.gesture_rounded, _t(context, 'رسم حر', 'Freehand')),
            _StudioFeature(Icons.shape_line_rounded, _t(context, 'أشكال وخطوط', 'Shapes & lines')),
            _StudioFeature(Icons.brush_rounded, _t(context, 'قلم وتظليل', 'Brush & marker')),
            _StudioFeature(Icons.color_lens_outlined, _t(context, 'ألوان متعددة', 'Color palette')),
            _StudioFeature(Icons.opacity_rounded, _t(context, 'الشفافية والسُمك', 'Opacity & size')),
            _StudioFeature(Icons.undo_rounded, _t(context, 'تراجع وإعادة', 'Undo & redo')),
            _StudioFeature(Icons.zoom_in_rounded, _t(context, 'تكبير اللوحة', 'Canvas zoom')),
            _StudioFeature(Icons.sync_rounded, _t(context, 'مزامنة مباشرة', 'Live sync')),
          ]),
        ),
        const SizedBox(height: 18),
        SizedBox(height: 54, child: FilledButton.icon(
          onPressed: () { setState(() => studioOpened = true); _load(); },
          icon: const Icon(Icons.draw_rounded),
          label: Text(_t(context, 'افتح المرسم وابدأ الإبداع', 'Open studio and start creating')),
          style: FilledButton.styleFrom(backgroundColor: _gold, foregroundColor: _navy, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17))),
        )),
        const SizedBox(height: 9),
        OutlinedButton.icon(
          onPressed: () { setState(() => studioOpened = true); _load(); },
          icon: const Icon(Icons.folder_open_rounded),
          label: Text(_t(context, 'متابعة أعمالي المحفوظة', 'Continue my saved work')),
        ),
      ],
    );
  }

  Widget _studioMetric(IconData icon, String value, String label) => Container(
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .07), borderRadius: BorderRadius.circular(14)),
    child: Row(children: [
      Icon(icon, color: _gold, size: 17), const SizedBox(width: 8),
      Text(value, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
      const SizedBox(width: 6),
      Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _lavender, fontSize: 9))),
    ]),
  );

  Widget _studioWorkspaceCard({required IconData icon, required String title, required String detail, required String tag, required bool selected, required VoidCallback onTap}) => InkWell(
    onTap: onTap, borderRadius: BorderRadius.circular(17),
    child: Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: selected ? _gold.withValues(alpha: .10) : _navy.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: selected ? _gold.withValues(alpha: .65) : _lavender.withValues(alpha: .13)),
      ),
      child: Row(children: [
        Container(width: 43, height: 43, decoration: BoxDecoration(color: _gold.withValues(alpha: .12), borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: _gold, size: 22)),
        const SizedBox(width: 11),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(detail, style: const TextStyle(color: _lavender, fontSize: 10, height: 1.35)),
        ])),
        const SizedBox(width: 7),
        Column(children: [
          Text(tag, style: const TextStyle(color: _gold, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: .7)),
          const SizedBox(height: 5),
          Icon(selected ? Icons.check_circle_rounded : Icons.circle_outlined, color: selected ? _gold : _lavender, size: 18),
        ]),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!studioOpened) return _studioLobby(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: 'personal',
                label: Text(_t(context, 'مرسمي', 'My studio')),
              ),
              ButtonSegment(
                value: 'shared',
                label: Text(_t(context, 'مرسمنا المشترك', 'Shared studio')),
              ),
            ],
            selected: {scope},
            onSelectionChanged: (values) {
              setState(() {
                scope = values.first;
                loading = true;
                points = [];
                redoStack.clear();
              });
              _load();
            },
          ),
        ),
        Padding(padding:const EdgeInsets.fromLTRB(12,4,12,0),child:Wrap(spacing:8,children:[
          ChoiceChip(label:Text(_t(context,'قلم','Pen')),selected:toolMode=='pen',onSelected:(_){setState((){toolMode='pen';erasing=false;marker=false;});}),
          ChoiceChip(label:Text(_t(context,'تظليل','Marker')),selected:toolMode=='marker',onSelected:(_){setState((){toolMode='marker';erasing=false;marker=true;});}),
          ChoiceChip(label:Text(_t(context,'ممحاة','Eraser')),selected:toolMode=='eraser',onSelected:(_){setState((){toolMode='eraser';erasing=true;marker=false;});}),
          ChoiceChip(label:Text(_t(context,'خط مستقيم','Line')),selected:toolMode=='line',onSelected:(_){setState((){toolMode='line';erasing=false;marker=false;});}),
          ChoiceChip(label:Text(_t(context,'مستطيل','Rectangle')),selected:toolMode=='rectangle',onSelected:(_){setState((){toolMode='rectangle';erasing=false;marker=false;});}),
          ChoiceChip(label:Text(_t(context,'دائرة','Circle')),selected:toolMode=='circle',onSelected:(_){setState((){toolMode='circle';erasing=false;marker=false;});}),
        ])),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final selectedColor in [_l, _g, Colors.white, const Color(0xFFFF6B6B), const Color(0xFFFF9F43), const Color(0xFFFFD166), const Color(0xFF9BE564), const Color(0xFF36D6A8), const Color(0xFF45C4E8), const Color(0xFF5B8DEF), const Color(0xFF9B7BFF), const Color(0xFFE879F9), const Color(0xFFFF8FC7), const Color(0xFFB7C5D3), const Color(0xFF8D6E63), const Color(0xFF222222)])
                IconButton(
                  tooltip: selectedColor.toString(),
                  onPressed: () => setState(() { color = selectedColor; erasing = false; marker = false; toolMode = 'pen'; }),
                  icon: Icon(Icons.circle, color: selectedColor, size: color == selectedColor && !erasing ? 27 : 22),
                ),
              IconButton(
                tooltip: _t(context, 'الممحاة', 'Eraser'),
                onPressed: () => setState(() => erasing = !erasing),
                color: erasing ? _g : _l,
                icon: const Icon(Icons.auto_fix_high_rounded),
              ),
              IconButton(
                tooltip: _t(context, 'قلم تظليل', 'Marker brush'),
                onPressed: () => setState(() { marker = !marker; erasing = false; }),
                color: marker ? _g : _l,
                icon: const Icon(Icons.brush_rounded),
              ),
              IconButton(
                tooltip: _t(context, 'إظهار شبكة اللوحة', 'Toggle canvas grid'),
                onPressed: () => setState(() => showGrid = !showGrid),
                color: showGrid ? _g : _l,
                icon: const Icon(Icons.grid_4x4_rounded),
              ),
              IconButton(
                tooltip: _t(context, 'تراجع عن آخر خط', 'Undo last stroke'),
                onPressed: rows.isEmpty ? null : _undoLastStroke,
                icon: const Icon(Icons.undo_rounded, color: _l),
              ),
              IconButton(
                tooltip: _t(context, 'إعادة الخط', 'Redo stroke'),
                onPressed: redoStack.isEmpty ? null : _redoLastStroke,
                icon: const Icon(Icons.redo_rounded, color: _l),
              ),
              IconButton(
                tooltip: _t(context, 'إعادة ضبط التكبير', 'Reset zoom'),
                onPressed: _resetZoom,
                icon: const Icon(Icons.zoom_out_map_rounded, color: _l),
              ),
              IconButton(
                tooltip: _t(context, 'مسح اللوحة', 'Clear canvas'),
                onPressed: rows.isEmpty ? null : _clearBoard,
                icon: const Icon(Icons.delete_sweep_outlined, color: Colors.redAccent),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Text(_t(context, 'سُمك القلم', 'Brush size'),
                  style: const TextStyle(color: _l, fontSize: 12)),
              Expanded(
                child: Slider(
                  min: 1,
                  max: 32,
                  divisions: 31,
                  value: strokeWidth,
                  onChanged: (value) => setState(() => strokeWidth = value),
                ),
              ),
              Text(strokeWidth.toStringAsFixed(0),
                  style: const TextStyle(color: _g, fontSize: 12)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            Text(_t(context, 'شفافية', 'Opacity'), style: const TextStyle(color: _l, fontSize: 12)),
            Expanded(child: Slider(min: 0.1, max: 1, divisions: 9, value: opacity, onChanged: (value) => setState(() => opacity = value))),
            Text('${(opacity * 100).round()}%', style: const TextStyle(color: _g, fontSize: 11)),
          ]),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: LayoutBuilder(
              builder: (context, constraints) {
                canvasSize = Size(constraints.maxWidth, constraints.maxHeight);
                return Container(
                  decoration: BoxDecoration(
                    color: canvasBackground,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : InteractiveViewer(
                          transformationController: zoomController,
                          minScale: 0.8,
                          maxScale: 3.5,
                          panEnabled: false,
                          scaleEnabled: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanStart: (details) {
                              final p=_normalized(details.localPosition);
                              setState((){gestureStart=p;points=[p];});
                            },
                            onPanUpdate: (details) {
                              final p=_normalized(details.localPosition);
                              setState((){
                                if(['line','rectangle','circle'].contains(toolMode)&&gestureStart!=null){points=_shapePoints(gestureStart!,p);}
                                else{points.add(p);}
                              });
                            },
                            onPanEnd: (_) {gestureStart=null;_save();},
                            child: CustomPaint(
                              painter: _CanvasPainter(rows, points, erasing ? canvasBackground : color.withValues(alpha: marker ? opacity * 0.42 : opacity), erasing ? 28 : marker ? strokeWidth * 2.2 : strokeWidth, showGrid),
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                );
              },
            ),
          ),
        ),
        TextButton.icon(onPressed:()=>setState(()=>studioOpened=false),icon:const Icon(Icons.dashboard_outlined,color:_gold),label:Text(_t(context,'العودة لاختيار المرسم','Back to studio selection'))),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            _t(
              context,
              'لكل حساب مرسمه الخاص، ويمكنكما الرسم على لوحة مشتركة. تُحفظ الإحداثيات بشكل متناسب لتظهر بصورة صحيحة على مختلف الشاشات.',
              'Each account has a private studio and both can draw on a shared canvas. Strokes use normalized coordinates across screen sizes.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(color: _l, fontSize: 11),
          ),
        ),
      ],
    );
  }
}

class _StudioChoice extends StatelessWidget{
 final IconData icon;final String title,subtitle;final bool selected;final VoidCallback onTap;
 const _StudioChoice({required this.icon,required this.title,required this.subtitle,required this.selected,required this.onTap});
 @override Widget build(BuildContext c)=>InkWell(onTap:onTap,borderRadius:BorderRadius.circular(14),child:Container(padding:const EdgeInsets.all(11),decoration:BoxDecoration(color:_p,borderRadius:BorderRadius.circular(14),border:Border.all(color:selected?_g:_l.withValues(alpha:.22),width:selected?1.6:1)),child:Row(children:[Icon(icon,color:selected?_g:_l,size:22),const SizedBox(width:9),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[Text(title,style:const TextStyle(color:Colors.white,fontSize:11,fontWeight:FontWeight.bold)),Text(subtitle,style:const TextStyle(color:_l,fontSize:9))])),if(selected)const Icon(Icons.check_circle,color:_g,size:17)])));
}
class _StudioFeature extends StatelessWidget{final IconData icon;final String title;const _StudioFeature(this.icon,this.title);@override Widget build(BuildContext c)=>Row(mainAxisSize:MainAxisSize.min,children:[Icon(icon,color:_g,size:16),const SizedBox(width:5),Text(title,style:const TextStyle(color:_l,fontSize:10))]);}
class _StudioPreviewGrid extends CustomPainter {
  @override
  void paint(Canvas canvas,Size size){
    final paint=Paint()..color=const Color(0xFFB9A2D5).withValues(alpha:.18)..strokeWidth=.7;
    for(double x=0;x<size.width;x+=18){canvas.drawLine(Offset(x,0),Offset(x,size.height),paint);}
    for(double y=0;y<size.height;y+=18){canvas.drawLine(Offset(0,y),Offset(size.width,y),paint);}
  }
  @override
  bool shouldRepaint(covariant _StudioPreviewGrid oldDelegate)=>false;
}

class _CanvasPainter extends CustomPainter {
  final List<Map<String, dynamic>> rows;
  final List<Offset> active;
  final Color activeColor;
  final double activeWidth;
  final bool showGrid;

  _CanvasPainter(this.rows, this.active, this.activeColor, this.activeWidth, this.showGrid);

  @override
  void paint(Canvas canvas, Size size) {
    if (showGrid) {
      final gridPaint = Paint()..color = _l.withValues(alpha: .075)..strokeWidth = .6;
      const step = 28.0;
      for (double x = step; x < size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      }
      for (double y = step; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      }
    }
    for (final row in rows) {
      final raw = row['points'];
      if (raw is! List) continue;
      final points = raw.whereType<Map>().map((point) {
        return Offset(
          (point['x'] as num).toDouble(),
          (point['y'] as num).toDouble(),
        );
      }).toList();
      final normalized = points.every(
        (point) => point.dx >= 0 && point.dx <= 1 && point.dy >= 0 && point.dy <= 1,
      );
      final displayPoints = normalized
          ? points.map((point) => Offset(point.dx * size.width, point.dy * size.height)).toList()
          : points;
      final strokeColor = Color(
        (row['color'] as num?)?.toInt() ?? _l.value,
      );
      final width = (row['stroke_width'] as num?)?.toDouble() ?? 4;
      _draw(canvas, displayPoints, strokeColor, width);
    }
    _draw(
      canvas,
      active.map((point) => Offset(point.dx * size.width, point.dy * size.height)).toList(),
      activeColor,
      activeWidth,
    );
  }

  void _draw(Canvas canvas, List<Offset> points, Color color, double width) {
    if (points.isEmpty) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    if (points.length == 1) {
      canvas.drawCircle(points.first, width / 2, paint..style = PaintingStyle.fill);
      return;
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length - 1; i++) {
      final midpoint = Offset((points[i].dx + points[i + 1].dx) / 2, (points[i].dy + points[i + 1].dy) / 2);
      path.quadraticBezierTo(points[i].dx, points[i].dy, midpoint.dx, midpoint.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CanvasPainter oldDelegate) =>
      oldDelegate.rows != rows || oldDelegate.active != active ||
      oldDelegate.activeColor != activeColor || oldDelegate.activeWidth != activeWidth ||
      oldDelegate.showGrid != showGrid;
}

class _WatchView extends StatefulWidget{final String spaceId;final bool active;const _WatchView({required this.spaceId,required this.active});@override State<_WatchView> createState()=>_WatchState();}
class _WatchState extends State<_WatchView> {
  final db = Supabase.instance.client;
  final title = TextEditingController();
  final url = TextEditingController();
  Map<String, dynamic>? session;
  bool busy = false;
  RealtimeChannel? channel;
  VideoPlayerController? player;
  WebViewController? webController;
  bool webViewMode = false;
  bool youtubeWebMode = false;
  bool animeEmbedMode = false;
  int _animeEmbedPositionMs = 0;
  Timer? syncTimer;
  String? loadedSource, playerError;
  bool playerLoading = false;
  bool fullscreenOpen = false;

  int get _positionMs => (session?['position_ms'] as num?)?.toInt() ?? 0;
  bool get _isPlaying => session?['is_playing'] == true;

  @override
  void didUpdateWidget(covariant _WatchView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active && session != null) {
      _ensurePlayer(session!);
    } else if (oldWidget.active && !widget.active) {
      if (webViewMode && webController != null) {
        if (youtubeWebMode) {
          webController!.runJavaScript("if(window.oursPlayerReady && window.oursPlayer) window.oursPlayer.pauseVideo();");
        } else {
          webController!.runJavaScript("document.querySelector('video')?.pause();");
        }
      } else if (player?.value.isPlaying == true) {
        player!.pause();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    OursIncomingWatchMedia.pending.addListener(_onIncomingSharedMedia);
    _onIncomingSharedMedia();
    _load();
    syncTimer = Timer.periodic(const Duration(seconds: 4), (_) => _syncPlaybackPosition());
    channel = db
        .channel('ours-watch-live-${widget.spaceId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'ours_watch_sessions',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'space_id',
            value: widget.spaceId,
          ),
          callback: (_) => _load(),
        )
      ..subscribe();
  }

  String get _watchCacheKey => 'ours_watch_session_cache_${widget.spaceId}';

  void _onIncomingSharedMedia() {
    final incoming = OursIncomingWatchMedia.pending.value;
    if (incoming == null || incoming.trim().isEmpty) return;
    OursIncomingWatchMedia.pending.value = null;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        OursIncomingWatchMedia.pending.value = incoming;
        return;
      }
      final match = RegExp(r'https?://[^\s]+').firstMatch(incoming.trim());
      final raw = match?.group(0) ?? incoming.trim();
      final uri = Uri.tryParse(raw);
      if (uri == null || !uri.hasAuthority || !['http', 'https'].contains(uri.scheme)) {
        _message(_t(context, 'الرابط المستلم غير صالح.', 'The shared link is not valid.'));
        return;
      }
      if (session != null) {
        _message(_t(context, 'أنهِ جلسة المشاهدة الحالية أولًا، ثم شارك الحلقة إلى OURS.', 'End the current watch session first, then share the episode to OURS.'));
        return;
      }
      final lastSegment = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
      final guessedTitle = lastSegment.isEmpty ? uri.host : Uri.decodeComponent(lastSegment).replaceAll(RegExp(r'[-_]+'), ' ');
      title.text = guessedTitle.length > 48 ? guessedTitle.substring(0, 48) : guessedTitle;
      url.text = uri.toString();
      await _createSession(uri.toString());
    });
  }

  Future<void> _load() async {
    var restored = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_watchCacheKey);
      if (raw != null) {
        final cached = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        if (mounted) setState(() => session = cached);
        restored = true;
      }
    } catch (_) {}

    if (!OursOfflineService.hasNetworkInterface.value) {
      if (restored && mounted) {
        setState(() {
          playerError = _t(context, 'تفاصيل جلسة المشاهدة محفوظة، لكن تشغيل المصدر يحتاج اتصالًا أو ملفًا محفوظًا على الجهاز.', 'The watch session is saved, but this stream needs a connection or a locally saved video.');
          playerLoading = false;
        });
      }
      return;
    }

    try {
      final result = await db
          .from('ours_watch_sessions')
          .select()
          .eq('space_id', widget.spaceId)
          .eq('status', 'active')
          .order('updated_at', ascending: false)
          .limit(1)
          .maybeSingle()
          .timeout(const Duration(seconds: 8));
      if (!mounted) return;
      setState(() => session = result);
      final prefs = await SharedPreferences.getInstance();
      if (result == null) {
        await prefs.remove(_watchCacheKey);
        loadedSource = null;
        webController = null;
        webViewMode = false;
        youtubeWebMode = false;
        animeEmbedMode = false;
        _animeEmbedPositionMs = 0;
        final old = player;
        player = null;
        if (old != null) await old.dispose();
      } else {
        await prefs.setString(_watchCacheKey, jsonEncode(result));
        if (widget.active) await _ensurePlayer(Map<String, dynamic>.from(result));
      }
    } catch (error) {
      if (!restored) _message(error.toString());
    }
  }

  bool _isDirectVideoUrl(Uri uri) {
    final path = uri.path.toLowerCase();
    return path.endsWith('.mp4') || path.endsWith('.m3u8') || path.endsWith('.webm');
  }
  String _escapeHtmlAttribute(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('"', '&quot;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  String _animeEmbedHtml(Uri embedUri) => '''
<!DOCTYPE html>
<html><head><meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<style>html,body,#oursAnimeEmbed{margin:0;width:100%;height:100%;background:#10101C;overflow:hidden}iframe{width:100%;height:100%;border:0}</style>
<script src="https://animeembed.com/assets/sdk.js"></script></head>
<body><iframe id="oursAnimeEmbed" src="${_escapeHtmlAttribute(embedUri.toString())}" title="OURS Anime Player" allow="autoplay; fullscreen; picture-in-picture" allowfullscreen></iframe>
<script>
(function(){
  const frame=document.getElementById('oursAnimeEmbed');
  let connected=false;
  function connect(){
    if(connected) return;
    if(!window.AnimeEmbed || !frame.contentWindow){setTimeout(connect,250);return;}
    try{
      const player=window.AnimeEmbed.connect(frame);
      window.oursAnimePlayer=player;
      connected=true;
      player.on(function(message){
        if(!message || !message.event) return;
        const data=message.data || {};
        const time=Number(data.time ?? data.currentTime ?? data.position ?? data.seconds ?? 0);
        if(Number.isFinite(time) && time>=0) window.oursAnimePosition=time;
        OursAnimeEmbed.postMessage(JSON.stringify({event:message.event,data:data}));
      });
      OursAnimeEmbed.postMessage(JSON.stringify({event:'ours_ready',data:{}}));
    }catch(e){setTimeout(connect,500);}
  }
  frame.addEventListener('load',connect);
  connect();
})();
</script></body></html>
''';

  void _onAnimeEmbedMessage(String raw) {
    try {
      final message = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final data = Map<String, dynamic>.from((message['data'] as Map?) ?? const {});
      final seconds = data['time'] ?? data['currentTime'] ?? data['position'] ?? data['seconds'];
      if (seconds is num && seconds.isFinite && seconds >= 0) {
        _animeEmbedPositionMs = (seconds * 1000).round();
      }
    } catch (_) {}
  }

  String _youtubePlayerHtml({String? videoId, String? playlistId}) {
    final mediaConfig = videoId == null ? '' : "videoId:'$videoId',";
    final playlistConfig = playlistId == null
        ? ''
        : ", listType:'playlist', list:'$playlistId'";
    return '''
<!DOCTYPE html>
<html><head><meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<style>html,body,#player{margin:0;width:100%;height:100%;background:#10101C;overflow:hidden}</style></head>
<body><div id="player"></div><script>
var oursPlayer;
function onYouTubeIframeAPIReady(){
  oursPlayer = new YT.Player('player', {
    width:'100%', height:'100%', $mediaConfig
    playerVars:{playsinline:1, enablejsapi:1, rel:0, modestbranding:1, fs:1$playlistConfig},
    events:{onReady:function(){window.oursPlayer=oursPlayer;window.oursPlayerReady=true;}}
  });
}
</script><script src="https://www.youtube.com/iframe_api"></script></body></html>
''';
  }

  Uri _resolveWatchUri(Uri uri) {
    final host = uri.host.toLowerCase();
    final segments = uri.pathSegments;
    final isYouTube = host == 'youtu.be' ||
        host == 'youtube.com' || host.endsWith('.youtube.com') ||
        host == 'youtube-nocookie.com' || host.endsWith('.youtube-nocookie.com');
    if (isYouTube) {
      final playlistId = uri.queryParameters['list'];
      if (playlistId != null && playlistId.isNotEmpty) {
        return Uri.https('www.youtube.com', '/embed/videoseries', {
          'list': playlistId,
          if (uri.queryParameters['v']?.isNotEmpty == true) 'v': uri.queryParameters['v']!,
          'playsinline': '1',
          'enablejsapi': '1',
        });
      }
      String? videoId;
      if (host == 'youtu.be' && segments.isNotEmpty) {
        videoId = segments.first;
      } else if (segments.isNotEmpty && segments.first == 'watch') {
        videoId = uri.queryParameters['v'];
      } else if (segments.length >= 2 &&
          ['embed', 'shorts', 'live', 'v'].contains(segments.first)) {
        videoId = segments[1];
      } else if (uri.queryParameters['v']?.isNotEmpty == true) {
        videoId = uri.queryParameters['v'];
      }
      if (videoId != null && videoId.isNotEmpty) {
        final start = uri.queryParameters['start'] ?? uri.queryParameters['t'];
        return Uri.https('www.youtube.com', '/embed/' + videoId, {
          'playsinline': '1',
          'enablejsapi': '1',
          if (start != null && start.isNotEmpty) 'start': start.replaceAll('s', ''),
        });
      }
    }
    if (host.endsWith('vimeo.com')) {
      String? videoId;
      for (final part in segments) {
        if (part.isNotEmpty && part.codeUnits.every((unit) => unit >= 48 && unit <= 57)) {
          videoId = part;
          break;
        }
      }
      if (videoId != null) return Uri.https('player.vimeo.com', '/video/' + videoId);
    }
    if (host.endsWith('dailymotion.com')) {
      final index = segments.indexOf('video');
      if (index >= 0 && index + 1 < segments.length) {
        final videoId = segments[index + 1].split('_').first;
        return Uri.https('www.dailymotion.com', '/embed/video/' + videoId);
      }
    }
    return uri;
  }
  Future<void> _ensurePlayer(Map<String, dynamic> current) async {
    final sourceKey = current['source_url']?.toString() ?? '';
    var source = sourceKey;
    if (source.startsWith('ours-storage://')) {
      final storagePath = source.substring('ours-storage://'.length);
      try {
        source = await db.storage.from('duo-private').createSignedUrl(storagePath, 60 * 60 * 24);
      } catch (_) {
        if (mounted) setState(() {
          playerLoading = false;
          playerError = _t(context, 'تعذر الوصول إلى الفيديو المحفوظ. تحقق من صلاحيات التخزين.', 'Could not access the stored video. Check storage permissions.');
        });
        return;
      }
    }
    final uri = Uri.tryParse(source);
    if (uri == null || !uri.hasAuthority || !['http', 'https'].contains(uri.scheme)) {
      playerError = _t(context, 'الرابط غير صالح. استخدم رابط ويب يبدأ بـ https:// أو http://', 'Invalid link. Use a web address beginning with https:// or http://');
      if (mounted) setState(() => playerLoading = false);
      return;
    }
    if (!_isDirectVideoUrl(uri)) {
      if (loadedSource == sourceKey && webController != null) {
        await _applyRemoteState(current);
        return;
      }
      final oldPlayer = player;
      player = null;
      if (oldPlayer != null) await oldPlayer.dispose();
      final controller = WebViewController();
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.setBackgroundColor(const Color(0xFF10101C));
      final isAnimeEmbed = (uri.host.toLowerCase() == 'animeembed.com' || uri.host.toLowerCase() == 'www.animeembed.com') &&
          RegExp(r'^/embed/(ani|anilist|mal)/[0-9]+/[0-9]+/?$').hasMatch(uri.path);
      if (isAnimeEmbed) {
        await controller.addJavaScriptChannel('OursAnimeEmbed', onMessageReceived: (message) {
          _onAnimeEmbedMessage(message.message);
        });
      }
      await controller.setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) {
          // Keep YouTube playback inside OURS. The official iframe player may
          // expose links that navigate to the YouTube watch page or another app;
          // prevent top-level exits while allowing the embedded player/resources.
          if (youtubeWebMode && request.isMainFrame) {
            final target = Uri.tryParse(request.url);
            if (target == null) return NavigationDecision.prevent;
            final host = target.host.toLowerCase();
            final isYouTubeHost = host == 'youtube.com' ||
                host.endsWith('.youtube.com') ||
                host == 'youtube-nocookie.com' ||
                host.endsWith('.youtube-nocookie.com');
            final isAllowedPlayerPage = isYouTubeHost &&
                (target.path == '/' || target.path.startsWith('/embed/'));
            if (!isAllowedPlayerPage) return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
        onWebResourceError: (error) {
          if (mounted && error.isForMainFrame == true) {
            setState(() => playerError = _t(context, 'تعذر تحميل صفحة المحتوى داخل المشغل.', 'Could not load this content page in the in-app player.'));
          }
        },
      ));
      webController = controller;
      webViewMode = true;
      youtubeWebMode = false;
      animeEmbedMode = false;
      _animeEmbedPositionMs = 0;
      loadedSource = sourceKey;
      playerError = null;
      if (mounted) setState(() => playerLoading = true);
      try {
        final resolvedUri = _resolveWatchUri(uri);
        final sourceHost = uri.host.toLowerCase();
        youtubeWebMode = sourceHost == 'youtu.be' ||
            sourceHost == 'youtube.com' || sourceHost.endsWith('.youtube.com') ||
            sourceHost == 'youtube-nocookie.com' || sourceHost.endsWith('.youtube-nocookie.com');
        final isYouTubeEmbed = youtubeWebMode &&
            resolvedUri.pathSegments.length >= 2 &&
            resolvedUri.pathSegments.first == 'embed';
        if (isYouTubeEmbed) {
          final playlistId = resolvedUri.pathSegments.last == 'videoseries'
              ? resolvedUri.queryParameters['list']
              : null;
          final videoId = resolvedUri.queryParameters['v'] ??
              (playlistId == null ? resolvedUri.pathSegments.last : null);
          await controller.loadHtmlString(
            _youtubePlayerHtml(videoId: videoId, playlistId: playlistId),
            baseUrl: 'https://www.youtube.com',
          );
        } else if (isAnimeEmbed) {
          animeEmbedMode = true;
          await controller.loadHtmlString(_animeEmbedHtml(resolvedUri), baseUrl: 'https://animeembed.com');
        } else {
          await controller.loadRequest(resolvedUri);
        }
        if (mounted) setState(() => playerLoading = false);
        await _applyRemoteState(current);
      } catch (_) {
        if (mounted) setState(() {
          playerLoading = false;
          playerError = _t(context, 'تعذر فتح الرابط داخل OURS.', 'Could not open this link inside OURS.');
        });
      }
      return;
    }
    webViewMode = false;
    youtubeWebMode = false;
    webController = null;
    if (loadedSource == sourceKey && player?.value.isInitialized == true) {
      await _applyRemoteState(current);
      return;
    }
    final old = player;
    player = null;
    loadedSource = sourceKey;
    playerError = null;
    if (mounted) setState(() => playerLoading = true);
    if (old != null) await old.dispose();
    final controller = VideoPlayerController.networkUrl(uri);
    player = controller;
    try {
      await controller.initialize();
      await controller.setLooping(false);
      await _applyRemoteState(current);
      if (mounted && identical(player, controller)) {
        setState(() => playerLoading = false);
      }
    } catch (error) {
      if (mounted && identical(player, controller)) {
        setState(() {
          playerLoading = false;
          playerError = _t(context, 'تعذر تشغيل الفيديو داخل OURS. تحقق من صلاحية الرابط ودعم صيغة الفيديو.', 'Could not play this video inside OURS. Check the URL and supported video format.');
        });
      }
    }
  }

  Future<void> _applyRemoteState(Map<String, dynamic> current) async {
    final target = Duration(milliseconds: (current['position_ms'] as num?)?.toInt() ?? 0);
    if (webViewMode && webController != null) {
      final seconds = target.inMilliseconds / 1000.0;
      final shouldPlay = current['is_playing'] == true;
      try {
        if (animeEmbedMode) {
          for (var attempt = 0; attempt < 20; attempt++) {
            final ready = await webController!.runJavaScriptReturningResult("!!window.oursAnimePlayer");
            if (ready.toString() == 'true') break;
            await Future.delayed(const Duration(milliseconds: 250));
          }
          await webController!.runJavaScript("if(window.oursAnimePlayer){ window.oursAnimePlayer.command('seek',{time:$seconds}).catch(function(){}); if($shouldPlay) window.oursAnimePlayer.command('play').catch(function(){}); else window.oursAnimePlayer.command('pause').catch(function(){}); }");
        } else if (youtubeWebMode) {
          for (var attempt = 0; attempt < 20; attempt++) {
            final ready = await webController!.runJavaScriptReturningResult("!!window.oursPlayerReady");
            if (ready.toString() == 'true') break;
            await Future.delayed(const Duration(milliseconds: 250));
          }
          await webController!.runJavaScript("if(window.oursPlayerReady && window.oursPlayer){ if(Math.abs(window.oursPlayer.getCurrentTime()-$seconds)>1.8) window.oursPlayer.seekTo($seconds,true); if($shouldPlay) window.oursPlayer.playVideo(); else window.oursPlayer.pauseVideo(); }");
        } else {
          await webController!.runJavaScript(
            "(() => { const v = document.querySelector('video'); if (v) { if (Math.abs(v.currentTime - $seconds) > 1.8) v.currentTime = $seconds; if ($shouldPlay) { v.play(); } else { v.pause(); } } })();",
          );
        }
      } catch (_) {}
      return;
    }
    final controller = player;
    if (controller == null || !controller.value.isInitialized) return;
    final actual = controller.value.position;
    if ((actual - target).inMilliseconds.abs() > 1800) {
      await controller.seekTo(target);
    }
    if (current['is_playing'] == true) {
      if (!controller.value.isPlaying) await controller.play();
    } else if (controller.value.isPlaying) {
      await controller.pause();
    }
  }

  Future<void> _syncPlaybackPosition() async {
    final current = session;
    if (!widget.active || current == null || current['is_playing'] != true ||
        current['created_by']?.toString() != db.auth.currentUser?.id) return;
    if (webViewMode && webController != null) {
      if (animeEmbedMode) {
        final positionMs = _animeEmbedPositionMs;
        if (positionMs <= 0) return;
        try {
          await db.from('ours_watch_sessions').update({
            'position_ms': positionMs,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          }).eq('id', current['id']).eq('status', 'active');
        } catch (_) {}
        return;
      }
      try {
        final raw = await webController!.runJavaScriptReturningResult(
          youtubeWebMode
              ? "(window.oursPlayerReady && window.oursPlayer ? window.oursPlayer.getCurrentTime() : 0)"
              : "(document.querySelector('video')?.currentTime ?? 0)",
        );
        final seconds = double.tryParse(raw.toString().replaceAll('"', '')) ?? 0;
        await db.from('ours_watch_sessions').update({
          'position_ms': (seconds * 1000).round(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }).eq('id', current['id']).eq('status', 'active');
      } catch (_) {}
      return;
    }
    final controller = player;
    if (controller == null || !controller.value.isInitialized || !controller.value.isPlaying) return;
    try {
      await db.from('ours_watch_sessions').update({
        'position_ms': controller.value.position.inMilliseconds,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', current['id']).eq('status', 'active');
    } catch (_) {
      // A missed heartbeat is recovered by the next realtime update.
    }
  }

  Future<void> _seekBy(int deltaMs) async {
    if (webViewMode && webController != null) {
      final seconds = deltaMs / 1000.0;
      if (animeEmbedMode) {
        final target = math.max(0, _animeEmbedPositionMs + deltaMs).toInt();
        _animeEmbedPositionMs = target;
        try {
          await webController!.runJavaScript("if(window.oursAnimePlayer) window.oursAnimePlayer.command('seek',{time:${target / 1000.0}}).catch(function(){});");
          await _updateSession(positionMs: target);
        } catch (_) {}
        return;
      }
      try {
        final raw = await webController!.runJavaScriptReturningResult(
          youtubeWebMode
              ? "(() => { if(!window.oursPlayerReady || !window.oursPlayer) return -1; const t=Math.max(0,window.oursPlayer.getCurrentTime()+$seconds); window.oursPlayer.seekTo(t,true); return Math.round(t*1000); })()"
              : "(() => { const v = document.querySelector('video'); if (!v) return -1; v.currentTime = Math.max(0, v.currentTime + $seconds); return Math.round(v.currentTime * 1000); })()",
        );
        final positionMs = int.tryParse(raw.toString().replaceAll('"', '')) ?? -1;
        if (positionMs >= 0) await _updateSession(positionMs: positionMs);
      } catch (_) {}
      return;
    }
    final controller = player;
    if (controller == null || !controller.value.isInitialized) return;
    final target = (controller.value.position.inMilliseconds + deltaMs).clamp(0, controller.value.duration.inMilliseconds);
    await _updateSession(positionMs: target);
  }

  Future<void> _createSession(String sourceUrl) async {
    if (title.text.trim().isEmpty) {
      _message(_t(context, 'اكتب اسمًا للمحتوى أولًا.', 'Enter a title for this content first.'));
      return;
    }
    setState(() => busy = true);
    try {
      await db.from('ours_watch_sessions')
          .update({'status': 'ended', 'is_playing': false})
          .eq('space_id', widget.spaceId).eq('status', 'active');
      final created = await db.from('ours_watch_sessions').insert({
        'space_id': widget.spaceId,
        'created_by': db.auth.currentUser!.id,
        'title': title.text.trim(),
        'source_url': sourceUrl,
        'status': 'active',
        'position_ms': 0,
        'is_playing': false,
      }).select().single();
      if (!mounted) return;
      setState(() => session = Map<String, dynamic>.from(created));
      await _ensurePlayer(Map<String, dynamic>.from(created));
    } catch (error) {
      await _load();
      if (error.toString().contains('23505')) {
        _message(_t(context, 'بدأت جلسة مشاهدة أخرى بالفعل.', 'A watch session is already active.'));
      } else {
        _message(error.toString());
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _openCatalog() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const _OursCatalogBrowserPage(),
    ));
  }

  Future<void> _start() async {
    final raw = url.text.trim();
    final uri = Uri.tryParse(raw);
    if (uri == null || !uri.hasAuthority ||
        !['http', 'https'].contains(uri.scheme)) {
      _message(_t(context, 'أدخل رابطًا صحيحًا يبدأ بـ https:// أو http://', 'Enter a valid https:// or http:// link.'));
      return;
    }
    await _createSession(uri.toString());
  }

  Future<void> _openFullscreen() async {
    if (webViewMode && webController != null) {
      setState(() => fullscreenOpen = true);
      try {
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => _OursWatchFullscreen(
            title: session?['title']?.toString() ?? '',
            sessionId: session?['id']?.toString() ?? '',
            spaceId: widget.spaceId,
            webController: webController,
            initialIsPlaying: _isPlaying,
            onPlaybackChanged: (playing) => _updateSession(isPlaying: playing),
            onSeekEnd: (positionMs) => _updateSession(positionMs: positionMs),
            onSeekBy: (deltaMs) => _seekBy(deltaMs),
          ),
        ));
      } finally {
        if (mounted) setState(() => fullscreenOpen = false);
      }
      return;
    }
    final controller = player;
    if (controller == null || !controller.value.isInitialized) return;
    setState(() => fullscreenOpen = true);
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => _OursWatchFullscreen(
          title: session?['title']?.toString() ?? '',
          sessionId: session?['id']?.toString() ?? '',
          spaceId: widget.spaceId,
          videoController: controller,
          initialIsPlaying: _isPlaying,
          onPlaybackChanged: (playing) => _updateSession(isPlaying: playing),
          onSeekEnd: (positionMs) => _updateSession(positionMs: positionMs),
          onSeekBy: (deltaMs) => _seekBy(deltaMs),
        ),
      ));
    } finally {
      if (mounted) setState(() => fullscreenOpen = false);
    }
  }

  Future<void> _updateSession({
    int? positionMs,
    bool? isPlaying,
    String? status,
  }) async {
    final current = session;
    if (current == null || busy) return;
    setState(() => busy = true);
    try {
      final updated = await db
          .from('ours_watch_sessions')
          .update({
            if (positionMs != null) 'position_ms': positionMs,
            if (isPlaying != null) 'is_playing': isPlaying,
            if (status != null) 'status': status,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', current['id'])
          .eq('status', 'active')
          .select()
          .maybeSingle();
      if (mounted) {
        setState(() => session = status == 'ended' || updated == null ? null : Map<String, dynamic>.from(updated));
        if (status == 'ended' || updated == null) {
          final old = player;
          player = null;
          loadedSource = null;
          webController = null;
          webViewMode = false;
          youtubeWebMode = false;
          animeEmbedMode = false;
          _animeEmbedPositionMs = 0;
          if (old != null) await old.dispose();
        } else {
          await _applyRemoteState(Map<String, dynamic>.from(updated));
        }
      }
    } catch (error) {
      _message(error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _formatPosition(int milliseconds) {
    final seconds = milliseconds ~/ 1000;
    final minutes = seconds ~/ 60;
    final remainder = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  Widget _watchPill(IconData icon, String label, {Color color = _g}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: .22)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: color, size: 13),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700)),
      ]),
    );
  }

  Widget _watchSurface({required Widget child, EdgeInsets padding = const EdgeInsets.all(16)}) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: _p.withValues(alpha: .88),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _l.withValues(alpha: .12)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .16), blurRadius: 22, offset: const Offset(0, 9))],
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = session;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final activeTitle = current?['title']?.toString() ?? '';
    final position = animeEmbedMode
        ? _animeEmbedPositionMs
        : player?.value.isInitialized == true
            ? player!.value.position.inMilliseconds
            : _positionMs;
    final sourceLabel = animeEmbedMode
        ? 'AnimeEmbed'
        : webViewMode
            ? _t(context, 'مشغل ويب مضمّن', 'Embedded web player')
            : _t(context, 'مشغل OURS', 'OURS player');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(19, 20, 19, 19),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF51406D), Color(0xFF29213D), Color(0xFF10101C)],
            ),
            borderRadius: BorderRadius.circular(27),
            border: Border.all(color: _g.withValues(alpha: .30)),
            boxShadow: [BoxShadow(color: _g.withValues(alpha: .08), blurRadius: 28, offset: const Offset(0, 10))],
          ),
          child: Stack(children: [
            PositionedDirectional(
              end: -8, top: -15,
              child: Icon(Icons.movie_filter_rounded, size: 104, color: Colors.white.withValues(alpha: .035)),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 48, height: 48,
                  decoration: BoxDecoration(
                    color: _g.withValues(alpha: .13),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _g.withValues(alpha: .28)),
                  ),
                  child: const Icon(Icons.live_tv_rounded, color: _g, size: 25),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_t(context, 'مشاهدة معًا', 'Watch together'),
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -.3)),
                  const SizedBox(height: 3),
                  Text(_t(context, 'حلقتكما، في نفس اللحظة.', 'Your episode. The same moment.'),
                    style: const TextStyle(color: _l, fontSize: 11, fontWeight: FontWeight.w500)),
                ])),
                _watchPill(Icons.wifi_rounded, _t(context, 'مساحة خاصة', 'Private room')),
              ]),
              const SizedBox(height: 18),
              Text(_t(context,
                'كل شيء يتزامن بينكما؛ التشغيل والإيقاف والتقديم، مع محادثة حية بجانب التجربة.',
                'Keep playback, pauses, seeking and conversation together in one shared experience.'),
                style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.7)),
              const SizedBox(height: 15),
              Row(children: [
                _watchPill(Icons.sync_rounded, _t(context, 'مزامنة مباشرة', 'Live sync')),
                const SizedBox(width: 7),
                _watchPill(Icons.chat_bubble_outline_rounded, _t(context, 'محادثة مدمجة', 'Built-in chat'), color: _l),
                const SizedBox(width: 7),
                _watchPill(Icons.lock_outline_rounded, _t(context, 'بينكما فقط', 'Just you two'), color: _l),
              ]),
            ]),
          ]),
        ),
        const SizedBox(height: 14),
        _watchSurface(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _g.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _g.withValues(alpha: .25)),
                ),
                child: const Icon(Icons.movie_filter_rounded, color: _g, size: 23),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t(context, 'اكتشف أين يُعرض العمل', 'Discover where to watch'),
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _t(context, 'ابحث في كتالوج واسع واعرف المنصة المتاحة والترجمة العربية.', 'Search a broad catalog for available platforms and Arabic subtitles.'),
                      style: const TextStyle(color: _l, fontSize: 10, height: 1.45),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: _t(context, 'فتح دليل المشاهدة', 'Open watch guide'),
                onPressed: _openCatalog,
                style: IconButton.styleFrom(
                  backgroundColor: _g,
                  foregroundColor: _navy,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ],
          ),
        ),
        const SizedBox(height: 17),
        if (current == null) ...[
          _watchSurface(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.add_to_queue_rounded, color: _g, size: 21),
              const SizedBox(width: 9),
              Expanded(child: Text(_t(context, 'ابدأ جلسة جديدة', 'Start a new session'),
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800))),
              _watchPill(Icons.circle, _t(context, 'جاهز', 'Ready'), color: _l),
            ]),
            const SizedBox(height: 7),
            Text(_t(context, 'أضف عنوان المحتوى ورابط يوتيوب أو رابط مصدر رسمي يسمح بالتشغيل المضمّن.',
              'Add a title and a YouTube link or an official source that permits embedded playback.'),
              style: const TextStyle(color: _l, fontSize: 11, height: 1.6)),
            const SizedBox(height: 18),
            TextField(
              controller: title,
              textInputAction: TextInputAction.next,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                labelText: _t(context, 'اسم الأنمي أو الحلقة', 'Anime or episode title'),
                prefixIcon: const Icon(Icons.movie_creation_outlined, color: _g),
                filled: true,
                fillColor: _navy.withValues(alpha: .72),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _l.withValues(alpha: .13))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _l.withValues(alpha: .13))),
              ),
            ),
            const SizedBox(height: 11),
            TextField(
              controller: url,
              keyboardType: TextInputType.url,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                labelText: _t(context, 'رابط يوتيوب أو مصدر رسمي متوافق', 'YouTube or compatible official source URL'),
                prefixIcon: const Icon(Icons.link_rounded, color: _g),
                filled: true,
                fillColor: _navy.withValues(alpha: .72),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _l.withValues(alpha: .13))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _l.withValues(alpha: .13))),
              ),
            ),
            const SizedBox(height: 15),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: busy ? null : _start,
                icon: busy
                    ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: _navy))
                    : const Icon(Icons.play_arrow_rounded, size: 22),
                label: Text(_t(context, 'إنشاء مساحة المشاهدة', 'Create watch room')),
                style: FilledButton.styleFrom(
                  backgroundColor: _g, foregroundColor: _navy,
                  minimumSize: const Size.fromHeight(53),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline_rounded, color: _l.withValues(alpha: .7), size: 15),
              const SizedBox(width: 7),
              Expanded(child: Text(_t(context,
                'تأكد من أن الرابط يسمح بالتضمين وأن لديك حق الوصول إلى المحتوى.',
                'Make sure the source allows embedding and that you have access to the content.'),
                style: TextStyle(color: _l.withValues(alpha: .75), fontSize: 10, height: 1.5))),
            ]),
          ])),
          const SizedBox(height: 15),
          _watchSurface(padding: const EdgeInsets.all(15), child: Row(children: [
            const Icon(Icons.auto_awesome_rounded, color: _g, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(_t(context, 'تجربة مشتركة مصممة لشخصين فقط، مع بقاء التحكم بيدكما.',
              'A private two-person experience, with playback control shared between you.'),
              style: const TextStyle(color: _l, fontSize: 11, height: 1.5))),
          ])),
        ] else ...[
          _watchSurface(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(activeTitle, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900))),
              _watchPill(Icons.fiber_manual_record_rounded, _t(context, 'مباشر', 'LIVE'), color: const Color(0xFF82D9AE)),
            ]),
            const SizedBox(height: 11),
            Row(children: [
              _watchPill(Icons.people_alt_rounded, _t(context, 'naif + zoi', 'naif + zoi'), color: _l),
              const SizedBox(width: 7),
              _watchPill(Icons.sync_rounded, _t(context, 'جلسة متزامنة', 'Synced session')),
              const Spacer(),
              Text(sourceLabel, style: TextStyle(color: _l.withValues(alpha: .78), fontSize: 9, fontWeight: FontWeight.w600)),
            ]),
          ])),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(23),
              border: Border.all(color: _g.withValues(alpha: .23)),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .28), blurRadius: 22, offset: const Offset(0, 10))],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Stack(alignment: Alignment.bottomRight, children: [
                if (playerLoading)
                  const AspectRatio(aspectRatio: 16 / 9, child: Center(child: CircularProgressIndicator(color: _g)))
                else if (playerError != null)
                  AspectRatio(aspectRatio: 16 / 9, child: Container(
                    color: _navy,
                    padding: const EdgeInsets.all(20),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.movie_filter_outlined, color: _g, size: 35),
                      const SizedBox(height: 10),
                      Text(playerError!, textAlign: TextAlign.center, style: const TextStyle(color: _l, fontSize: 11, height: 1.5)),
                      const SizedBox(height: 8),
                      TextButton.icon(onPressed: () => _ensurePlayer(Map<String, dynamic>.from(current)),
                        icon: const Icon(Icons.refresh_rounded), label: Text(_t(context, 'إعادة المحاولة', 'Try again'))),
                    ]),
                  ))
                else if (webViewMode && webController != null)
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: fullscreenOpen ? const ColoredBox(color: Colors.black) : WebViewWidget(controller: webController!),
                  )
                else if (player?.value.isInitialized == true)
                  AspectRatio(
                    aspectRatio: player!.value.aspectRatio,
                    child: fullscreenOpen ? const ColoredBox(color: Colors.black) : VideoPlayer(player!),
                  )
                else
                  const AspectRatio(aspectRatio: 16 / 9, child: Center(child: Icon(Icons.play_circle_outline_rounded, color: _g, size: 58))),
                if (!playerLoading && playerError == null)
                  PositionedDirectional(top: 12, start: 12, child: _watchPill(Icons.circle, _t(context, 'بث نشط', 'LIVE PLAYER'), color: const Color(0xFF82D9AE))),
                if (!playerLoading && playerError == null)
                  PositionedDirectional(bottom: 10, end: 10, child: Material(
                    color: Colors.black.withValues(alpha: .62),
                    borderRadius: BorderRadius.circular(13),
                    child: IconButton(
                      onPressed: _openFullscreen,
                      tooltip: _t(context, 'ملء الشاشة', 'Fullscreen'),
                      icon: const Icon(Icons.fullscreen_rounded, color: Colors.white, size: 24),
                    ),
                  )),
              ]),
              if (player?.value.isInitialized == true && !webViewMode)
                ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: player!,
                  builder: (context, value, _) {
                    final duration = value.duration.inMilliseconds;
                    if (duration <= 0) return const LinearProgressIndicator(minHeight: 2, color: _g);
                    final pos = value.position.inMilliseconds.clamp(0, duration).toDouble();
                    return SliderTheme(
                      data: SliderTheme.of(context).copyWith(trackHeight: 3, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5), overlayShape: const RoundSliderOverlayShape(overlayRadius: 12)),
                      child: Slider(
                        min: 0, max: duration.toDouble(), value: pos,
                        activeColor: _g, inactiveColor: Colors.white24,
                        onChanged: (next) => player!.seekTo(Duration(milliseconds: next.round())),
                        onChangeEnd: (next) => _updateSession(positionMs: next.round()),
                      ),
                    );
                  },
                )
              else
                const SizedBox(height: 3),
            ]),
          ),
          const SizedBox(height: 12),
          _watchSurface(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12), child: Column(children: [
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_t(context, 'تحكم المشاهدة', 'Playback controls'),
                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(_t(context, 'كل تغيير ينتقل للطرف الآخر تلقائيًا', 'Changes sync to the other viewer'),
                  style: const TextStyle(color: _l, fontSize: 9)),
              ])),
              _watchPill(Icons.sync_rounded, _t(context, 'متصل', 'SYNCED'), color: const Color(0xFF82D9AE)),
            ]),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(
                tooltip: _t(context, 'رجوع 10 ثوانٍ', 'Back 10 seconds'),
                onPressed: busy ? null : () => _seekBy(-10000),
                icon: const Icon(Icons.replay_10_rounded, color: _g, size: 30),
              ),
              const SizedBox(width: 12),
              SizedBox(width: 54, height: 54, child: FilledButton(
                onPressed: busy || !(webViewMode || player?.value.isInitialized == true) ? null : () => _updateSession(isPlaying: !_isPlaying),
                style: FilledButton.styleFrom(backgroundColor: _g, foregroundColor: _navy, padding: EdgeInsets.zero, shape: const CircleBorder()),
                child: Icon(_isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 29),
              )),
              const SizedBox(width: 12),
              IconButton(
                tooltip: _t(context, 'تقديم 10 ثوانٍ', 'Forward 10 seconds'),
                onPressed: busy ? null : () => _seekBy(10000),
                icon: const Icon(Icons.forward_10_rounded, color: _g, size: 30),
              ),
            ]),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.timelapse_rounded, color: _l, size: 14),
              const SizedBox(width: 6),
              Text(_formatPosition(position), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
              const SizedBox(width: 9),
              Text(_isPlaying ? _t(context, 'قيد التشغيل', 'Playing') : _t(context, 'متوقف مؤقتًا', 'Paused'),
                style: TextStyle(color: _isPlaying ? const Color(0xFF82D9AE) : _l, fontSize: 10, fontWeight: FontWeight.w700)),
            ]),
          ])),
          const SizedBox(height: 12),
          OursWatchChatPanel(
            sessionId: current['id'].toString(),
            spaceId: widget.spaceId,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: busy ? null : () => _updateSession(status: 'ended', isPlaying: false),
            icon: const Icon(Icons.stop_circle_outlined, size: 18),
            label: Text(_t(context, 'إنهاء جلسة المشاهدة', 'End watch session')),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFE7A6A6),
              side: BorderSide(color: const Color(0xFFE7A6A6).withValues(alpha: .30)),
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Center(child: Text(
          _t(context,
            'تجربة OURS الخاصة للمشاهدة المتزامنة بينكما.',
            'A private OURS space for synchronized watching.'),
          textAlign: TextAlign.center,
          style: TextStyle(color: _l.withValues(alpha: .68), fontSize: 10, height: 1.5),
        )),
      ],
    );
  }

  @override
  void dispose() {
    OursIncomingWatchMedia.pending.removeListener(_onIncomingSharedMedia);
    animeEmbedMode = false;
    title.dispose();
    url.dispose();
    syncTimer?.cancel();
    player?.dispose();
    if (channel != null) db.removeChannel(channel!);
    super.dispose();
  }
}

class _OursCatalogBrowserPage extends StatefulWidget {
  const _OursCatalogBrowserPage();

  @override
  State<_OursCatalogBrowserPage> createState() => _OursCatalogBrowserPageState();
}

class _OursCatalogBrowserPageState extends State<_OursCatalogBrowserPage> {
  late final WebViewController _controller;
  int _progress = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(_navy)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (progress) {
          if (mounted) setState(() => _progress = progress);
        },
        onPageStarted: (_) {
          if (mounted) setState(() { _failed = false; _progress = 0; });
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _progress = 100);
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame == true && mounted) setState(() => _failed = true);
        },
      ))
      ..loadRequest(Uri.parse('https://what2c.tv/ar'));
  }

  Future<bool> _handleBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _handleBack,
      child: Scaffold(
        backgroundColor: _navy,
        appBar: AppBar(
          backgroundColor: _navy,
          foregroundColor: Colors.white,
          elevation: 0,
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_t(context, 'دليل المشاهدة', 'Watch guide'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              Text(_t(context, 'اكتشف المنصة والترجمة المتاحة', 'Find platforms and subtitle availability'),
                style: const TextStyle(fontSize: 9, color: _l, fontWeight: FontWeight.w500)),
            ],
          ),
          actions: [
            IconButton(
              tooltip: _t(context, 'تحديث', 'Reload'),
              onPressed: () => _controller.reload(),
              icon: const Icon(Icons.refresh_rounded, color: _g),
            ),
          ],
        ),
        body: Column(
          children: [
            if (_progress < 100 && !_failed)
              LinearProgressIndicator(value: _progress == 0 ? null : _progress / 100,
                minHeight: 2, color: _g, backgroundColor: _p),
            Expanded(
              child: _failed
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.wifi_off_rounded, color: _l, size: 38),
                            const SizedBox(height: 12),
                            Text(_t(context, 'تعذر تحميل دليل المشاهدة داخل التطبيق.', 'The watch guide could not be loaded in the app.'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white, fontSize: 13)),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: () => _controller.loadRequest(Uri.parse('https://what2c.tv/ar')),
                              icon: const Icon(Icons.refresh_rounded),
                              label: Text(_t(context, 'إعادة المحاولة', 'Try again')),
                              style: FilledButton.styleFrom(backgroundColor: _g, foregroundColor: _navy),
                            ),
                          ],
                        ),
                      ),
                    )
                  : WebViewWidget(controller: _controller),
            ),
          ],
        ),
      ),
    );
  }
}

class _OursWatchFullscreen extends StatefulWidget {
  final String title;
  final String sessionId;
  final String spaceId;
  final VideoPlayerController? videoController;
  final WebViewController? webController;
  final bool initialIsPlaying;
  final Future<void> Function(bool playing)? onPlaybackChanged;
  final Future<void> Function(int positionMs)? onSeekEnd;
  final Future<void> Function(int deltaMs)? onSeekBy;
  const _OursWatchFullscreen({
    required this.title,
    required this.sessionId,
    required this.spaceId,
    this.videoController,
    this.webController,
    this.initialIsPlaying = false,
    this.onPlaybackChanged,
    this.onSeekEnd,
    this.onSeekBy,
  });

  @override
  State<_OursWatchFullscreen> createState() => _OursWatchFullscreenState();
}

class _OursWatchFullscreenState extends State<_OursWatchFullscreen> {
  bool _webPlaying = false;

  @override
  void initState() {
    super.initState();
    _webPlaying = widget.initialIsPlaying;
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
  }

  Future<void> _toggleFullscreenPlayback() async {
    final video = widget.videoController;
    final web = widget.webController;
    final current = web != null ? _webPlaying : (video?.value.isPlaying ?? false);
    final next = !current;
    try {
      if (widget.onPlaybackChanged != null) {
        await widget.onPlaybackChanged!(next);
      } else if (video != null) {
        if (next) { await video.play(); } else { await video.pause(); }
      }
      if (mounted) setState(() => _webPlaying = next);
    } catch (_) {}
  }

  @override
  void dispose() {
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    super.dispose();
  }

  String _formatFullscreenTime(int milliseconds) {
    final seconds = milliseconds ~/ 1000;
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainder = seconds % 60;
    if (hours > 0) return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
    return '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
  }

  Future<void> _openWatchChat() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF10101C),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .72,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: OursWatchChatPanel(sessionId: widget.sessionId, spaceId: widget.spaceId),
            ),
          ),
        ),
      ),
    );
  }

  Widget _glassButton({required IconData icon, required VoidCallback onPressed, String? tooltip}) {
    return Material(
      color: Colors.white.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(14),
      child: IconButton(
        onPressed: onPressed,
        tooltip: tooltip,
        icon: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final video = widget.videoController;
    final web = widget.webController;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(fit: StackFit.expand, children: [
        if (video != null)
          Center(
            child: ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: video,
              builder: (context, value, _) {
                if (!value.isInitialized) return const CircularProgressIndicator(color: _g);
                return AspectRatio(
                  aspectRatio: value.aspectRatio,
                  child: Stack(fit: StackFit.expand, children: [
                    VideoPlayer(video),
                    Center(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 180),
                        opacity: value.isPlaying ? .0 : 1,
                        child: IgnorePointer(
                          ignoring: value.isPlaying,
                          child: Container(
                            decoration: BoxDecoration(color: Colors.black.withValues(alpha: .35), shape: BoxShape.circle),
                            child: IconButton(
                              iconSize: 52,
                              onPressed: () {
                                final next = !value.isPlaying;
                                if (widget.onPlaybackChanged != null) {
                                  unawaited(widget.onPlaybackChanged!(next));
                                } else {
                                  unawaited(next ? video.play() : video.pause());
                                }
                              },
                              icon: Icon(value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ]),
                );
              },
            ),
          )
        else if (web != null)
          Positioned.fill(child: WebViewWidget(controller: web))
        else
          const Center(child: Icon(Icons.video_library_outlined, color: _g, size: 52)),
        Positioned(
          top: MediaQuery.of(context).padding.top + 10,
          left: 14, right: 14,
          child: Row(children: [
            _glassButton(
              icon: Icons.close_rounded,
              tooltip: _t(context, 'إغلاق ملء الشاشة', 'Exit fullscreen'),
              onPressed: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 12),
            Expanded(child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: .42), borderRadius: BorderRadius.circular(15)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                const SizedBox(height: 2),
                Text(_t(context, 'مشاهدة متزامنة عبر OURS', 'Synchronized with OURS'),
                  style: TextStyle(color: _g.withValues(alpha: .95), fontSize: 9, fontWeight: FontWeight.w700)),
              ]),
            )),
            const SizedBox(width: 9),
            _glassButton(
              icon: Icons.forum_rounded,
              tooltip: _t(context, 'محادثة المشاهدة', 'Watch chat'),
              onPressed: _openWatchChat,
            ),
          ]),
        ),
        if (web != null || video != null)
          Positioned(
            left: 14, right: 14, bottom: MediaQuery.of(context).padding.bottom + 14,
            child: Container(
              padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [const Color(0xFF29213D).withValues(alpha: .94), const Color(0xFF10101C).withValues(alpha: .96)]),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: _g.withValues(alpha: .24)),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .28), blurRadius: 20, offset: const Offset(0, 7))],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  const Icon(Icons.sync_rounded, color: _g, size: 15),
                  const SizedBox(width: 7),
                  Expanded(child: Text(_t(context, 'التحكم متزامن بينكما', 'Playback is synced between you'),
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700))),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(color: const Color(0xFF82D9AE).withValues(alpha: .13), borderRadius: BorderRadius.circular(20)),
                    child: Text(_t(context, 'متصل', 'SYNCED'), style: const TextStyle(color: Color(0xFF82D9AE), fontSize: 9, fontWeight: FontWeight.w900)),
                  ),
                ]),
                if (video != null && video.value.isInitialized)
                  ValueListenableBuilder<VideoPlayerValue>(
                    valueListenable: video,
                    builder: (context, current, _) {
                      final duration = current.duration.inMilliseconds;
                      if (duration <= 0) return const LinearProgressIndicator(color: _g);
                      final position = current.position.inMilliseconds.clamp(0, duration).toDouble();
                      return Column(children: [
                        const SizedBox(height: 6),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(trackHeight: 3, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5), overlayShape: const RoundSliderOverlayShape(overlayRadius: 11)),
                          child: Slider(
                            min: 0, max: duration.toDouble(), value: position,
                            activeColor: _g, inactiveColor: Colors.white38,
                            onChanged: (next) => video.seekTo(Duration(milliseconds: next.round())),
                            onChangeEnd: (next) => widget.onSeekEnd?.call(next.round()),
                          ),
                        ),
                        Align(alignment: AlignmentDirectional.centerEnd,
                          child: Text('${_formatFullscreenTime(current.position.inMilliseconds)} / ${_formatFullscreenTime(duration)}',
                            style: const TextStyle(color: _l, fontSize: 9, fontWeight: FontWeight.w700))),
                      ]);
                    },
                  ),
                const SizedBox(height: 5),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconButton(
                    onPressed: () => widget.onSeekBy?.call(-10000),
                    icon: const Icon(Icons.replay_10_rounded, color: _g, size: 29),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(width: 50, height: 50, child: FilledButton(
                    onPressed: _toggleFullscreenPlayback,
                    style: FilledButton.styleFrom(backgroundColor: _g, foregroundColor: _navy, padding: EdgeInsets.zero, shape: const CircleBorder()),
                    child: Icon((web != null ? _webPlaying : (video?.value.isPlaying ?? false)) ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 27),
                  )),
                  const SizedBox(width: 12),
                  IconButton(
                    onPressed: () => widget.onSeekBy?.call(10000),
                    icon: const Icon(Icons.forward_10_rounded, color: _g, size: 29),
                  ),
                ]),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _ReportView extends StatefulWidget{const _ReportView();@override State<_ReportView> createState()=>_ReportState();}
class _ReportState extends State<_ReportView>{
 final db=Supabase.instance.client;Map<String,dynamic>? data;bool loading=true;String? error;String firstName='naif',secondName='zoi';
 @override void initState(){super.initState();_load();}
 String get _reportCacheKey=>'ours_weekly_report_cache_${db.auth.currentUser?.id??'local'}';
 Future<void> _load()async{
  var restored=false;
  try{
   final prefs=await SharedPreferences.getInstance();
   final raw=prefs.getString(_reportCacheKey);
   if(raw!=null){
    final cached=Map<String,dynamic>.from(jsonDecode(raw) as Map);
    if(mounted)setState((){
     data=cached['data']==null?null:Map<String,dynamic>.from(cached['data'] as Map);
     firstName=(cached['first_name']??'naif').toString();
     secondName=(cached['second_name']??'zoi').toString();
     loading=false;
    });
    restored=data!=null;
   }
  }catch(_){}
  if(!OursOfflineService.hasNetworkInterface.value){
   if(mounted)setState(() { error=restored?null:'report-load'; loading=false; });
   return;
  }
  try{
   final report=await db.rpc('generate_ours_weekly_report').timeout(const Duration(seconds:8));
   final profiles=await db.from('duo_profiles').select('user_id,display_name,username').timeout(const Duration(seconds:8));
   final profileRows=List<Map<String,dynamic>>.from(profiles);
   final idA='b771a6d1-3180-4f50-b81c-66924665151a',idB='01d9c50a-98fe-4998-ae79-c48fd5ac3fd3';
   String label(String id,String fallback){final row=profileRows.where((r)=>r['user_id'].toString()==id);if(row.isEmpty)return fallback;final x=row.first;final display=(x['display_name']??'').toString().trim();final username=(x['username']??'').toString().trim();return display.isNotEmpty?display:username.isNotEmpty?'@$username':fallback;}
   final nextData=Map<String,dynamic>.from(report as Map),nextFirst=label(idA,'naif'),nextSecond=label(idB,'zoi');
   if(mounted)setState(()=>data=nextData);
   if(mounted)setState(()=>firstName=nextFirst);
   if(mounted)setState(()=>secondName=nextSecond);
   final cachePrefs=await SharedPreferences.getInstance();
   await cachePrefs.setString(_reportCacheKey,jsonEncode({'data':nextData,'first_name':nextFirst,'second_name':nextSecond}));
   if(mounted)setState(()=>error=null);
  }catch(_){if(mounted)setState(()=>error=restored?null:'report-load');}
  finally{if(mounted)setState(()=>loading=false);}
 }
 Future<void> _refresh()async{if(!mounted)return;setState(()=>loading=true);error=null;await _load();}
 int _number(Map<String,dynamic> stats,String key)=>(stats[key] as num?)?.toInt()??0;
 Widget _card(BuildContext c,String name,Map<String,dynamic> stats,Color accent,IconData symbol){
  final labels={'messages':_t(c,'الرسائل','Messages'),'media':_t(c,'الوسائط','Media'),'drawings':_t(c,'الرسومات','Drawings'),'watch_sessions':_t(c,'جلسات المشاهدة','Watch sessions')};
  return Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:_p.withValues(alpha:.8),borderRadius:BorderRadius.circular(23),border:Border.all(color:accent.withValues(alpha:.25)),boxShadow:[BoxShadow(color:accent.withValues(alpha:.07),blurRadius:18,spreadRadius:1)]),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Row(children:[Container(width:42,height:42,decoration:BoxDecoration(color:accent.withValues(alpha:.16),borderRadius:BorderRadius.circular(14)),child:Icon(symbol,color:accent)),const SizedBox(width:10),Expanded(child:Text(name,style:TextStyle(color:accent,fontSize:17,fontWeight:FontWeight.w800))),Text(_t(c,'هذا الأسبوع','Weekly'),style:TextStyle(color:accent.withValues(alpha:.7),fontSize:10))]),
   const SizedBox(height:13),
   Wrap(spacing:8,runSpacing:8,children:labels.entries.map((entry)=>Container(width:MediaQuery.of(c).size.width*.36,padding:const EdgeInsets.symmetric(horizontal:12,vertical:10),decoration:BoxDecoration(color:accent.withValues(alpha:.08),borderRadius:BorderRadius.circular(14)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(entry.value,style:TextStyle(color:accent.withValues(alpha:.85),fontSize:11)),const SizedBox(height:5),Text(_number(stats,entry.key).toString(),style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:22))]))).toList())
  ]));
 }
 @override Widget build(BuildContext c){
  if(loading)return const Center(child:CircularProgressIndicator(color:_g));
  if(error!=null)return Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.cloud_off_outlined,color:_g,size:36),const SizedBox(height:10),Text(_t(c,'تعذر تحميل تقرير OURS. تحقق من اتصالك ثم أعد المحاولة.','Could not load OURS report. Check your connection and retry.'),style:const TextStyle(color:_l),textAlign:TextAlign.center),TextButton.icon(onPressed:_refresh,icon:const Icon(Icons.refresh),label:Text(_t(c,'إعادة المحاولة','Retry')))])));
  final n=Map<String,dynamic>.from(data?['naif'] as Map? ?? {}),z=Map<String,dynamic>.from(data?['zoi'] as Map? ?? {}),s=Map<String,dynamic>.from(data?['shared'] as Map? ?? {});
  final total=_number(s,'messages')>0?_number(s,'messages'):_number(n,'messages')+_number(z,'messages');
  return ListView(padding:const EdgeInsets.fromLTRB(16,16,16,28),children:[
   Container(padding:const EdgeInsets.all(21),decoration:BoxDecoration(gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFF6543A3),Color(0xFF2D2450),Color(0xFF173B4B)]),borderRadius:BorderRadius.circular(26),border:Border.all(color:_g.withValues(alpha:.3))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[const Icon(Icons.auto_awesome_rounded,color:_g,size:28),const Spacer(),IconButton(onPressed:_refresh,tooltip:_t(c,'تحديث','Refresh'),icon:const Icon(Icons.refresh,color:Colors.white))]),
    Text(_t(c,'تقرير OURS','OURS weekly report'),style:const TextStyle(color:Colors.white,fontSize:25,fontWeight:FontWeight.w900)),
    const SizedBox(height:5),Text(_t(c,'أسبوع مليء بالتفاصيل الصغيرة التي صنعت عالمكما.','A week of small moments that made your universe.'),style:const TextStyle(color:Colors.white70,height:1.5)),
    if(data?['week_start']!=null)Padding(padding:const EdgeInsets.only(top:12),child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:7),decoration:BoxDecoration(color:Colors.white.withValues(alpha:.10),borderRadius:BorderRadius.circular(20)),child:Text(data!['week_start'].toString()+' — '+data!['week_end'].toString(),style:const TextStyle(color:Colors.white,fontSize:11)))),
    const SizedBox(height:16),Row(children:[Expanded(child:_ReportStat(value:total,label:_t(c,'إجمالي الرسائل','Total messages'),accent:_g)),Expanded(child:_ReportStat(value:_number(s,'media'),label:_t(c,'الوسائط','Media'),accent:const Color(0xFF80E8FF))),Expanded(child:_ReportStat(value:_number(s,'drawings'),label:_t(c,'الرسومات','Drawings'),accent:const Color(0xFFFFC2DE)))]),
   ])),
   const SizedBox(height:16),_card(c,firstName,n,const Color(0xFF80E8FF),Icons.person_rounded),_card(c,secondName,z,const Color(0xFFFFC2DE),Icons.person_rounded),_card(c,_t(c,'نشاطكما المشترك','Shared activity'),s,_g,Icons.favorite_rounded),
   Text(_t(c,'يتجدد التقرير عند فتح الصفحة أو تحديثها. الأرقام مستمدة من نشاط الأسبوع المسجل.','The report refreshes when opened or refreshed. Numbers come from recorded weekly activity.'),textAlign:TextAlign.center,style:const TextStyle(color:_l,fontSize:11,height:1.5))
  ]);
 }
}
class _ReportStat extends StatelessWidget{final int value;final String label;final Color accent;const _ReportStat({required this.value,required this.label,required this.accent});@override Widget build(BuildContext c)=>Padding(padding:const EdgeInsets.symmetric(horizontal:3),child:Container(padding:const EdgeInsets.symmetric(vertical:10,horizontal:5),decoration:BoxDecoration(color:accent.withValues(alpha:.12),borderRadius:BorderRadius.circular(14)),child:Column(children:[Text(value.toString(),style:TextStyle(color:accent,fontSize:20,fontWeight:FontWeight.w900)),Text(label,maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:accent.withValues(alpha:.85),fontSize:9))])));}
class _Header extends StatelessWidget{final IconData icon;final String title,subtitle;const _Header({required this.icon,required this.title,required this.subtitle});@override Widget build(BuildContext c)=>Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:_p,borderRadius:BorderRadius.circular(18)),child:Row(children:[Icon(icon,color:_g,size:30),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)),Text(subtitle,style:const TextStyle(color:_l,fontSize:12))]))]));}
