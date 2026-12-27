import '../../../core/core.dart';

/// Asks the warden for a reason, then declines the pass. The student can read
/// the reason. False when the warden changed their mind.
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
