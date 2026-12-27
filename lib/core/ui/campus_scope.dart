import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../campus/campus.dart';
import '../campus/session.dart';

/// Makes the campus and each of its stores available below. Watch the stores a
/// widget shows, for example `context.watch<OutpassStore>()`.
///
/// Put another one around something that can be covered, such as a tab. While it
/// is out of sight, changes in the stores do not rebuild it. They reach it all
/// at once when it is seen again. Otherwise every stamp and every minute would
/// rebuild all the tabs, often just as an animation starts in front of them.
class CampusScope extends StatefulWidget {
  const CampusScope({super.key, required this.campus, required this.session, required this.child});
  final Campus campus;
  final Session session;
  final Widget child;

  @override
  State<CampusScope> createState() => _CampusScopeState();
}

class _CampusScopeState extends State<CampusScope> {
  bool _seen = true;

  /// The stores that changed while this was out of sight. Their watchers have not
  /// been told yet.
  final _waiting = <InheritedContext<Object?>>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _seen = TickerMode.valuesOf(context).enabled;
    if (!_seen) return;
    for (final store in _waiting) {
      store.markNeedsNotifyDependents();
    }
    _waiting.clear();
  }

  InheritedProvider<T> _news<T extends Listenable>(T store) => InheritedProvider.value(
    value: store,
    startListening: (scope, store) {
      void hear() => _seen ? scope.markNeedsNotifyDependents() : _waiting.add(scope);
      store.addListener(hear);
      return () {
        store.removeListener(hear);
        _waiting.remove(scope);
      };
    },
  );

  @override
  Widget build(BuildContext context) {
    final campus = widget.campus;
    return MultiProvider(
      providers: [
        Provider.value(value: campus),
        _news(widget.session),
        _news(campus.clock),
        _news(campus.people),
        _news(campus.inbox),
        _news(campus.timetable),
        _news(campus.leave),
        _news(campus.attendance),
        _news(campus.work),
        _news(campus.exams),
        _news(campus.polls),
        _news(campus.blackboards),
        _news(campus.outpass),
        _news(campus.hostel),
        _news(campus.jobs),
        _news(campus.gate),
        _news(campus.safety),
        _news(campus.canteen),
        _news(campus.wallet),
        _news(campus.finance),
        _news(campus.library),
        _news(campus.transit),
        _news(campus.health),
        _news(campus.admissions),
        _news(campus.board),
        _news(campus.outages),
        _news(campus.chat),
        _news(campus.papers),
        _news(campus.grove),
      ],
      child: widget.child,
    );
  }
}
