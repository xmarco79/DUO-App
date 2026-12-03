import 'package:flutter/material.dart';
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
        if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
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

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 18),
      decoration: BoxDecoration(
        color: _watchPurple.withValues(alpha: .82),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _watchLavender.withValues(alpha: .18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 14, 15, 10),
            child: Row(children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  color: _watchGold.withValues(alpha: .13),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.forum_rounded, color: _watchGold, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_t('محادثة المشاهدة', 'Watch chat'),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                Text(_t('تحدثا أثناء متابعة المحتوى', 'Talk while watching together'),
                  style: const TextStyle(color: _watchLavender, fontSize: 10)),
              ])),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: _watchGold.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('${_messages.length}', style: const TextStyle(color: _watchGold, fontSize: 10, fontWeight: FontWeight.bold)),
              ),
            ]),
          ),
          Divider(height: 1, color: _watchLavender.withValues(alpha: .12)),
          SizedBox(
            height: 250,
            child: _loading
              ? const Center(child: CircularProgressIndicator(color: _watchGold))
              : _messages.isEmpty
                ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.chat_bubble_outline_rounded, color: _watchLavender.withValues(alpha: .6), size: 30),
                    const SizedBox(height: 8),
                    Text(_t('ابدأ أول محادثة خلال المشاهدة', 'Start the conversation while watching'),
                      style: const TextStyle(color: _watchLavender, fontSize: 11)),
                  ]))
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final message = _messages[index];
                      final mine = message['sender_id']?.toString() == _userId;
                      return Align(
                        alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                        child: Container(
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .72),
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.fromLTRB(12, 9, 12, 7),
                          decoration: BoxDecoration(
                            gradient: mine ? const LinearGradient(colors: [Color(0xFF59417B), Color(0xFF3A2C56)]) : null,
                            color: mine ? null : const Color(0xFF171522),
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(mine ? 16 : 5),
                              bottomRight: Radius.circular(mine ? 5 : 16),
                            ),
                            border: Border.all(color: mine ? _watchGold.withValues(alpha: .16) : _watchLavender.withValues(alpha: .12)),
                          ),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Align(alignment: AlignmentDirectional.centerStart,
                              child: Text(message['body']?.toString() ?? '',
                                style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4))),
                            const SizedBox(height: 3),
                            Text(_time(message['created_at']),
                              style: TextStyle(color: _watchLavender.withValues(alpha: .75), fontSize: 9)),
                          ]),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Row(children: [
              Expanded(child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 3,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: _t('اكتب رسالة...', 'Write a message...'),
                  filled: true,
                  fillColor: _watchNavy,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                ),
                style: const TextStyle(color: Colors.white, fontSize: 13),
              )),
              const SizedBox(width: 8),
              SizedBox(
                width: 44, height: 44,
                child: FilledButton(
                  onPressed: _sending ? null : _send,
                  style: FilledButton.styleFrom(
                    backgroundColor: _watchGold, foregroundColor: _watchNavy,
                    padding: EdgeInsets.zero, shape: const CircleBorder(),
                  ),
                  child: _sending
                    ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: _watchNavy))
                    : Icon(_ar ? Icons.send_rounded : Icons.send_rounded, size: 19),
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}
