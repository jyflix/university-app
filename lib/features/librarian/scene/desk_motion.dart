import '../../../core/core.dart';

/// Everything on the desk that moves from frame to frame, in units.
class DeskMotion extends ChangeNotifier {
  /// Where the date stamp stands, or hovers [lift] units above.
  Offset stamp = Offset.zero;
  double lift = 0;

  /// How far its handle is pushed down on the spring, 0 to 1.
  double press = 0;

  /// How many days the wheels are ahead of today.
  double days = 0;

  /// The date stands on the slip.
  bool inked = false;

  /// The slip jumping under the blow, 0 to 1.
  double jolt = 0;

  /// The slip goes into the book and the book into a hand, 0 to 1.
  double handed = 0;

  /// How far a returned book has been pushed towards the slit.
  double push = 0;

  /// The returned book sliding into its gap on the shelf, 0 to 1. Null while
  /// none is.
  double? shelved;

  /// A book and its slip landing on the mat, 0 to 1.
  double laid = 1;

  /// The bell ringing, 1 to 0.
  double ring = 0;

  void tell() => notifyListeners();
}
