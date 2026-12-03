import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/ours_offline_service.dart';

const _studioNavy = Color(0xFF10101C);
const _studioPanel = Color(0xFF211B31);
const _studioPurple = Color(0xFF34264B);
const _studioLavender = Color(0xFFB9A2D5);
const _studioGold = Color(0xFFD9BC86);

String _studioText(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

class OursStudioHomePage extends StatefulWidget {
  final String spaceId;
  const OursStudioHomePage({super.key, required this.spaceId});

  @override
  State<OursStudioHomePage> createState() => _OursStudioHomePageState();
}

class _OursStudioHomePageState extends State<OursStudioHomePage> {
  final _db = Supabase.instance.client;
  final _search = TextEditingController();
  String _scope = 'personal';
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _artworks = [];
  RealtimeChannel? _channel;

  String get _cacheKey =>
      'ours_studio_artworks_${_db.auth.currentUser!.id}_${widget.spaceId}_$_scope';

  @override
  void initState() {
    super.initState();
    _load();
    _channel = _db
        .channel('ours-studio-artworks-${widget.spaceId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'ours_studio_artworks',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'space_id',
            value: widget.spaceId,
          ),
          callback: (_) => _load(silent: true),
        )
      ..subscribe();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) setState(() { _loading = true; _error = null; });
    final prefs = await SharedPreferences.getInstance();
    try {
      final pendingKey = 'ours_studio_pending_${_db.auth.currentUser!.id}';
      if (OursOfflineService.hasNetworkInterface.value) {
        final pending = prefs.getStringList(pendingKey) ?? [];
        final remaining = <String>[];
        for (final encoded in pending) {
          try {
            await _db.from('ours_studio_artworks').upsert(Map<String, dynamic>.from(jsonDecode(encoded) as Map));
          } catch (_) { remaining.add(encoded); }
        }
        if (remaining.isEmpty) { await prefs.remove(pendingKey); }
        else { await prefs.setStringList(pendingKey, remaining); }
      }
      final raw = prefs.getString(_cacheKey);
      if (raw != null) {
        final cached = (jsonDecode(raw) as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        if (mounted && !OursOfflineService.hasNetworkInterface.value) {
          final pending = prefs.getStringList('ours_studio_pending_${_db.auth.currentUser!.id}') ?? [];
          final merged = <String, Map<String, dynamic>>{
            for (final row in cached) row['id'].toString(): row,
          };
          for (final encoded in pending) {
            try {
              final row = Map<String, dynamic>.from(jsonDecode(encoded) as Map);
              if (row['space_id'] == widget.spaceId && row['scope'] == _scope) merged[row['id'].toString()] = row;
            } catch (_) {}
          }
          setState(() { _artworks = merged.values.toList(); _loading = false; });
          return;
        }
        if (mounted && _artworks.isEmpty) setState(() => _artworks = cached);
      }
    } catch (_) {}

    if (!OursOfflineService.hasNetworkInterface.value) {
      try {
        final pending = prefs.getStringList('ours_studio_pending_${_db.auth.currentUser!.id}') ?? [];
        final local = <String, Map<String, dynamic>>{
          for (final row in _artworks) row['id'].toString(): row,
        };
        for (final encoded in pending) {
          final row = Map<String, dynamic>.from(jsonDecode(encoded) as Map);
          if (row['space_id'] == widget.spaceId && row['scope'] == _scope) local[row['id'].toString()] = row;
        }
        if (mounted) setState(() { _artworks = local.values.toList(); _loading = false; });
      } catch (_) { if (mounted) setState(() => _loading = false); }
      return;
    }

    try {
      final result = await _db
          .from('ours_studio_artworks')
          .select()
          .eq('space_id', widget.spaceId)
          .eq('scope', _scope)
          .order('updated_at', ascending: false)
          .timeout(const Duration(seconds: 10));
      final rows = List<Map<String, dynamic>>.from(result);
      if (!mounted) return;
      setState(() { _artworks = rows; _loading = false; _error = null; });
      await prefs.setString(_cacheKey, jsonEncode(rows));
    } catch (e) {
      if (mounted) setState(() {
        _loading = false;
        _error = _artworks.isEmpty ? e.toString() : null;
      });
    }
  }

  Future<void> _openEditor({Map<String, dynamic>? artwork}) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => OursStudioEditorPage(
        spaceId: widget.spaceId,
        scope: _scope,
        artwork: artwork,
        onSaved: () => _load(silent: true),
      ),
    ));
    if (mounted) _load(silent: true);
  }

  Future<void> _delete(Map<String, dynamic> artwork) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _studioPanel,
        title: Text(_studioText(context, 'حذف العمل؟', 'Delete artwork?')),
        content: Text(_studioText(context, 'لا يمكن التراجع عن حذف هذا العمل.', 'This artwork cannot be restored after deletion.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_studioText(context, 'إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_studioText(context, 'حذف', 'Delete'))),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await _db.from('ours_studio_artworks').delete().eq('id', artwork['id']);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_studioText(context, 'تعذر حذف العمل: $e', 'Could not delete artwork: $e'))),
      );
    }
  }

  @override
  void dispose() {
    _search.dispose();
    if (_channel != null) _db.removeChannel(_channel!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final filtered = _artworks.where((a) =>
      (a['title'] ?? '').toString().toLowerCase().contains(query)).toList();
    return Container(
      color: _studioNavy,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topRight, end: Alignment.bottomLeft,
                colors: [Color(0xFF59417A), Color(0xFF29213D), Color(0xFF142E3A)],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _studioGold.withValues(alpha: .32)),
              boxShadow: [BoxShadow(color: _studioGold.withValues(alpha: .07), blurRadius: 24)],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 46, height: 46,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .10), borderRadius: BorderRadius.circular(15)),
                  child: const Icon(Icons.palette_rounded, color: _studioGold, size: 26)),
                const Spacer(),
                const Icon(Icons.auto_awesome, color: _studioGold, size: 19),
              ]),
              const SizedBox(height: 13),
              Text(_studioText(context, 'مرسمنا', 'OURS STUDIO'),
                style: const TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w900, letterSpacing: .5)),
              const SizedBox(height: 5),
              Text(_studioText(context,
                'استوديو إبداعي لكما؛ ارسم، لوّن، رتّب طبقاتك، واحتفظ بكل فكرة في مشروع مستقل.',
                'A creative studio for two. Sketch, paint, organize layers, and keep every idea as its own project.'),
                style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.6)),
              const SizedBox(height: 15),
              Row(children: [
                Expanded(child: _metric(Icons.image_outlined, '${_artworks.length}', _studioText(context, 'مشروع', 'Projects'))),
                const SizedBox(width: 8),
                Expanded(child: _metric(Icons.layers_outlined, '∞', _studioText(context, 'طبقات', 'Layers'))),
                const SizedBox(width: 8),
                Expanded(child: _metric(Icons.cloud_sync_outlined, '2', _studioText(context, 'مبدعان', 'Artists'))),
              ]),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(child: SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'personal', label: Text(_studioText(context, 'أعمالي', 'My art'))),
                ButtonSegment(value: 'shared', label: Text(_studioText(context, 'أعمالنا', 'Shared art'))),
              ],
              selected: {_scope},
              onSelectionChanged: (v) { setState(() { _scope = v.first; _loading = true; }); _load(); },
              style: ButtonStyle(
                foregroundColor: WidgetStateProperty.all(Colors.white),
                backgroundColor: WidgetStateProperty.resolveWith((s) =>
                  s.contains(WidgetState.selected) ? _studioPurple : _studioPanel),
              ),
            )),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              onPressed: () => _load(),
              tooltip: _studioText(context, 'تحديث', 'Refresh'),
              icon: const Icon(Icons.refresh_rounded, color: _studioGold),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: _studioText(context, 'ابحث في أعمالك...', 'Search your artwork...'),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty ? null : IconButton(
                onPressed: () { _search.clear(); setState(() {}); },
                icon: const Icon(Icons.close_rounded)),
              filled: true, fillColor: _studioPanel,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(
          child: _loading && _artworks.isEmpty
            ? const Center(child: CircularProgressIndicator(color: _studioGold))
            : _error != null && _artworks.isEmpty
              ? _emptyState(Icons.cloud_off_rounded,
                  _studioText(context, 'تعذر تحميل الأعمال', 'Could not load artwork'),
                  _studioText(context, 'تحقق من الاتصال ثم حاول مجددًا.', 'Check your connection and try again.'),
                  action: TextButton(onPressed: _load, child: Text(_studioText(context, 'إعادة المحاولة', 'Retry'))))
              : filtered.isEmpty
                ? _emptyState(Icons.draw_outlined,
                    _studioText(context, 'مساحتك جاهزة لأول لوحة', 'Your first canvas is waiting'),
                    _studioText(context, 'ابدأ برسم جديد، وستجد أعمالك هنا لاحقًا.', 'Start a new drawing. Your projects will appear here.'))
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .78),
                    itemCount: filtered.length,
                    itemBuilder: (context, i) {
                      final item = filtered[i];
                      final doc = Map<String, dynamic>.from(item['document'] as Map? ?? {});
                      final bg = Color((doc['background'] as num?)?.toInt() ?? 0xFFFAFAF7);
                      final layers = (doc['layers'] as List?)?.length ?? 0;
                      return InkWell(
                        onTap: () => _openEditor(artwork: item),
                        onLongPress: () => _delete(item),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          decoration: BoxDecoration(color: _studioPanel, borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: _studioLavender.withValues(alpha: .14))),
                          clipBehavior: Clip.antiAlias,
                          child: Column(children: [
                            Expanded(child: Container(
                              width: double.infinity, color: bg,
                              child: Stack(children: [
                                Positioned.fill(child: CustomPaint(painter: _StudioThumbnailPainter(doc))),
                                PositionedDirectional(top: 8, end: 8, child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: .48), borderRadius: BorderRadius.circular(20)),
                                  child: Text('$layers ${_studioText(context, 'طبقة', 'layers')}', style: const TextStyle(color: Colors.white, fontSize: 9)))),
                                PositionedDirectional(bottom: 8, start: 8, child: Icon(Icons.open_in_full_rounded, color: Colors.black.withValues(alpha: .55), size: 17)),
                              ]),
                            )),
                            Padding(padding: const EdgeInsets.fromLTRB(10, 9, 10, 10), child: Row(children: [
                              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text((item['title'] ?? _studioText(context, 'رسم بدون عنوان', 'Untitled')).toString(),
                                  maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                                const SizedBox(height: 3),
                                Text(_formatStudioDate(item['updated_at']?.toString()),
                                  style: const TextStyle(color: _studioLavender, fontSize: 9)),
                              ])),
                              IconButton(onPressed: () => _delete(item), icon: const Icon(Icons.more_vert_rounded, color: _studioLavender, size: 19)),
                            ])),
                          ]),
                        ),
                      );
                    },
                  ),
        ),
        SafeArea(top: false, child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: SizedBox(width: double.infinity, height: 52,
            child: FilledButton.icon(
              onPressed: () => _openEditor(),
              icon: const Icon(Icons.add_rounded),
              label: Text(_studioText(context, 'إنشاء لوحة جديدة', 'Create new canvas')),
              style: FilledButton.styleFrom(backgroundColor: _studioGold, foregroundColor: _studioNavy),
            ),
          ),
        )),
      ]),
    );
  }

  Widget _metric(IconData icon, String value, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .07), borderRadius: BorderRadius.circular(13)),
    child: Row(children: [Icon(icon, color: _studioGold, size: 15), const SizedBox(width: 6),
      Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
      const SizedBox(width: 5), Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: _studioLavender, fontSize: 8.5)))]),
  );

  Widget _emptyState(IconData icon, String title, String subtitle, {Widget? action}) =>
    Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: _studioGold, size: 42), const SizedBox(height: 13),
      Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
      const SizedBox(height: 6), Text(subtitle, textAlign: TextAlign.center,
        style: const TextStyle(color: _studioLavender, fontSize: 11, height: 1.5)),
      if (action != null) action,
    ])));

  String _formatStudioDate(String? value) {
    final date = DateTime.tryParse(value ?? '')?.toLocal();
    if (date == null) return _studioText(context, 'الآن', 'Just now');
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}

class OursStudioEditorPage extends StatefulWidget {
  final String spaceId;
  final String scope;
  final Map<String, dynamic>? artwork;
  final VoidCallback? onSaved;
  const OursStudioEditorPage({super.key, required this.spaceId, required this.scope, this.artwork, this.onSaved});

  @override
  State<OursStudioEditorPage> createState() => _OursStudioEditorPageState();
}

class _OursStudioEditorPageState extends State<OursStudioEditorPage> {
  final _db = Supabase.instance.client;
  final _repaintKey = GlobalKey();
  final _title = TextEditingController();
  final _transform = TransformationController();
  final List<Map<String, dynamic>> _undo = [];
  final List<Map<String, dynamic>> _redo = [];
  late List<Map<String, dynamic>> _layers;
  String? _id;
  String? _ownerId;
  int _activeLayer = 0;
  String _tool = 'brush';
  String _brush = 'smooth';
  Color _color = const Color(0xFF34264B);
  Color _background = const Color(0xFFFAFAF7);
  double _size = 8;
  double _opacity = 1;
  bool _showGrid = false;
  bool _saving = false;
  bool _dirty = false;
  bool _showLayers = false;
  bool _isArabic = true;
  String _canvasPreset = 'portrait';
  Offset? _shapeStart;
  List<Offset> _activePoints = [];
  Size _canvasSize = const Size(1200, 1600);
  Timer? _saveTimer;
  RealtimeChannel? _artworkChannel;
  String? _lastSavedUpdatedAt;
  Map<String, dynamic>? _pendingRemoteDocument;

  String get _localKey => 'ours_studio_document_${_db.auth.currentUser!.id}_${widget.spaceId}_${_id ?? 'new'}';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isArabic = Localizations.localeOf(context).languageCode == 'ar';
  }

  @override
  void initState() {
    super.initState();
    final item = widget.artwork;
    _id = item?['id']?.toString();
    _ownerId = item?['owner_id']?.toString();
    _dirty = item == null;
    _title.text = (item?['title'] ?? '').toString();
    final doc = Map<String, dynamic>.from(item?['document'] as Map? ?? {});
    _background = Color((doc['background'] as num?)?.toInt() ?? 0xFFFAFAF7);
    _showGrid = doc['grid'] == true;
    _canvasPreset = (doc['canvasPreset'] ?? 'portrait').toString();
    final rawLayers = doc['layers'] as List?;
    _layers = rawLayers == null || rawLayers.isEmpty
      ? [_newLayer('Layer 1')]
      : rawLayers.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    _activeLayer = (_layers.length - 1).clamp(0, 99).toInt();
    _restoreLocal();
    _listenSharedArtwork();
  }

  String _studioTextStatic(String ar, String en) => _isArabic ? ar : en;

  Map<String, dynamic> _newLayer(String name) => {
    'id': DateTime.now().microsecondsSinceEpoch.toString(),
    'name': name, 'visible': true, 'opacity': 1.0, 'strokes': <Map<String, dynamic>>[],
  };

  Future<void> _restoreLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_localKey);
      if (raw != null && widget.artwork == null) {
        final doc = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        final layers = (doc['layers'] as List?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        if (layers != null && mounted) setState(() { _layers = layers; _background = Color((doc['background'] as num?)?.toInt() ?? _background.toARGB32()); });
      }
    } catch (_) {}
  }

  Map<String, dynamic> _snapshot() => {
    'background': _background.toARGB32(), 'grid': _showGrid, 'canvasPreset': _canvasPreset,
    'layers': _layers.map((layer) => {
      'id': layer['id'], 'name': layer['name'], 'visible': layer['visible'],
      'opacity': layer['opacity'], 'strokes': (layer['strokes'] as List).map((s) => Map<String, dynamic>.from(s as Map)).toList(),
    }).toList(),
  };

  void _markDirty() {
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 900), () => _save(silent: true));
  }

  void _pushUndo() {
    _undo.add(_snapshot());
    if (_undo.length > 60) _undo.removeAt(0);
    _redo.clear();
  }

  void _restoreSnapshot(Map<String, dynamic> doc) {
    setState(() {
      _background = Color((doc['background'] as num?)?.toInt() ?? _background.toARGB32());
      _showGrid = doc['grid'] == true;
      _canvasPreset = (doc['canvasPreset'] ?? 'portrait').toString();
      _layers = (doc['layers'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      _activeLayer = _activeLayer.clamp(0, _layers.length - 1).toInt();
    });
    _markDirty();
  }

  void _undoAction() {
    if (_undo.isEmpty) return;
    _redo.add(_snapshot());
    _restoreSnapshot(_undo.removeLast());
  }

  void _redoAction() {
    if (_redo.isEmpty) return;
    _undo.add(_snapshot());
    _restoreSnapshot(_redo.removeLast());
  }

  double get _canvasAspectRatio => _canvasPreset == 'square' ? 1.0 : _canvasPreset == 'landscape' ? 4 / 3 : 3 / 4;

  void _duplicateLayer() {
    _pushUndo();
    final copy = Map<String, dynamic>.from(jsonDecode(jsonEncode(_layers[_activeLayer])) as Map);
    copy['id'] = DateTime.now().microsecondsSinceEpoch.toString();
    copy['name'] = _studioTextStatic('${copy['name']} نسخة', '${copy['name']} copy');
    setState(() { _layers.insert(_activeLayer + 1, copy); _activeLayer++; _showLayers = true; });
    _markDirty();
  }

  Future<void> _renameLayer(int index) async {
    final controller = TextEditingController(text: _layers[index]['name'].toString());
    final value = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: _studioPanel,
      title: Text(_studioText(context, 'تسمية الطبقة', 'Rename layer')),
      content: TextField(controller: controller, autofocus: true, maxLength: 28),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_studioText(context, 'إلغاء', 'Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: Text(_studioText(context, 'حفظ', 'Save'))),
      ],
    ));
    controller.dispose();
    if (value != null && value.isNotEmpty) {
      _pushUndo();
      setState(() => _layers[index]['name'] = value);
      _markDirty();
    }
  }

  Future<void> _chooseCanvasPreset() async {
    final value = await showModalBottomSheet<String>(context: context, backgroundColor: _studioPanel,
      builder: (ctx) => SafeArea(child: Padding(padding: const EdgeInsets.all(18), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(_studioText(context, 'أبعاد اللوحة', 'Canvas proportions'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 14),
        for (final item in [('portrait','عمودي 3:4','Portrait 3:4'),('square','مربع 1:1','Square 1:1'),('landscape','أفقي 4:3','Landscape 4:3')])
          ListTile(
            leading: Icon(item.$1 == 'square' ? Icons.crop_square_rounded : item.$1 == 'landscape' ? Icons.crop_landscape_rounded : Icons.crop_portrait_rounded, color: _studioGold),
            title: Text(_studioText(context, item.$2, item.$3), style: const TextStyle(color: Colors.white)),
            trailing: _canvasPreset == item.$1 ? const Icon(Icons.check_circle, color: _studioGold) : null,
            onTap: () => Navigator.pop(ctx, item.$1),
          ),
      ]))));
    if (value != null && value != _canvasPreset) {
      _pushUndo();
      setState(() => _canvasPreset = value);
      _markDirty();
    }
  }

  void _addLayer() {
    _pushUndo();
    setState(() { _layers.add(_newLayer(_studioTextStatic('طبقة ${_layers.length + 1}', 'Layer ${_layers.length + 1}'))); _activeLayer = _layers.length - 1; _showLayers = true; });
    _markDirty();
  }

  void _deleteLayer() {
    if (_layers.length <= 1) return;
    _pushUndo();
    setState(() { _layers.removeAt(_activeLayer); _activeLayer = (_activeLayer - 1).clamp(0, _layers.length - 1).toInt(); });
    _markDirty();
  }

  void _moveLayer(int from, int to) {
    if (to < 0 || to >= _layers.length) return;
    _pushUndo();
    setState(() { final adjusted = to > from ? to - 1 : to; final item = _layers.removeAt(from); _layers.insert(adjusted, item); _activeLayer = adjusted; });
    _markDirty();
  }

  void _addStroke(List<Offset> points) {
    if (points.isEmpty) return;
    _pushUndo();
    final stroke = <String, dynamic>{
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'points': points.map((p) => {'x': p.dx, 'y': p.dy}).toList(),
      'color': _color.toARGB32(), 'size': _size, 'opacity': _opacity,
      'mode': _tool == 'eraser' ? 'erase' : _tool == 'marker' ? 'marker' : _tool,
      'brush': _brush,
    };
    final strokes = List<Map<String, dynamic>>.from(_layers[_activeLayer]['strokes'] as List);
    strokes.add(stroke);
    setState(() { _layers[_activeLayer]['strokes'] = strokes; _activePoints = []; _shapeStart = null; });
    _markDirty();
  }

  Offset _toCanvas(Offset local) => Offset(
    (local.dx / _canvasSize.width).clamp(0.0, 1.0).toDouble(),
    (local.dy / _canvasSize.height).clamp(0.0, 1.0).toDouble(),
  );

  List<Offset> _makeShape(Offset a, Offset b) {
    final left = math.min(a.dx, b.dx), right = math.max(a.dx, b.dx);
    final top = math.min(a.dy, b.dy), bottom = math.max(a.dy, b.dy);
    if (_tool == 'line') return [a, b];
    if (_tool == 'ellipse') {
      final center = Offset((left + right) / 2, (top + bottom) / 2);
      return List.generate(65, (i) {
        final angle = i * math.pi * 2 / 64;
        return Offset(center.dx + (right-left)/2 * math.cos(angle), center.dy + (bottom-top)/2 * math.sin(angle));
      });
    }
    return [Offset(left,top), Offset(right,top), Offset(right,bottom), Offset(left,bottom), Offset(left,top)];
  }

  void _listenSharedArtwork() {
    if (widget.scope != 'shared' || _id == null || _artworkChannel != null) return;
    _artworkChannel = _db
        .channel('ours-studio-document-live-$_id')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'ours_studio_artworks',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'id', value: _id),
          callback: (payload) {
            final row = Map<String, dynamic>.from(payload.newRecord);
            final updatedAt = row['updated_at']?.toString();
            if (!mounted || updatedAt == _lastSavedUpdatedAt) return;
            final remote = Map<String, dynamic>.from(row['document'] as Map? ?? {});
            if (_dirty) {
              _pendingRemoteDocument = remote;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(_studioText(context,
                  'وصلت تعديلات من الطرف الآخر؛ سيتم دمج خطوطكما عند الحفظ',
                  'Your partner made changes; both sets of strokes will merge on save'))),
              );
              return;
            }
            _applyArtworkDocument(remote, row['title']?.toString());
            _lastSavedUpdatedAt = updatedAt;
          },
        )
      ..subscribe();
  }

  void _applyArtworkDocument(Map<String, dynamic> document, [String? title]) {
    final layers = (document['layers'] as List?)
        ?.map((e) => Map<String, dynamic>.from(e as Map))
        .toList() ?? [];
    setState(() {
      if (title != null) _title.text = title;
      _background = Color((document['background'] as num?)?.toInt() ?? _background.toARGB32());
      _showGrid = document['grid'] == true;
      _canvasPreset = (document['canvasPreset'] ?? 'portrait').toString();
      _layers = layers.isEmpty ? [_newLayer('Layer 1')] : layers;
      _activeLayer = (_layers.length - 1).clamp(0, _layers.length - 1).toInt();
      _activePoints = [];
      _dirty = false;
      _undo.clear();
      _redo.clear();
    });
  }

  Map<String, dynamic> _mergeSharedDocuments(
    Map<String, dynamic> remote,
    Map<String, dynamic> local,
  ) {
    final remoteLayers = (remote['layers'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final localLayers = (local['layers'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final merged = <Map<String, dynamic>>[];
    for (final remoteLayer in remoteLayers) {
      final localIndex = localLayers.indexWhere((layer) => layer['id'].toString() == remoteLayer['id'].toString());
      if (localIndex < 0) {
        merged.add(remoteLayer);
        continue;
      }
      final localLayer = localLayers[localIndex];
      final strokes = <String, Map<String, dynamic>>{};
      for (final raw in (remoteLayer['strokes'] as List? ?? [])) {
        final stroke = Map<String, dynamic>.from(raw as Map);
        strokes[stroke['id']?.toString() ?? jsonEncode(stroke)] = stroke;
      }
      for (final raw in (localLayer['strokes'] as List? ?? [])) {
        final stroke = Map<String, dynamic>.from(raw as Map);
        strokes[stroke['id']?.toString() ?? jsonEncode(stroke)] = stroke;
      }
      merged.add({...remoteLayer, ...localLayer, 'strokes': strokes.values.toList()});
      localLayers.removeAt(localIndex);
    }
    merged.addAll(localLayers);
    return {...remote, ...local, 'layers': merged};
  }

  Future<void> _save({bool silent = false}) async {
    if (_saving || (!_dirty && _id != null)) return;
    _saving = true;
    var document = _snapshot();
    if (widget.scope == 'shared' && _pendingRemoteDocument != null) {
      document = _mergeSharedDocuments(_pendingRemoteDocument!, document);
      _pendingRemoteDocument = null;
      _applyArtworkDocument(document, _title.text);
    }
    final id = _id ?? _newUuid();
    final now = DateTime.now().toUtc().toIso8601String();
    _lastSavedUpdatedAt = now;
    final row = <String, dynamic>{
      'id': id, 'space_id': widget.spaceId, 'owner_id': _ownerId ?? _db.auth.currentUser!.id,
      'scope': widget.scope, 'title': _title.text.trim().isEmpty ? _studioTextStatic('رسم بدون عنوان', 'Untitled artwork') : _title.text.trim(),
      'document': document, 'updated_at': now,
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ours_studio_document_${_db.auth.currentUser!.id}_${widget.spaceId}_$id', jsonEncode(document));
      if (OursOfflineService.hasNetworkInterface.value) {
        await _db.from('ours_studio_artworks').upsert(row).timeout(const Duration(seconds: 10));
      } else {
        final pending = prefs.getStringList('ours_studio_pending_${_db.auth.currentUser!.id}') ?? [];
        pending.removeWhere((e) => jsonDecode(e)['id'] == id);
        pending.add(jsonEncode(row));
        await prefs.setStringList('ours_studio_pending_${_db.auth.currentUser!.id}', pending);
      }
      _id = id;
      _ownerId ??= _db.auth.currentUser!.id;
      _dirty = false;
      _listenSharedArtwork();
      if (!silent) widget.onSaved?.call();
      if (mounted && !silent) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_studioText(context, 'تم حفظ العمل', 'Artwork saved'))),
      );
    } catch (e) {
      final prefs = await SharedPreferences.getInstance();
      final pending = prefs.getStringList('ours_studio_pending_${_db.auth.currentUser!.id}') ?? [];
      pending.removeWhere((entry) { try { return jsonDecode(entry)['id'] == id; } catch (_) { return false; } });
      pending.add(jsonEncode(row));
      await prefs.setStringList('ours_studio_pending_${_db.auth.currentUser!.id}', pending);
      _id = id;
      _ownerId ??= _db.auth.currentUser!.id;
      _dirty = false;
      if (mounted && !silent) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_studioText(context, 'حُفظ العمل محليًا وسيُزامن عند عودة الاتصال', 'Saved locally; it will sync when you are back online'))),
      );
    } finally {
      _saving = false;
      if (mounted) setState(() {});
    }
  }

  String _newUuid() {
    final random = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64; bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0,8)}-${hex.substring(8,12)}-${hex.substring(12,16)}-${hex.substring(16,20)}-${hex.substring(20)}';
  }

  Future<void> _exportPng() async {
    try {
      await _save(silent: true);
      final boundary = _repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/OURS-${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      await Share.shareXFiles([XFile(file.path)], text: _studioText(context, 'لوحة من مرسمنا', 'Artwork from OURS Studio'));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _rename() async {
    final controller = TextEditingController(text: _title.text);
    final value = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: _studioPanel,
      title: Text(_studioText(context, 'اسم اللوحة', 'Canvas title')),
      content: TextField(controller: controller, autofocus: true, maxLength: 48,
        decoration: InputDecoration(hintText: _studioText(context, 'اكتب اسمًا مميزًا', 'Give it a name'))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_studioText(context, 'إلغاء', 'Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: Text(_studioText(context, 'حفظ', 'Save'))),
      ],
    ));
    controller.dispose();
    if (value != null) { _title.text = value; _markDirty(); await _save(); }
  }

  Future<void> _chooseBackground() async {
    const colors = [Color(0xFFFAFAF7), Colors.white, Color(0xFFF2EBDD), Color(0xFF171522), Color(0xFF202838), Color(0xFF10101C), Color(0xFFE8DCCB), Color(0xFFD8E8E5), Color(0xFFE6DDF1)];
    final value = await showModalBottomSheet<Color>(context: context, backgroundColor: _studioPanel, builder: (ctx) => Padding(
      padding: const EdgeInsets.all(18), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_studioText(context, 'خلفية اللوحة', 'Canvas background'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 14), Wrap(spacing: 13, runSpacing: 13, children: colors.map((c) => InkWell(
          onTap: () => Navigator.pop(ctx, c),
          child: Container(width: 42, height: 42, decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: _studioGold.withValues(alpha: .5), width: 1.5))),
        )).toList()),
      ]),
    ));
    if (value != null) { _pushUndo(); setState(() => _background = value); _markDirty(); }
  }

  Future<void> _chooseColor() async {
    double hue = HSVColor.fromColor(_color).hue;
    double sat = HSVColor.fromColor(_color).saturation;
    double val = HSVColor.fromColor(_color).value;
    final chosen = await showDialog<Color>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) {
      final current = HSVColor.fromAHSV(1, hue, sat, val).toColor();
      return AlertDialog(backgroundColor: _studioPanel, title: Text(_studioText(context, 'منتقي الألوان', 'Color picker')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(height: 65, decoration: BoxDecoration(color: current, borderRadius: BorderRadius.circular(13))),
          const SizedBox(height: 12),
          _colorSlider(_studioText(context, 'درجة اللون', 'Hue'), hue, 360, (v) => setDialog(() => hue = v)),
          _colorSlider(_studioText(context, 'التشبع', 'Saturation'), sat, 1, (v) => setDialog(() => sat = v)),
          _colorSlider(_studioText(context, 'الإضاءة', 'Brightness'), val, 1, (v) => setDialog(() => val = v)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_studioText(context, 'إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, current), child: Text(_studioText(context, 'اختيار', 'Choose'))),
        ]);
    }));
    if (chosen != null) setState(() => _color = chosen);
  }

  Widget _colorSlider(String label, double value, double max, ValueChanged<double> change) =>
    Row(children: [SizedBox(width: 78, child: Text(label, style: const TextStyle(color: _studioLavender, fontSize: 10))),
      Expanded(child: Slider(min: 0, max: max, value: value.clamp(0, max).toDouble(), onChanged: change)),
    ]);

  void _showLayerPanel() => setState(() => _showLayers = !_showLayers);

  @override
  void dispose() {
    _saveTimer?.cancel();
    if (_dirty) unawaited(_save(silent: true));
    if (_artworkChannel != null) _db.removeChannel(_artworkChannel!);
    _title.dispose();
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final toolItems = <(String, IconData, String, String)>[
      ('brush', Icons.brush_rounded, 'فرشاة', 'Brush'),
      ('marker', Icons.brush_outlined, 'قلم تظليل', 'Marker'),
      ('eraser', Icons.auto_fix_high_rounded, 'ممحاة', 'Eraser'),
      ('line', Icons.show_chart_rounded, 'خط', 'Line'),
      ('rectangle', Icons.crop_square_rounded, 'مستطيل', 'Rectangle'),
      ('ellipse', Icons.circle_outlined, 'دائرة', 'Ellipse'),
    ];
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: _studioNavy,
        leading: IconButton(onPressed: () async { await _save(silent: true); if (mounted) Navigator.pop(context); },
          icon: const Icon(Icons.arrow_back_rounded, color: _studioLavender)),
        title: GestureDetector(onTap: _rename, child: Column(children: [
          Text(_title.text.isEmpty ? _studioText(context, 'لوحة جديدة', 'New canvas') : _title.text,
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
          Text(widget.scope == 'shared' ? _studioText(context, 'مرسمنا المشترك', 'Shared studio') : _studioText(context, 'مرسمي الخاص', 'Private studio'),
            style: const TextStyle(color: _studioLavender, fontSize: 9)),
        ])),
        actions: [
          IconButton(onPressed: _undoAction, tooltip: _studioText(context, 'تراجع', 'Undo'),
            icon: Icon(Icons.undo_rounded, color: _undo.isEmpty ? Colors.white24 : _studioLavender)),
          IconButton(onPressed: _redoAction, tooltip: _studioText(context, 'إعادة', 'Redo'),
            icon: Icon(Icons.redo_rounded, color: _redo.isEmpty ? Colors.white24 : _studioLavender)),
          IconButton(onPressed: _showLayerPanel, tooltip: _studioText(context, 'الطبقات', 'Layers'),
            icon: const Icon(Icons.layers_rounded, color: _studioGold)),
          IconButton(onPressed: _exportPng, tooltip: _studioText(context, 'تصدير PNG', 'Export PNG'),
            icon: const Icon(Icons.ios_share_rounded, color: _studioGold)),
        ],
      ),
      body: Column(children: [
        Container(color: _studioPanel, padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          child: Row(children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final tool in toolItems)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Tooltip(
                        message: isArabic ? tool.$3 : tool.$4,
                        child: InkWell(
                          onTap: () => setState(() => _tool = tool.$1),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 43,
                            height: 43,
                            decoration: BoxDecoration(
                              color: _tool == tool.$1 ? _studioGold.withValues(alpha: .18) : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _tool == tool.$1 ? _studioGold : Colors.transparent),
                            ),
                            child: Icon(tool.$2, color: _tool == tool.$1 ? _studioGold : _studioLavender, size: 21),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
            IconButton(onPressed: _chooseCanvasPreset, icon: const Icon(Icons.aspect_ratio_rounded, color: _studioLavender)),
            IconButton(onPressed: _chooseBackground, icon: const Icon(Icons.wallpaper_rounded, color: _studioLavender)),
            IconButton(onPressed: () => setState(() => _showGrid = !_showGrid),
              icon: Icon(Icons.grid_4x4_rounded, color: _showGrid ? _studioGold : _studioLavender)),
          ]),
        ),
        Container(color: const Color(0xFF171420), padding: const EdgeInsets.fromLTRB(13, 6, 13, 8),
          child: Column(children: [
            Row(children: [
              GestureDetector(onTap: _chooseColor, child: Container(width: 30, height: 30,
                decoration: BoxDecoration(color: _color, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                child: const Icon(Icons.colorize_rounded, size: 15, color: Colors.white))),
              const SizedBox(width: 8),
              Expanded(child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
                for (final c in [Colors.black, Colors.white, const Color(0xFF34264B), _studioGold, const Color(0xFFFF5D73), const Color(0xFFFF9F43), const Color(0xFFFFD166), const Color(0xFF9BE564), const Color(0xFF36D6A8), const Color(0xFF45C4E8), const Color(0xFF5B8DEF), const Color(0xFF9B7BFF), const Color(0xFFE879F9), const Color(0xFFFF8FC7), const Color(0xFF8D6E63)])
                  GestureDetector(onTap: () => setState(() => _color = c), child: Container(width: 23, height: 23, margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: _color == c ? _studioGold : Colors.white24, width: _color == c ? 2.5 : 1)))),
              ]))),
              IconButton(onPressed: _showLayerPanel, icon: const Icon(Icons.layers_outlined, color: _studioGold, size: 20)),
            ]),
            Row(children: [
              Text(_studioText(context, 'الحجم', 'Size'), style: const TextStyle(color: _studioLavender, fontSize: 10)),
              Expanded(child: Slider(min: 1, max: 90, value: _size, onChanged: (v) => setState(() => _size = v))),
              SizedBox(width: 28, child: Text(_size.round().toString(), style: const TextStyle(color: _studioGold, fontSize: 10))),
              const SizedBox(width: 8),
              Text(_studioText(context, 'الشفافية', 'Opacity'), style: const TextStyle(color: _studioLavender, fontSize: 10)),
              Expanded(child: Slider(min: .05, max: 1, value: _opacity, onChanged: (v) => setState(() => _opacity = v))),
              SizedBox(width: 30, child: Text('${(_opacity * 100).round()}%', style: const TextStyle(color: _studioGold, fontSize: 10))),
            ]),
            if (_tool == 'brush' || _tool == 'marker')
              Row(children: [
                Text(_studioText(context, 'نمط الفرشاة', 'Brush style'), style: const TextStyle(color: _studioLavender, fontSize: 10)),
                const SizedBox(width: 10),
                for (final b in [('smooth','ناعم','Soft'),('ink','حبر','Ink'),('pixel','مربّع','Pixel')])
                  Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: ChoiceChip(
                    label: Text(isArabic ? b.$2 : b.$3), selected: _brush == b.$1,
                    onSelected: (_) => setState(() => _brush = b.$1),
                    visualDensity: VisualDensity.compact,
                    labelStyle: TextStyle(fontSize: 9, color: _brush == b.$1 ? _studioGold : _studioLavender),
                    backgroundColor: _studioPanel, selectedColor: _studioPurple,
                    side: BorderSide(color: _brush == b.$1 ? _studioGold : Colors.transparent),
                  )),
              ]),
          ]),
        ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: Center(
                  child: RepaintBoundary(
                    key: _repaintKey,
                    child: AspectRatio(
                      aspectRatio: _canvasAspectRatio,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          _canvasSize = Size(constraints.maxWidth, constraints.maxHeight);
                          return Container(
                            color: _background,
                            child: InteractiveViewer(
                              transformationController: _transform,
                              minScale: .65,
                              maxScale: 5,
                              panEnabled: false,
                              scaleEnabled: true,
                              boundaryMargin: const EdgeInsets.all(160),
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onPanStart: (d) {
                                  if (_tool == 'brush' || _tool == 'marker' || _tool == 'eraser') {
                                    setState(() => _activePoints = [_toCanvas(d.localPosition)]);
                                  } else {
                                    setState(() {
                                      _shapeStart = _toCanvas(d.localPosition);
                                      _activePoints = [_shapeStart!];
                                    });
                                  }
                                },
                                onPanUpdate: (d) {
                                  final p = _toCanvas(d.localPosition);
                                  setState(() {
                                    if (_tool == 'line' || _tool == 'rectangle' || _tool == 'ellipse') {
                                      _activePoints = _makeShape(_shapeStart!, p);
                                    } else {
                                      _activePoints.add(p);
                                    }
                                  });
                                },
                                onPanEnd: (_) => _addStroke(_activePoints),
                                child: CustomPaint(
                                  painter: _OursLayerPainter(
                                    layers: _layers,
                                    background: _background,
                                    grid: _showGrid,
                                    activeLayer: _activeLayer,
                                    active: _activePoints,
                                    activeColor: _color,
                                    activeSize: _size,
                                    activeOpacity: _opacity,
                                    activeTool: _tool == 'eraser' ? 'erase' : _tool,
                                    activeBrush: _brush,
                                  ),
                                  child: const SizedBox.expand(),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              if (_showLayers)
                PositionedDirectional(end: 8, top: 8, bottom: 8, child: _layerPanel()),
              PositionedDirectional(
                start: 12,
                bottom: 12,
                child: Material(
                  color: Colors.black.withValues(alpha: .55),
                  borderRadius: BorderRadius.circular(30),
                  child: IconButton(
                    onPressed: () => _transform.value = Matrix4.identity(),
                    icon: const Icon(Icons.center_focus_strong_rounded, color: Colors.white70),
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(color: _studioNavy, padding: const EdgeInsets.fromLTRB(12, 7, 12, 10),
          child: Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: _rename, icon: const Icon(Icons.edit_outlined, size: 17),
              label: Text(_studioText(context, 'اسم اللوحة', 'Rename')))),
            const SizedBox(width: 8),
            Expanded(child: FilledButton.icon(onPressed: _saving ? null : () => _save(),
              icon: _saving ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_rounded, size: 17),
              label: Text(_studioText(context, 'حفظ العمل', 'Save artwork')),
              style: FilledButton.styleFrom(backgroundColor: _studioGold, foregroundColor: _studioNavy))),
          ]),
        ),
      ]),
    );
  }

  Widget _layerPanel() => Container(width: 210, padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: _studioPanel.withValues(alpha: .97), borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _studioGold.withValues(alpha: .35)), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .35), blurRadius: 18)]),
    child: Column(children: [
      Row(children: [Expanded(child: Text(_studioText(context, 'الطبقات', 'Layers'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13))),
        IconButton(onPressed: _duplicateLayer, icon: const Icon(Icons.content_copy_rounded, color: _studioLavender, size: 17)),
        IconButton(onPressed: _addLayer, icon: const Icon(Icons.add_circle_rounded, color: _studioGold, size: 21)),
        IconButton(onPressed: () => setState(() => _showLayers = false), icon: const Icon(Icons.close_rounded, color: _studioLavender, size: 18)),
      ]),
      Expanded(child: ReorderableListView.builder(
        itemCount: _layers.length,
        onReorder: _moveLayer,
        itemBuilder: (context, i) {
          final layer = _layers[i];
          final selected = i == _activeLayer;
          return Container(key: ValueKey(layer['id']), margin: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(color: selected ? _studioGold.withValues(alpha: .12) : Colors.black.withValues(alpha: .16),
              borderRadius: BorderRadius.circular(10), border: Border.all(color: selected ? _studioGold : Colors.transparent)),
            child: Row(children: [
              IconButton(onPressed: () { setState(() => layer['visible'] = !(layer['visible'] == true)); _markDirty(); },
                icon: Icon(layer['visible'] == true ? Icons.visibility_rounded : Icons.visibility_off_rounded, color: _studioLavender, size: 16)),
              Expanded(child: InkWell(onTap: () => setState(() => _activeLayer = i),
                child: GestureDetector(onLongPress: () => _renameLayer(i), child: Text(layer['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: selected ? _studioGold : Colors.white, fontSize: 10, fontWeight: FontWeight.w700))))),
              const Icon(Icons.drag_handle_rounded, color: Colors.white38, size: 17),
            ]),
          );
        },
      )),
      Row(children: [
        Expanded(child: TextButton.icon(onPressed: _deleteLayer, icon: const Icon(Icons.delete_outline_rounded, size: 16),
          label: Text(_studioText(context, 'حذف', 'Delete'), style: const TextStyle(fontSize: 10)))),
        Expanded(child: TextButton.icon(onPressed: () { final layer = _layers[_activeLayer]; double value = ((layer['opacity'] as num?)?.toDouble() ?? 1.0); _pushUndo(); showDialog(context: context, builder: (ctx) => AlertDialog(
          backgroundColor: _studioPanel, title: Text(_studioText(context, 'شفافية الطبقة', 'Layer opacity')),
          content: StatefulBuilder(builder: (ctx, setDialog) => Slider(value: value, min: .05, max: 1, onChanged: (v) { setDialog(() { value = v; }); layer['opacity'] = v; setState(() {}); })),
          actions: [TextButton(onPressed: () { Navigator.pop(ctx); _markDirty(); }, child: Text(_studioText(context, 'تم', 'Done')))])); },
          icon: const Icon(Icons.opacity_rounded, size: 16), label: Text(_studioText(context, 'شفافية', 'Opacity'), style: const TextStyle(fontSize: 10)))),
      ]),
    ]),
  );
}

class _OursLayerPainter extends CustomPainter {
  final List<Map<String, dynamic>> layers;
  final Color background;
  final bool grid;
  final int activeLayer;
  final List<Offset> active;
  final Color activeColor;
  final double activeSize, activeOpacity;
  final String activeTool, activeBrush;

  _OursLayerPainter({required this.layers, required this.background, required this.grid, required this.activeLayer,
    required this.active, required this.activeColor, required this.activeSize, required this.activeOpacity,
    required this.activeTool, required this.activeBrush});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(background, BlendMode.src);
    if (grid) {
      final p = Paint()..color = _studioLavender.withValues(alpha: .10)..strokeWidth = .7;
      for (double x = 30; x < size.width; x += 30) canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
      for (double y = 30; y < size.height; y += 30) canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
    for (var i = 0; i < layers.length; i++) {
      final layer = layers[i];
      if (layer['visible'] != true) continue;
      final layerOpacity = (layer['opacity'] as num?)?.toDouble() ?? 1;
      canvas.saveLayer(Offset.zero & size, Paint()..color = Colors.white.withValues(alpha: layerOpacity));
      for (final raw in (layer['strokes'] as List? ?? [])) {
        final stroke = Map<String, dynamic>.from(raw as Map);
        final pts = (stroke['points'] as List? ?? []).map((p) => Offset(
          ((p['x'] as num).toDouble()) * size.width,
          ((p['y'] as num).toDouble()) * size.height,
        )).toList();
        _drawStroke(canvas, pts, Color((stroke['color'] as num?)?.toInt() ?? _studioPurple.toARGB32()),
          (stroke['size'] as num?)?.toDouble() ?? 5,
          ((stroke['opacity'] as num?)?.toDouble() ?? 1),
          (stroke['mode'] ?? 'brush').toString(), (stroke['brush'] ?? 'smooth').toString());
      }
      if (i == activeLayer && active.isNotEmpty) {
        _drawStroke(canvas, active.map((p) => Offset(p.dx * size.width, p.dy * size.height)).toList(),
          activeColor, activeSize, activeOpacity,
          activeTool, activeBrush);
      }
      canvas.restore();
    }
  }

  void _drawStroke(Canvas canvas, List<Offset> points, Color color, double width, double opacity, String mode, String brush) {
    if (points.isEmpty) return;
    final erase = mode == 'erase';
    final marker = mode == 'marker';
    final paint = Paint()
      ..color = erase ? Colors.transparent : color.withValues(alpha: (opacity * (marker ? .35 : 1)).clamp(0, 1))
      ..strokeWidth = width * (marker ? 2.0 : 1)
      ..strokeCap = brush == 'pixel' ? StrokeCap.square : StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..blendMode = erase ? BlendMode.clear : BlendMode.srcOver;
    if (points.length == 1) {
      canvas.drawCircle(points.first, width / 2, paint..style = PaintingStyle.fill);
      return;
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length - 1; i++) {
      final mid = Offset((points[i].dx + points[i + 1].dx) / 2, (points[i].dy + points[i + 1].dy) / 2);
      path.quadraticBezierTo(points[i].dx, points[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);
    if (brush == 'ink') paint.maskFilter = const MaskFilter.blur(BlurStyle.normal, .25);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _OursLayerPainter old) => true;
}

class _StudioThumbnailPainter extends CustomPainter {
  final Map<String, dynamic> document;
  _StudioThumbnailPainter(this.document);
  @override
  void paint(Canvas canvas, Size size) {
    final layers = document['layers'] as List? ?? [];
    for (final rawLayer in layers) {
      final layer = Map<String, dynamic>.from(rawLayer as Map);
      if (layer['visible'] != true) continue;
      for (final rawStroke in layer['strokes'] as List? ?? []) {
        final stroke = Map<String, dynamic>.from(rawStroke as Map);
        final points = (stroke['points'] as List? ?? []).map((p) => Offset(
          (p['x'] as num).toDouble() * size.width, (p['y'] as num).toDouble() * size.height)).toList();
        if (points.isEmpty) continue;
        final paint = Paint()..color = Color((stroke['color'] as num?)?.toInt() ?? _studioPurple.toARGB32()).withValues(alpha: .9)
          ..strokeWidth = math.max(1, ((stroke['size'] as num?)?.toDouble() ?? 4) * size.width / 1200).toDouble()
          ..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke;
        if (points.length == 1) { canvas.drawCircle(points.first, paint.strokeWidth / 2, paint..style = PaintingStyle.fill); continue; }
        final path = Path()..moveTo(points.first.dx, points.first.dy);
        for (var i = 1; i < points.length; i++) path.lineTo(points[i].dx, points[i].dy);
        canvas.drawPath(path, paint);
      }
    }
  }
  @override
  bool shouldRepaint(covariant _StudioThumbnailPainter old) => old.document != document;
}

