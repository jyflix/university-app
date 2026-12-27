import '../../../core/core.dart';

/// Asks for how long [supply] will be off in [place], and why. Gives both back,
/// or null when the sheet was closed and it stays on.
Future<(Duration, String)?> askToSwitchOff(BuildContext context, Supply supply, Place place) =>
    showCampusSheet<(Duration, String)>(
      context,
      title: '${supply.gone} in ${place.name}?',
      lead: 'Everyone there reads it at once, with the time it is back.',
      builder: (_) => _OffSheet(supply),
    );

class _OffSheet extends StatefulWidget {
  const _OffSheet(this.supply);
  final Supply supply;

  @override
  State<_OffSheet> createState() => _OffSheetState();
}

class _OffSheetState extends State<_OffSheet> {
  final _why = TextEditingController();
  int _minutes = 60;

  static const _long = {30: '30 min', 60: '1 hour', 120: '2 hours', 240: '4 hours'};

  late final _usual = switch (widget.supply) {
    Supply.water => const ['The tank is being cleaned', 'A pipe has burst', 'A new tap goes in'],
    Supply.power => const [
      'Work on the wiring',
      'The fuse box is being changed',
      'The meter is being tested',
    ],
    Supply.wifi => const [
      'A new router goes in',
      'The cable is cut',
      'An update that takes a while',
    ],
  };

  @override
  void dispose() {
    _why.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ChoiceBar(options: _long, value: _minutes, onChanged: (m) => setState(() => _minutes = m)),
      const SizedBox(height: 18),
      ChoiceWrap(
        options: {for (final w in _usual) w: w},
        isOn: (w) => w == _why.text,
        onTap: (w) => setState(() => _why.text = w),
      ),
      const SizedBox(height: 14),
      CampusField(
        label: 'Or in your own words',
        controller: _why,
        hint: 'What has to be done',
        maxLength: 60,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 6),
      CampusButton(
        'Switch the ${widget.supply == Supply.wifi ? 'Wi-Fi' : widget.supply.label.toLowerCase()} off',
        icon: Icons.power_settings_new_rounded,
        onTap: _why.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, (Duration(minutes: _minutes), _why.text.trim())),
      ),
    ],
  );
}
