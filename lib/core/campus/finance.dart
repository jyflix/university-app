import '../fmt.dart';
import 'inbox.dart';
import 'link.dart';
import 'people.dart';
import 'store.dart';

/// Whether a bill is still to be paid. It is waived when a concession covers
/// all of it.
enum InvoiceStatus { due, paid, waived }

/// One item on a bill, with its amount in rupees.
class InvoiceLine {
  const InvoiceLine(this.what, this.amount);
  final String what;
  final int amount;
}

/// A bill for a student. [gross] is the sum of its lines, and [amount] is what
/// is left to pay after the [concession].
class Invoice {
  Invoice({
    required this.id,
    required this.studentId,
    required this.title,
    required this.lines,
    required this.due,
    this.status = InvoiceStatus.due,
    this.paidAt,
    this.method,
    this.concession = 0,
    this.concessionReason,
    this.remindedAt,
  });
  final String id;
  final String studentId;
  final String title;
  final List<InvoiceLine> lines;
  final DateTime due;
  InvoiceStatus status;
  DateTime? paidAt;
  String? method;
  int concession;
  String? concessionReason;
  DateTime? remindedAt;

  int get gross => lines.fold(0, (s, l) => s + l.amount);
  int get amount => gross - concession;

  /// How it was paid, to be put behind a word, with the space: ` by UPI`,
  /// ` in cash`. Empty when that is not known.
  String get how => switch (method) {
    null => '',
    'UPI' => ' by UPI',
    'Cash' => ' in cash',
    final m => ' by ${m.toLowerCase()}',
  };
  String get receiptNo => 'R-${100000 + stableHash(id) % 900000}';
  bool overdue(DateTime now) =>
      status == InvoiceStatus.due && dateOnly(due).isBefore(dateOnly(now));
  bool remindedToday(DateTime now) => remindedAt != null && sameDay(remindedAt!, now);
}

/// The accounts office: all bills, and the money that came in.
///
/// Accounts raise bills, take money at the counter, grant concessions, send
/// reminders and close the day. Guardians and students pay their bills in the
/// app. Enrolling somebody ([AdmissionStore]) raises a bill too. This store
/// changes no other one, except for the messages that go to [Campus.inbox]. The
/// wallet is separate: see [WalletStore].
class FinanceStore extends CampusStore {
  @override
  String get key => 'finance';

  final List<Invoice> all = [];

  /// Money collected on each of the last fourteen days, oldest first. The last
  /// entry is today, without what was paid in the app: for that sum, see
  /// [collectedToday].
  final List<int> daily = [];

  Invoice byId(String id) => all.firstWhere((i) => i.id == id);
  List<Invoice> of(String studentId) => [
    for (final i in all)
      if (i.studentId == studentId) i,
  ]..sort((a, b) => a.due.compareTo(b.due));
  List<Invoice> dueFor(String studentId) => [
    for (final i in of(studentId))
      if (i.status == InvoiceStatus.due) i,
  ];
  List<Invoice> get outstanding => [
    for (final i in all)
      if (i.status == InvoiceStatus.due) i,
  ]..sort((a, b) => a.due.compareTo(b.due));
  List<Invoice> get overdue => [
    for (final i in outstanding)
      if (i.overdue(now)) i,
  ];
  List<Invoice> get paid => [
    for (final i in all)
      if (i.status == InvoiceStatus.paid) i,
  ]..sort((a, b) => b.paidAt!.compareTo(a.paidAt!));

  int get billed => all.fold(0, (s, i) => s + i.amount);
  int get collected =>
      all.where((i) => i.status == InvoiceStatus.paid).fold(0, (s, i) => s + i.amount);
  double get collectedShare => billed == 0 ? 0 : collected / billed;
  int get collectedToday => daily.last + _paidInApp.fold(0, (s, id) => s + byId(id).amount);
  final Set<String> _paidInApp = {};

  /// When the accounts of a day were closed, newest first. On the screen that is
  /// a signed paper roll.
  final List<DateTime> rolls = [];

  /// Those of [rolls] from today.
  List<DateTime> get rollsToday => [
    for (final r in rolls)
      if (sameDay(r, now)) r,
  ];

  /// When today's accounts were closed. Null when they were not, or when a bill
  /// was paid since then.
  DateTime? get closedAt {
    final last = rollsToday.firstOrNull;
    return last == null || paid.any((i) => i.paidAt!.isAfter(last)) ? null : last;
  }

  /// Closes the accounts of today, and tells the registrar how much came in.
  void closeDay(String byId) {
    final today = [
      for (final i in paid)
        if (sameDay(i.paidAt!, now)) i,
    ];
    rolls.insert(0, now);
    campus.inbox.sendRole(
      Role.admin,
      glyph: InboxGlyph.money,
      title: 'The day is closed',
      body:
          '${today.isEmpty ? 'No payments today.' : '${Fmt.rupees(today.fold(0, (s, i) => s + i.amount))} from ${Fmt.plural(today.length, 'payment')}.'} ${campus.people.byId(byId).name} signed the roll.',
      link: const AppLink(LinkKind.invoice),
    );
    commit();
  }

  /// Marks a bill as paid. [byId] is whoever paid it, or the accounts officer when
  /// it was paid at the counter. The student and the guardian hear about it, and
  /// so do accounts if they did not take the money themselves.
  void pay(String id, {required String method, String? byId}) {
    final i = this.byId(id);
    if (i.status != InvoiceStatus.due) return;
    i
      ..status = InvoiceStatus.paid
      ..paidAt = now
      ..method = method;
    _paidInApp.add(id);
    final s = campus.people.byId(i.studentId);
    // If accounts took the money at the counter, they know already.
    if (byId != Cast.accounts) {
      final payer = campus.people.find(byId) ?? s;
      campus.inbox.sendRole(
        Role.accounts,
        glyph: InboxGlyph.money,
        title: '${payer.name} paid ${Fmt.rupees(i.amount)}',
        body: '${i.title}${payer.id == s.id ? '' : ' for ${s.name}'},${i.how}.',
        link: AppLink(LinkKind.invoice, id),
      );
    }
    campus.inbox.send(
      to: i.studentId,
      glyph: InboxGlyph.money,
      title: '${i.title} is paid',
      body: 'Receipt ${i.receiptNo} is with your bills.',
      link: AppLink(LinkKind.invoice, id),
    );
    if (s.guardianId != null && s.guardianId != byId) {
      campus.inbox.send(
        to: s.guardianId!,
        glyph: InboxGlyph.money,
        title: '${i.title} is paid',
        body: 'Receipt ${i.receiptNo}.',
        link: AppLink(LinkKind.invoice, id),
      );
    }
    commit();
  }

  /// Reminds the guardian, or the student if there is none, of a bill. Does
  /// nothing when a reminder went out today already.
  void remind(String id) {
    final i = byId(id);
    if (i.status != InvoiceStatus.due || i.remindedToday(now)) return;
    i.remindedAt = now;
    final s = campus.people.byId(i.studentId);
    campus.inbox.send(
      to: s.guardianId ?? i.studentId,
      glyph: InboxGlyph.money,
      title: i.overdue(now) ? '${i.title} is overdue' : '${i.title} is due soon',
      body: '${Fmt.rupees(i.amount)} for ${s.first}.',
      link: AppLink(LinkKind.invoice, id),
    );
    commit();
  }

  /// Sets the concession on a bill to [off] rupees, in place of an earlier one.
  /// If nothing is left to pay, the bill is waived.
  void concede(String id, int off, String reason) {
    final i = byId(id), amount = off.clamp(0, i.gross);
    // It may have been paid meanwhile.
    if (i.status != InvoiceStatus.due || i.concession == amount && i.concessionReason == reason) {
      return;
    }
    i
      ..concession = amount
      ..concessionReason = reason;
    if (i.amount <= 0) i.status = InvoiceStatus.waived;
    campus.inbox.send(
      to: campus.people.byId(i.studentId).guardianId ?? i.studentId,
      glyph: InboxGlyph.money,
      title: '${Fmt.rupees(amount)} taken off ${i.title}',
      body:
          '$reason. ${i.amount <= 0 ? 'Nothing is left to pay.' : '${Fmt.rupees(i.amount)} is left to pay.'}',
      link: AppLink(LinkKind.invoice, id),
    );
    commit();
  }

  Invoice raise({
    required String studentId,
    required String title,
    required List<InvoiceLine> lines,
    required DateTime due,
  }) {
    final i = Invoice(
      id: campus.nextId('iv'),
      studentId: studentId,
      title: title,
      lines: lines,
      due: due,
    );
    all.insert(0, i);
    campus.inbox.send(
      to: campus.people.byId(studentId).guardianId ?? studentId,
      glyph: InboxGlyph.money,
      title: 'New bill: $title',
      body: '${Fmt.rupees(i.amount)}, due ${Fmt.onDay(i.due, now)}.',
      link: AppLink(LinkKind.invoice, i.id),
    );
    commit();
    return i;
  }

  @override
  void seed() {
    final t = campus.clock.today;
    DateTime day(int d) => DateTime(t.year, t.month, t.day + d);
    all
      ..clear()
      ..addAll([
        Invoice(
          id: 'iv-1',
          studentId: Cast.student,
          title: 'Tuition, this semester',
          due: day(-46),
          lines: const [
            InvoiceLine('Tuition', 84000),
            InvoiceLine('Laboratory', 6500),
            InvoiceLine('Library', 2000),
          ],
          status: InvoiceStatus.paid,
          paidAt: day(-52).add(const Duration(hours: 19, minutes: 14)),
          method: 'UPI',
        ),
        Invoice(
          id: 'iv-2',
          studentId: Cast.student,
          title: 'Mess fee, this quarter',
          due: day(6),
          lines: const [InvoiceLine('Meals, 90 days', 9200), InvoiceLine('Steam and gas', 600)],
        ),
        Invoice(
          id: 'iv-3',
          studentId: Cast.student,
          title: 'Exam fee',
          due: day(12),
          lines: const [InvoiceLine('Five papers', 2500)],
        ),
      ]);
    final d = Dice(211);
    var n = 10;
    for (final p in campus.people.students) {
      if (p.id == Cast.student || !d.chance(.55)) continue;
      final hosteller = p.room != null;
      final due = d.between(-12, 16);
      final settled = d.chance(.58);
      all.add(
        Invoice(
          id: 'iv-${n++}',
          studentId: p.id,
          title: hosteller ? 'Mess fee, this quarter' : 'Tuition, second half',
          due: day(due),
          lines: hosteller
              ? const [InvoiceLine('Meals, 90 days', 9200), InvoiceLine('Steam and gas', 600)]
              : const [InvoiceLine('Tuition', 42000), InvoiceLine('Laboratory', 3200)],
          status: settled ? InvoiceStatus.paid : InvoiceStatus.due,
          paidAt: settled ? day(-d.between(0, 13)).add(Duration(minutes: 540 + d.next(560))) : null,
          method: settled ? d.pick(const ['UPI', 'Card', 'Net banking', 'Cash']) : null,
        ),
      );
    }
    _paidInApp.clear();
    rolls.clear();
    daily
      ..clear()
      ..addAll([
        for (var i = 13; i >= 0; i--)
          all
                  .where((v) => v.paidAt != null && sameDay(v.paidAt!, day(-i)))
                  .fold(0, (s, v) => s + v.amount) +
              (i == 0 ? 0 : d.between(2, 9) * 4100),
      ]);
    notifyListeners();
  }

  @override
  Json toJson() => {
    'daily': daily,
    'inapp': _paidInApp.toList(),
    'rolls': [for (final r in rolls) toMs(r)],
    'all': [
      for (final i in all)
        {
          'id': i.id,
          'who': i.studentId,
          't': i.title,
          'l': [
            for (final l in i.lines) [l.what, l.amount],
          ],
          'd': toMs(i.due),
          's': i.status.name,
          'p': toMs(i.paidAt),
          'm': i.method,
          'c': i.concession,
          'cr': i.concessionReason,
          'r': toMs(i.remindedAt),
        },
    ],
  };

  @override
  void fromJson(Json json) {
    daily
      ..clear()
      ..addAll((json['daily'] as List).cast<int>());
    _paidInApp
      ..clear()
      ..addAll((json['inapp'] as List).cast<String>());
    rolls
      ..clear()
      ..addAll([for (final r in json['rolls'] as List? ?? const []) fromMs(r)!]);
    all
      ..clear()
      ..addAll(
        listOf(
          json['all'],
          (j) => Invoice(
            id: j['id'] as String,
            studentId: j['who'] as String,
            title: j['t'] as String,
            lines: [for (final l in j['l'] as List) InvoiceLine(l[0] as String, l[1] as int)],
            due: fromMs(j['d'])!,
            status: enumOf(InvoiceStatus.values, j['s'], InvoiceStatus.due),
            paidAt: fromMs(j['p']),
            method: j['m'] as String?,
            concession: j['c'] as int,
            concessionReason: j['cr'] as String?,
            remindedAt: fromMs(j['r']),
          ),
        ),
      );
    notifyListeners();
  }
}
