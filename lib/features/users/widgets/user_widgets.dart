import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';
import '../data/users_repository.dart';
import '../models/user.dart';

class RoleBadge extends StatelessWidget {
  const RoleBadge(this.role, {super.key});
  final Role role;
  @override
  Widget build(BuildContext context) => PastelBadge(role.label, role.pastel);
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final UserStatus status;
  @override
  Widget build(BuildContext context) => PastelBadge(
    status.label,
    status == UserStatus.active ? Pastel.green : Pastel.grey,
    icon: Icons.circle,
  );
}

/// Round photo, or initials on a pastel background when there is no photo.
class UserAvatar extends StatelessWidget {
  const UserAvatar(this.user, {super.key, this.size = 36});
  final User user;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = user.name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: user.role.pastel.bg,
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: TextStyle(
          color: user.role.pastel.fg,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.36,
        ),
      ),
    );
    if (user.currentPhotoId == null) return fallback;
    return ClipOval(
      child: Image.network(
        // URL changes with every upload, so a new photo is never served from cache.
        UsersRepository.photoByIdUrl(user.personCode, user.currentPhotoId!),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.pastel,
  });
  final String label;
  final String value;
  final IconData icon;
  final Pastel pastel;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: pastel.bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: pastel.fg, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
