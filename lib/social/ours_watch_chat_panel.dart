import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _watchNavy = Color(0xFF10101C);
const _watchPurple = Color(0xFF29213D);
const _watchGold = Color(0xFFD9BC86);
const _watchLavender = Color(0xFFB9A2D5);

class OursWatchChatPanel extends StatefulWidget {
  final String sessionId;
  final String spaceId;
  const OursWatchChatPanel({super.key, required this.sessionId, required this.spaceId});

  @override
  State<OursWatchChatPanel> createState() => _OursWatchChatPanelState();
}

class _OursWatchChatPanelState extends State<OursWatchChatPanel> {
  final _db = Supabase.instance.client;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;
  bool _sending = false;
  bool _expanded = true;
  RealtimeChannel? _channel;

  String get _userId => _db.auth.currentUser!.id;
  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';
  String _t(String ar, String en) => _ar ? ar : en;

  @override
  void initState() {
    super.initState();
    _load();
    _channel = _db.channel('ours-watch-chat-${widget.sessionId}')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'ours_watch_messages',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'session_id',
          value: widget.sessionId,
        ),
        callback: (_) => _load(),
      )..subscribe();
  }

  Future<void> _load() async {
    final keepAtBottom = !_scroll.hasClients ||
        (_scroll.position.maxScrollExtent - _scroll.position.pixels < 120);
    try {
      final rows = await _db.from('ours_watch_messages')
        .select('id,sender_id,body,created_at')
        .eq('session_id', widget.sessionId)
        .order('created_at')
        .limit(150);
      if (!mounted) return;
      setState(() {
        _messages = List<Map<String, dynamic>>.from(rows);
        _loading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (keepAtBottom && _scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          );
        }
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final body = _input.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    _input.clear();
    try {
      await _db.from('ours_watch_messages').insert({
        'session_id': widget.sessionId,
        'space_id': widget.spaceId,
        'sender_id': _userId,
        'body': body,
      });
      await _load();
    } catch (error) {
      if (mounted) {
        _input.text = body;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_t('تعذر إرسال الرسالة: $error', 'Could not send message: $error'))),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _time(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${date.hour >= 12 ? (_ar ? 'م' : 'PM') : (_ar ? 'ص' : 'AM')}';
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    if (_channel != null) _db.removeChannel(_channel!);
    super.dispose();
  }

  Widget _pill(String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: _watchGold.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: _watchGold.withValues(alpha: .18)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: _watchGold, size: 12),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(color: _watchGold, fontSize: 9, fontWeight: FontWeight.w800)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _watchPurple.withValues(alpha: .86),
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: _watchLavender.withValues(alpha: .18)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .12), blurRadius: 18, offset: const Offset(0, 7))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 14, 13, 13),
            child: Row(children: [
              Container(
                width: 42, height: 42,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [_watchGold.withValues(alpha: .22), _watchLavender.withValues(alpha: .12)]),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: _watchGold.withValues(alpha: .20)),
                ),
                child: const Icon(Icons.forum_rounded, color: _watchGold, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_t('محادثة المشاهدة', 'Watch chat'),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14)),
                const SizedBox(height: 3),
                Text(_t('رسائلكما تبقى بجانب الحلقة', 'Keep the conversation close to the episode'),
                  style: const TextStyle(color: _watchLavender, fontSize: 9)),
              ])),
              _pill('${_messages.length}', Icons.chat_bubble_outline_rounded),
              const SizedBox(width: 8),
              Icon(_expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                color: _watchLavender, size: 22),
            ]),
          ),
        ),
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 220),
          crossFadeState: _expanded ? CrossFadeState.showFirst : CrossFadeState.showSecond,
          firstChild: Column(children: [
            Divider(height: 1, color: _watchLavender.withValues(alpha: .13)),
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: 190,
                maxHeight: MediaQuery.of(context).size.height * .46,
              ),
              child: SizedBox(
              height: MediaQuery.of(context).size.height * .34,
              child: _loading
                ? const Center(child: CircularProgressIndicator(color: _watchGold, strokeWidth: 2))
                : _messages.isEmpty
                  ? Center(child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 54, height: 54,
                          decoration: BoxDecoration(color: _watchLavender.withValues(alpha: .08), shape: BoxShape.circle),
                          child: Icon(Icons.mark_chat_unread_rounded, color: _watchLavender.withValues(alpha: .7), size: 24),
                        ),
                        const SizedBox(height: 10),
                        Text(_t('المحادثة هادئة حتى الآن', 'A quiet chat so far'),
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(_t('ابدأوا أول رسالة أثناء المشاهدة.', 'Send the first message while you watch.'),
                          textAlign: TextAlign.center, style: const TextStyle(color: _watchLavender, fontSize: 10)),
                      ]),
                    ))
                  : ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(12, 13, 12, 10),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final message = _messages[index];
                        final mine = message['sender_id']?.toString() == _userId;
                        final body = message['body']?.toString() ?? '';
                        return GestureDetector(
                          onLongPress: () async {
                            if (body.isEmpty) return;
                            await Clipboard.setData(ClipboardData(text: body));
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(_t('تم نسخ الرسالة', 'Message copied')),
                                duration: const Duration(milliseconds: 900),
                              ),
                            );
                          },
                          child: Align(
                          alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                          child: Container(
                            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .76),
                            margin: const EdgeInsets.only(bottom: 9),
                            padding: const EdgeInsets.fromLTRB(13, 10, 13, 8),
                            decoration: BoxDecoration(
                              gradient: mine
                                ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF574271), Color(0xFF3B2D55)])
                                : null,
                              color: mine ? null : const Color(0xFF171522),
                              borderRadius: BorderRadius.circular(17),
                              border: Border.all(color: mine
                                ? _watchGold.withValues(alpha: .18)
                                : _watchLavender.withValues(alpha: .12)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(mine ? _t('أنت', 'You') : _t('الطرف الآخر', 'Other viewer'),
                                  style: TextStyle(color: mine ? _watchGold : _watchLavender, fontSize: 9, fontWeight: FontWeight.w800)),
                                const SizedBox(height: 4),
                                Text(body,
                                  style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.45)),
                                const SizedBox(height: 5),
                                Align(alignment: AlignmentDirectional.centerEnd,
                                  child: Text(_time(message['created_at']),
                                    style: TextStyle(color: _watchLavender.withValues(alpha: .72), fontSize: 9))),
                              ],
                            ),
                          ),
                        ),
                        );
                      },
                    ),
              ),
            ),
            Divider(height: 1, color: _watchLavender.withValues(alpha: .13)),
            Padding(
              padding: const EdgeInsets.fromLTRB(11, 10, 11, 11),
              child: Row(children: [
                Expanded(child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _send(),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: _t('اكتب شيئًا...', 'Say something...'),
                    hintStyle: TextStyle(color: _watchLavender.withValues(alpha: .62), fontSize: 12),
                    filled: true,
                    fillColor: _watchNavy,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: _watchLavender.withValues(alpha: .12))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: _watchGold, width: 1)),
                  ),
                )),
                const SizedBox(width: 8),
                SizedBox(
                  width: 46, height: 46,
                  child: FilledButton(
                    onPressed: _sending || _input.text.trim().isEmpty ? null : _send,
                    style: FilledButton.styleFrom(
                      backgroundColor: _watchGold, foregroundColor: _watchNavy,
                      padding: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                    ),
                    child: _sending
                      ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: _watchNavy))
                      : const Icon(Icons.send_rounded, size: 19),
                  ),
                ),
              ]),
            ),
          ]),
          secondChild: const SizedBox(width: double.infinity, height: 1),
        ),
      ]),
    );
  }

}
