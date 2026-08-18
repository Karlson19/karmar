import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'providers/providers.dart';
import 'services/history_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase reads its config from the native google-services.json (Android) /
  // GoogleService-Info.plist (iOS) that Karl & Marcel add. If that file is
  // missing the app still launches and shows a calm setup message rather than a
  // crash (see [KarmarApp]).
  Object? initError;
  try {
    await Firebase.initializeApp();
  } catch (e) {
    initError = e;
  }

  // Local history for the charts and the routine learner. If Hive can't open
  // (rare, e.g. no writable storage) the app still runs — history is simply
  // unavailable rather than the app refusing to start.
  HistoryStore? history;
  try {
    history = await HistoryStore.open();
  } catch (_) {
    history = null;
  }

  runApp(
    ProviderScope(
      overrides: [historyStoreProvider.overrideWithValue(history)],
      child: KarmarApp(initError: initError),
    ),
  );
}
