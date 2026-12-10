import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/session_sources.dart';
import '../domain/session_repository.dart';

final sessionRepositoryProvider = Provider<SessionRepository>(
  (ref) => const DemoSession(),
);
