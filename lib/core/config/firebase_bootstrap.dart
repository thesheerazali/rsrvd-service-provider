import 'package:firebase_core/firebase_core.dart';

import '../services/app_log.dart';
import 'app_env.dart';
import 'firebase/firebase_options_staging.dart' as staging;

/// Safe Firebase entry point. Call from `main()` before repositories that
/// need Auth/Firestore.
///
/// Staging (`rsrvd-1ea30`) is wired. Prod options are added later when the
/// prod project exists — screens/repos do not need to change.
abstract final class FirebaseBootstrap {
  static const String _tag = 'FIREBASE';

  static Future<void> init() async {
    if (!AppEnv.firebaseConfigured) {
      AppLog.i(
        'Firebase skipped (FIREBASE_CONFIGURED=false) env=${AppEnv.raw}',
        tag: _tag,
      );
      return;
    }

    if (AppEnv.isProd) {
      // TODO(firebase): after prod project — generate
      // firebase_options_prod.dart and initialize with those options.
      AppLog.w(
        'FIREBASE_CONFIGURED=true but prod options are not wired yet — '
        'use APP_ENV=staging until the prod project is shared',
        tag: _tag,
      );
      return;
    }

    await Firebase.initializeApp(
      options: staging.DefaultFirebaseOptions.currentPlatform,
    );
    AppLog.i('Firebase initialized env=${AppEnv.raw}', tag: _tag);
  }
}
