import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/providers.dart';
import 'routine_learner.dart';

/// Habits detected in the local command log (v2 spec 3.2).
///
/// Recomputed whenever the control node changes — every logged command writes
/// there, so this refreshes exactly when new evidence arrives.
final learnedRoutinesProvider = Provider<List<LearnedRoutine>>((ref) {
  final store = ref.watch(historyStoreProvider);
  ref.watch(controlProvider);
  if (store == null) return const [];
  return RoutineLearner.detect(store.events);
});

/// The single routine worth suggesting right now, or null. Anything the user
/// dismissed stays quiet for 7 days (spec 3.2).
final routineSuggestionProvider = Provider<LearnedRoutine?>((ref) {
  final store = ref.watch(historyStoreProvider);
  if (store == null) return null;
  for (final routine in ref.watch(learnedRoutinesProvider)) {
    if (!store.isDismissed(routine.key)) return routine;
  }
  return null;
});
