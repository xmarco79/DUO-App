import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/ours_offline_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _profileBg = Color(0xFF10101C);
const _profilePanel = Color(0xFF211D30);
const _profileGold = Color(0xFFD9BC86);
const _profileLilac = Color(0xFFB9A2D5);

class OursProfilePage extends StatefulWidget {
  final String userId;
  const OursProfilePage({super.key, required this.userId});

  @override
  State<OursProfilePage> createState() => _OursProfilePageState();
}

class _OursProfilePageState extends State<OursProfilePage> {
  final _db = Supabase.instance.client;
  Map<String, dynamic>? _profile;
  bool _loading = true;
  String? _error;
  Timer? _profileOutboxTimer;
  bool _syncingProfileOutbox=false;

  @override
  void initState() {
    super.initState();
    _load();
    _profileOutboxTimer=Timer.periodic(const Duration(seconds:15),(_)=>_syncProfileOutbox());
  }

  String get _cacheKey => 'ours_profile_cache_${_db.auth.currentUser?.id ?? 'local'}_${widget.userId}';

  String get _outboxKey=>'ours_profile_outbox_${_db.auth.currentUser?.id??'local'}';

  Future<Map<String,dynamic>> _readProfileOutbox()async{
    try{
      final prefs=await SharedPreferences.getInstance();
      final raw=prefs.getString(_outboxKey);
      return raw==null?{}:Map<String,dynamic>.from(jsonDecode(raw) as Map);
    }catch(_){return {};}
  }

  Future<void> _saveProfileCache()async{
    try{
      if(_profile==null)return;
      final prefs=await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey,jsonEncode(_profile));
    }catch(_){}
  }

  Future<void> _queueProfilePatch(Map<String,dynamic> patch)async{
    final current=_db.auth.currentUser?.id;
    if(current==null||current!=widget.userId)return;
    final queued=await _readProfileOutbox();
    queued.addAll(patch);
    final prefs=await SharedPreferences.getInstance();
    await prefs.setString(_outboxKey,jsonEncode(queued));
    if(mounted)setState(()=>_profile?..addAll(patch));
    await _saveProfileCache();
    final ar=Localizations.localeOf(context).languageCode=='ar';
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content:Text(ar?'حُفظ التعديل على الجهاز وسيُزامن عند عودة الاتصال':'Saved on this device and will sync when connection returns'),
    ));
  }

  Future<void> _syncProfileOutbox()async{
    if(_syncingProfileOutbox||!mounted||!OursOfflineService.hasNetworkInterface.value)return;
    final current=_db.auth.currentUser?.id;
    if(current==null||current!=widget.userId)return;
    _syncingProfileOutbox=true;
    try{
      final patch=await _readProfileOutbox();
      if(patch.isEmpty)return;
      await _db.from('duo_profiles').update(patch).eq('user_id',widget.userId).timeout(const Duration(seconds:8));
      final prefs=await SharedPreferences.getInstance();
      await prefs.remove(_outboxKey);
    }catch(_){
      // Keep the queued patch intact; the next reconnect retry can safely reapply it.
    }finally{_syncingProfileOutbox=false;}
  }

  Future<void> _warmProfileAvatar()async{
    if(!OursOfflineService.hasNetworkInterface.value||_profile==null)return;
    final path=_profile?['avatar_path']?.toString()??'';
    if(path.isEmpty)return;
    try{
      final root=await getApplicationSupportDirectory();
      final dir=Directory('${root.path}/ours_profile_avatars');
      await dir.create(recursive:true);
      final safe=widget.userId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'),'_');
      final file=File('${dir.path}/${safe}_${path.split('/').last}');
      if(!await file.exists()||await file.length()==0){
        final url=_db.storage.from('ours-avatars').getPublicUrl(path);
        final client=HttpClient();
        try{
          final request=await client.getUrl(Uri.parse(url)).timeout(const Duration(seconds:8));
          final response=await request.close().timeout(const Duration(seconds:12));
          if(response.statusCode<200||response.statusCode>=300)return;
          final sink=file.openWrite();await response.pipe(sink);await sink.flush();await sink.close();
        }finally{client.close(force:true);}
      }
      if(await file.exists()&&await file.length()>0&&mounted){
        setState(()=>_profile?['local_avatar_path']=file.path);
        await _saveProfileCache();
      }
    }catch(_){}
  }

  Future<void> _load() async {
    var restored = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(_cacheKey);
      if (cached != null) {
        _profile = Map<String, dynamic>.from(jsonDecode(cached) as Map);
        _profile!.addAll(await _readProfileOutbox());
        restored = true;
        if (mounted) setState(() => _loading = false);
      }
    } catch (_) {}

    if (!OursOfflineService.hasNetworkInterface.value) {
      if (mounted) setState(() {
        _error = restored ? null : 'offline-cache-missing';
        _loading = false;
      });
      return;
    }

    try {
      final row = await _db
          .from('duo_profiles')
          .select('user_id, username, display_name, avatar_path, bio, created_at, birth_date, show_age')
          .eq('user_id', widget.userId)
          .maybeSingle()
          .timeout(const Duration(seconds: 8));
      final queuedPatch=await _readProfileOutbox();
      if (!mounted) return;
      setState(() {
        _profile = row == null ? null : Map<String, dynamic>.from(row);
        _profile?.addAll(queuedPatch);
        _error = null;
        _loading = false;
      });
      if (_profile != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_cacheKey, jsonEncode(_profile));
        unawaited(_warmProfileAvatar());
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = restored ? null : error.toString();
        _loading = false;
      });
    }
  }

  int _age(DateTime birthDate) {
    final today = DateTime.now();
    var value = today.year - birthDate.year;
    if (today.month < birthDate.month ||
        (today.month == birthDate.month && today.day < birthDate.day)) {
      value--;
    }
    return value;
  }

  Future<void> _editBirthday() async {
    final current = DateTime.tryParse(_profile?['birth_date']?.toString() ?? '');
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime(2008, 1, 1),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      helpText: Localizations.localeOf(context).languageCode == 'ar'
          ? 'اختر تاريخ الميلاد'
          : 'Choose birthday',
    );
    if (picked == null) return;
    final value=DateFormat('yyyy-MM-dd').format(picked);
    try{
      if(!OursOfflineService.hasNetworkInterface.value){
        await _queueProfilePatch({'birth_date':value});
        return;
      }
      await _db.from('duo_profiles').update({'birth_date':value}).eq('user_id',widget.userId).timeout(const Duration(seconds:8));
      if(mounted)setState(()=>_profile?['birth_date']=value);
      await _saveProfileCache();
    }catch(_){
      await _queueProfilePatch({'birth_date':value});
    }
  }

  Future<void> _toggleAgeVisibility(bool value) async {
    try{
      if(!OursOfflineService.hasNetworkInterface.value){
        await _queueProfilePatch({'show_age':value});
        return;
      }
      await _db.from('duo_profiles').update({'show_age':value}).eq('user_id',widget.userId).timeout(const Duration(seconds:8));
      if(mounted)setState(()=>_profile?['show_age']=value);
      await _saveProfileCache();
    }catch(_){
      await _queueProfilePatch({'show_age':value});
    }
  }

  @override
  void dispose(){_profileOutboxTimer?.cancel();super.dispose();}

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final name = (_profile?['display_name']?.toString().trim().isNotEmpty == true)
        ? _profile!['display_name'].toString()
        : (_profile?['username']?.toString() ?? 'OURS');
    final username = _profile?['username']?.toString() ?? '';
    final bio = _profile?['bio']?.toString().trim() ?? '';
    final avatarPath = _profile?['avatar_path']?.toString();
    final birthDate = DateTime.tryParse(_profile?['birth_date']?.toString() ?? '');
    final showAge = _profile?['show_age'] == true;
    final isOwnProfile = _db.auth.currentUser?.id == widget.userId;
    final avatarUrl = avatarPath == null || avatarPath.isEmpty
        ? null
        : _db.storage.from('ours-avatars').getPublicUrl(avatarPath);
    final localAvatarPath=_profile?['local_avatar_path']?.toString();
    final ImageProvider<Object>? localAvatar=localAvatarPath!=null&&File(localAvatarPath).existsSync()?FileImage(File(localAvatarPath)):null;
    final ImageProvider<Object>? avatarImage=localAvatar??(OursOfflineService.hasNetworkInterface.value&&avatarUrl!=null?NetworkImage(avatarUrl):null);

    return Scaffold(
      backgroundColor: _profileBg,
      appBar: AppBar(
        backgroundColor: _profileBg,
        title: Text(ar ? 'الملف الشخصي' : 'Profile',
            style: const TextStyle(color: _profileGold)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _profileGold))
          : _error != null
              ? Center(
                  child: Text(
                    ar ? 'تعذر تحميل الملف الشخصي' : 'Could not load profile',
                    style: const TextStyle(color: _profileLilac),
                  ),
                )
              : _profile == null
                  ? Center(
                      child: Text(
                        ar ? 'الحساب غير متاح' : 'Profile unavailable',
                        style: const TextStyle(color: _profileLilac),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(22),
                      children: [
                        const SizedBox(height: 24),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [_profileGold, _profileLilac, Color(0xFF6D5B91)],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: _profileGold.withValues(alpha: .16),
                                  blurRadius: 30,
                                  spreadRadius: 3,
                                ),
                              ],
                            ),
                            child: CircleAvatar(
                              radius: 58,
                              backgroundColor: _profilePanel,
                              backgroundImage: avatarImage,
                              child: avatarImage == null
                                  ? Text(
                                      name.isEmpty ? 'O' : name.substring(0, 1).toUpperCase(),
                                      style: const TextStyle(
                                        color: _profileGold,
                                        fontSize: 38,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Center(
                          child: Text(name,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 25,
                                  fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(height: 5),
                        Center(
                          child: Text('@$username',
                              style: const TextStyle(
                                  color: _profileLilac, fontSize: 14)),
                        ),
                        const SizedBox(height: 28),
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: _profilePanel,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: _profileGold.withValues(alpha: .18)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(ar ? 'نبذة' : 'About',
                                  style: const TextStyle(
                                      color: _profileGold,
                                      fontWeight: FontWeight.w700)),
                              const SizedBox(height: 10),
                              Text(
                                bio.isEmpty
                                    ? (ar ? 'لم تُضف نبذة بعد.' : 'No bio added yet.')
                                    : bio,
                                style: const TextStyle(
                                    color: Colors.white, height: 1.7),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (birthDate != null || isOwnProfile)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _profilePanel,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: _profileGold.withValues(alpha: .16)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  const Icon(Icons.cake_outlined, color: _profileGold),
                                  const SizedBox(width: 10),
                                  Expanded(child: Text(ar ? 'عيد الميلاد' : 'Birthday',
                                      style: const TextStyle(color: _profileGold, fontWeight: FontWeight.w700))),
                                  if (birthDate != null)
                                    Text((ar ? '${birthDate.day} ${const ['يناير','فبراير','مارس','أبريل','مايو','يونيو','يوليو','أغسطس','سبتمبر','أكتوبر','نوفمبر','ديسمبر'][birthDate.month - 1]}' : DateFormat('MMMM d').format(birthDate)), style: const TextStyle(color: Colors.white)),
                                ]),
                                if (showAge && birthDate != null) ...[
                                  const SizedBox(height: 8),
                                  Text(ar ? 'العمر: ${_age(birthDate)} سنة' : 'Age: ${_age(birthDate)}',
                                      style: const TextStyle(color: _profileLilac, fontSize: 12)),
                                ],
                                if (isOwnProfile) ...[
                                  const SizedBox(height: 10),
                                  Align(alignment: AlignmentDirectional.centerStart,
                                    child: TextButton.icon(
                                      onPressed: _editBirthday,
                                      icon: const Icon(Icons.edit_calendar_outlined),
                                      label: Text(birthDate == null
                                          ? (ar ? 'إضافة تاريخ الميلاد' : 'Add birthday')
                                          : (ar ? 'تعديل تاريخ الميلاد' : 'Edit birthday')),
                                    )),
                                  SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    value: showAge,
                                    activeColor: _profileGold,
                                    title: Text(ar ? 'إظهار عمري للطرف الآخر' : 'Show my age to my partner',
                                        style: const TextStyle(color: Colors.white, fontSize: 13)),
                                    subtitle: Text(ar ? 'يمكنك إخفاء العمر مع إبقاء يوم وشهر الميلاد ظاهرين'
                                        : 'Hide your age while keeping your birthday visible',
                                        style: const TextStyle(color: _profileLilac, fontSize: 11)),
                                    onChanged: _toggleAgeVisibility,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _profilePanel.withValues(alpha: .65),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.lock_outline, color: _profileGold),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  ar
                                      ? 'حساب ضمن عالم OURS الخاص'
                                      : 'A member of the private OURS universe',
                                  style: const TextStyle(
                                      color: _profileLilac, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
    );
  }
}
