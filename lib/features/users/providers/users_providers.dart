import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/users_repository.dart';
import '../models/user.dart';

/// Current list filters.
class UsersQuery {
  const UsersQuery({this.text = '', this.role, this.status, this.page = 0});
  final String text;
  final Role? role;
  final UserStatus? status;
  final int page;

  UsersQuery copyWith({
    String? text,
    Role? Function()? role,
    UserStatus? Function()? status,
    int? page,
  }) => UsersQuery(
    text: text ?? this.text,
    role: role != null ? role() : this.role,
    status: status != null ? status() : this.status,
    page: page ?? this.page,
  );
}

class UsersQueryNotifier extends Notifier<UsersQuery> {
  @override
  UsersQuery build() => const UsersQuery();

  void setText(String t) => state = state.copyWith(text: t, page: 0);
  void setRole(Role? r) => state = state.copyWith(role: () => r, page: 0);
  void setStatus(UserStatus? s) =>
      state = state.copyWith(status: () => s, page: 0);
  void setPage(int p) => state = state.copyWith(page: p);
}

final usersQueryProvider = NotifierProvider<UsersQueryNotifier, UsersQuery>(
  UsersQueryNotifier.new,
);

final usersPageProvider = FutureProvider.autoDispose<PageResult<User>>((ref) {
  final q = ref.watch(usersQueryProvider);
  return ref
      .watch(usersRepositoryProvider)
      .list(query: q.text, role: q.role, status: q.status, page: q.page);
});

final userStatsProvider = FutureProvider.autoDispose<UserStats>(
  (ref) => ref.watch(usersRepositoryProvider).stats(),
);

final userProvider = FutureProvider.autoDispose.family<User, String>(
  (ref, code) => ref.watch(usersRepositoryProvider).get(code),
);

final userPhotosProvider = FutureProvider.autoDispose
    .family<List<PhotoInfo>, String>(
      (ref, code) => ref.watch(usersRepositoryProvider).photos(code),
    );

/// Refresh list + stats after any change.
void invalidateUsers(WidgetRef ref, [String? code]) {
  ref.invalidate(usersPageProvider);
  ref.invalidate(userStatsProvider);
  if (code != null) {
    ref.invalidate(userProvider(code));
    ref.invalidate(userPhotosProvider(code));
  }
}
