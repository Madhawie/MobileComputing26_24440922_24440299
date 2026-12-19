import 'package:integration_test/integration_test_driver.dart';

/// Driver for `flutter drive` (profile builds, for timings). The experiments
/// run for hours, so the default 20-minute limit is raised.
Future<void> main() => integrationDriver(timeout: const Duration(hours: 8));
