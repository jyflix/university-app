import '../../../core/core.dart';

/// Everything on the desk that moves from frame to frame. Lengths are in the
/// units of `DeskPlan`. Whoever changes a value calls [tell] afterwards.
class DeskMotion extends ChangeNotifier {
  /// Where the date stamp stands, or hovers [lift] units above.
  Offset stamp = Offset.zero;
  double lift = 0;

  /// How far its handle is pushed down on the spring, 0 to 1.
  double press = 0;

  /// How many days the wheels are ahead of today.
  double days = 0;

  /// Whether the date has been stamped on the slip.
  bool inked = false;

  /// How far the slip is through its jump under the blow, 0 to 1.
  double jolt = 0;

  /// How far the book has been handed over, 0 to 1: the slip goes into the
  /// book, and the book to the reader.
  double handed = 0;

  /// How far a returned book has been pushed towards the slit.
  double push = 0;

  /// How far a returned book has slid into its gap on the shelf, 0 to 1. Null
  /// while there is none.
  double? shelved;

  /// How far a new book and its slip have landed on the mat, 0 to 1.
  double laid = 1;

  /// How strongly the bell still rings, from 1 down to 0.
  double ring = 0;

  void tell() => notifyListeners();
}
