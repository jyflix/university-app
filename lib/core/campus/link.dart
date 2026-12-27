import 'package:flutter/foundation.dart';

/// The kinds of things an [AppLink] can open.
abstract final class LinkKind {
  static const outpass = 'outpass';
  static const order = 'order';
  static const register = 'register';
  static const work = 'work';
  static const result = 'result';
  static const invoice = 'invoice';
  static const wallet = 'wallet';
  static const visitor = 'visitor';
  static const parcel = 'parcel';
  static const alert = 'alert';
  static const job = 'job';
  static const applicant = 'applicant';
  static const loan = 'loan';
  static const trip = 'trip';
  static const visit = 'visit';
  static const notice = 'notice';
  static const event = 'event';
  static const thread = 'thread';
  static const leave = 'leave';
  static const paper = 'paper';
  static const found = 'found';
  static const poll = 'poll';
  static const bed = 'bed';

  // People: who they are, ringing them, writing to them.
  static const person = 'person';
  static const call = 'call';
  static const write = 'write';

  // Places in the app that every role has.
  static const inbox = 'inbox';
  static const card = 'card';
  static const map = 'map';
  static const settings = 'settings';
  static const sos = 'sos';
}

/// Points at one thing on campus, for example `outpass:op-12`. Inbox items and
/// toasts carry one, and the app opens the page that belongs to it. Without an
/// [id] it leads to the page for all things of that [kind].
@immutable
class AppLink {
  const AppLink(this.kind, [this.id]);

  /// Reads what [toString] wrote.
  factory AppLink.parse(String raw) {
    final cut = raw.indexOf(':');
    return cut < 0 ? AppLink(raw) : AppLink(raw.substring(0, cut), raw.substring(cut + 1));
  }

  final String kind;
  final String? id;

  @override
  String toString() => id == null ? kind : '$kind:$id';

  @override
  bool operator ==(Object other) => other is AppLink && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);
}
