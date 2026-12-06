// PLACEHOLDER — replaced by `flutterfire configure`.
//
// Running `flutterfire configure --project=<your-firebase-project-id>` in the
// project folder overwrites this file with the real settings for each
// platform (see README → "Firebase setup"). Until then, the app starts on a
// screen that explains what is missing instead of crashing.
import 'package:firebase_core/firebase_core.dart';

class DefaultFirebaseOptions {
  DefaultFirebaseOptions._();

  static FirebaseOptions get currentPlatform {
    throw UnsupportedError(
      'Firebase is not configured yet. Run `flutterfire configure` in the '
      'project folder (see README).',
    );
  }
}
