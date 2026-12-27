import '../../../core/core.dart';
import '../../shared/applicants/words.dart';

/// The letter that offers somebody a place. It is signed here and flies up to
/// the registrar, who puts the seal on it. Opened again later, it shows how far
/// it has come.
class OfferPage extends StatefulWidget {
  const OfferPage(this.id, {super.key});
  final String id;

  @override
  State<OfferPage> createState() => _OfferPageState();
}

class _OfferPageState extends State<OfferPage> {
  final _letter = GlobalKey();
  final _face = GlobalKey();
  final _scroll = PageScroll();
  bool _signed = false;

  /// Whether the signature has dried. Only then can the letter be sent.
  bool _dry = false;

  /// From where to where the letter flies as a paper plane, or null while it
  /// has not been sent.
  (Rect, Offset)? _flight;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _sign() {
    setState(() => _signed = true);
    if (context.calm) _dries();
  }

  void _dries() {
    if (!mounted || _dry) return;
    setState(() => _dry = true);
  }

  Future<void> _send() async {
    Buzz.thud(context);
    if (context.calm) return _landed();
    if (_scroll.offset > 0) {
      await _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    }
    if (!mounted || _flight != null) return;
    Rect? on(GlobalKey k) => switch (k.currentContext?.findRenderObject()) {
      final RenderBox box =>
        box.localToGlobal(Offset.zero, ancestor: context.findRenderObject()) & box.size,
      _ => null,
    };

    final from = on(_letter), to = on(_face);
    // Somebody has scrolled the letter or the face out of sight. It is sent all
    // the same, only without the flight.
    if (from == null || to == null) return _landed();
    setState(() => _flight = (from, to.center));
  }

  void _landed() {
    final campus = context.campus, a = campus.admissions.byId(widget.id);
    Navigator.of(context).pop();
    campus.admissions.signOffer(a.id);
    if (a.atRegistrar) {
      say(
        context,
        '${campus.people.persona(Role.admin).first} has the offer for ${a.first}',
        icon: Icons.send_rounded,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AdmissionStore>().all.where((a) => a.id == widget.id).firstOrNull;
    if (a == null) {
      return const GonePage(
        title: 'Offer',
        line: 'The file is gone, and the letter with it.',
        action: 'See all files',
        link: AppLink(LinkKind.applicant),
      );
    }
    final out = a.stage.index >= Stage.offered.index, sent = out || a.atRegistrar;
    final registrar = context.campus.people.persona(Role.admin);
    return Stack(
      children: [
        CampusPage(
          title: 'The offer',
          controller: _scroll,
          footer: sent && _flight == null
              ? null
              : Swap(
                  child: KeyedSubtree(
                    key: ValueKey(_signed),
                    child: _signed
                        ? CampusButton(
                            'Send it to ${registrar.first}',
                            icon: Icons.send_rounded,
                            busy: _flight != null,
                            onTap: _dry ? _send : null,
                          )
                        : CampusButton('Sign it', icon: Icons.draw_rounded, onTap: _sign),
                  ),
                ),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  if (out)
                    FaceAvatar(a.face, size: 40, seed: stableHash(a.id))
                  else
                    FaceAvatar.of(registrar, key: _face, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      out
                          ? 'With ${a.first} since it was sealed'
                          : (sent
                                ? '${registrar.first} has it on the desk'
                                : '${registrar.first} seals it, then ${a.first} gets it'),
                      style: T.body.weight(540).tint(context.hues.inkSoft),
                    ),
                  ),
                ],
              ),
            ),
            Opacity(
              opacity: _flight == null ? 1 : 0,
              child: Unfold(
                key: _letter,
                child: OfferLetter(a, signed: sent || _signed, sealed: out, onSigned: _dries),
              ),
            ),
          ],
        ),
        if (_flight case (final from, final to)?)
          Positioned.fill(
            child: PlaneFlight(from: from, to: to, tone: Paper.white.of(context), onDone: _landed),
          ),
      ],
    );
  }
}
