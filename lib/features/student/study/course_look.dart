import '../../../core/core.dart';

/// What students call their courses. Short enough for a petal or a band in
/// the week.
extension CourseLook on Course {
  String get nick => switch (code) {
        'CS201' => 'Data',
        'CS203' => 'Comp Org',
        'CS205' => 'Discrete',
        'MA202' => 'Stats',
        'HS204' => 'Econ',
        'CS207' => 'Lab',
        'EN205' => 'Writing',
        _ => name.split(' ').first,
      };
}
