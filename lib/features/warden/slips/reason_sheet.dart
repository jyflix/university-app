import '../../../core/core.dart';

/// Asks why, then sends the slip back. The student reads the reason. True when
/// it went back.
Future<bool> declinePass(BuildContext context, Outpass pass) async {
  final store = context.campus.outpass;
  final who = context.campus.people.byId(pass.studentId);
  final reason = await askWhy(
    context,
    title: 'Not this time',
    lead: '${who.first} will read your reason.',
    usual: const [
      'There is a test that day',
      'Late too often',
      'Too many nights away',
      'Come and talk to me first',
    ],
    send: 'Send it back',
  );
  if (reason == null) return false;
  store.decline(pass.id, by: Role.warden, reason: reason);
  return true;
}
