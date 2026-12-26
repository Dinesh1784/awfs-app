import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/programs_repository.dart';
import '../models/program.dart';

final programsProvider = FutureProvider.autoDispose<List<Program>>(
  (ref) => ref.watch(programsRepositoryProvider).list(),
);
