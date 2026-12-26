import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import 'dashboard_data.dart';

/// Small round photo (or initials) for list rows.
class MemberAvatar extends StatelessWidget {
  const MemberAvatar(this.code, this.name, this.photoId, {super.key});
  final String code, name;
  final String? photoId;

  @override
  Widget build(BuildContext context) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    final fallback = CircleAvatar(
      radius: 18,
      backgroundColor: Pastel.rose.bg,
      child: Text(
        initials,
        style: TextStyle(
          color: Pastel.rose.fg,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
    if (photoId == null) return fallback;
    return ClipOval(
      child: Image.network(
        '${AppConfig.apiBaseUrl}/users/$code/photos/$photoId',
        width: 36,
        height: 36,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

/// Expiring membership with a Renew button (opens New membership pre-filled).
class ExpiringTile extends StatelessWidget {
  const ExpiringTile(this.r, {super.key, this.padding = EdgeInsets.zero});
  final ExpiringRow r;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 600;
    return InkWell(
      onTap: () => context.go('/users/${r.personCode}'),
      child: Padding(
        padding: padding.add(const EdgeInsets.symmetric(vertical: 10)),
        child: Row(
          children: [
            MemberAvatar(r.personCode, r.name, r.photoId),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${r.displayCode} · ${r.programName} · ends ${dateFmt.format(r.endDate)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            if (wide) ...[
              const SizedBox(width: 8),
              PastelBadge(
                r.daysLeft <= 1 ? 'Last day' : '${r.daysLeft} days',
                r.daysLeft <= 2 ? Pastel.rose : Pastel.amber,
              ),
            ],
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: () => context.go(
                '/sales/new?member=${r.personCode}&plan=${r.planId}',
              ),
              child: const Text('Renew'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Member whose last membership ended recently with nothing after it.
class LapsedTile extends StatelessWidget {
  const LapsedTile(this.r, {super.key, this.padding = EdgeInsets.zero});
  final LapsedRow r;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.go('/users/${r.personCode}'),
      child: Padding(
        padding: padding.add(const EdgeInsets.symmetric(vertical: 10)),
        child: Row(
          children: [
            MemberAvatar(r.personCode, r.name, r.photoId),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${r.displayCode} · ${r.programName} ended ${dateFmt.format(r.endedOn)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PastelBadge('${r.daysAgo}d ago', Pastel.grey),
          ],
        ),
      ),
    );
  }
}
