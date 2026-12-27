import '../../../core/core.dart';
import '../kite/ward_day.dart';

/// The greeting a guardian sends by pulling the kite. The student gets it as an
/// ordinary chat message. It can be sent once in three hours, so that nobody is
/// pestered.
class Tug {
  const Tug._(this.last, this.night);

  /// When the last greeting was sent, or null when the next one may go.
  final DateTime? last;
  final bool night;

  static const _day = 'Thinking of you.', _night = 'Good night.';
  static const _rest = Duration(hours: 3);

  bool get ready => last == null;
  String get text => night ? _night : _day;

  factory Tug.watch(BuildContext context, WardDay day) {
    final chat = context.watch<ChatStore>();
    return Tug._last(chat, context.me, day, context.watchNow());
  }

  factory Tug.read(BuildContext context, WardDay day) =>
      Tug._last(context.campus.chat, context.me, day, context.campus.clock.now);

  factory Tug._last(ChatStore chat, Person me, WardDay day, DateTime now) {
    final night = day.spot == Spot.night;
    final text = night ? _night : _day;
    final sent = [
      for (final t in chat.threads)
        if (t.members.contains(me.id) && t.members.contains(day.ward.id))
          for (final l in t.lines)
            if (l.fromId == me.id && l.text == text && now.difference(l.at) < _rest) l.at,
    ];
    return Tug._(sent.lastOrNull, night);
  }

  void send(Campus campus, Person me, Person ward) =>
      campus.chat.send(campus.chat.between(me.id, ward.id).id, me.id, text);
}
