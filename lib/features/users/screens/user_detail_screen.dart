import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/layout/app_shell.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';
import '../../billing/widgets/memberships_card.dart';
import '../data/users_repository.dart';
import '../models/user.dart';
import '../providers/users_providers.dart';
import '../widgets/user_widgets.dart';

final _dateFmt = DateFormat('dd MMM yyyy');
const _maxPhotoBytes = 2 * 1024 * 1024;

class UserDetailScreen extends ConsumerWidget {
  const UserDetailScreen({super.key, required this.code});
  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(userProvider(code))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(ApiException.from(e).message),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => context.go('/users'),
                  child: const Text('Back to users'),
                ),
              ],
            ),
          ),
          data: (u) => _Detail(user: u),
        );
  }
}

class _Detail extends ConsumerStatefulWidget {
  const _Detail({required this.user});
  final User user;

  @override
  ConsumerState<_Detail> createState() => _DetailState();
}

class _DetailState extends ConsumerState<_Detail> {
  bool _busy = false;

  User get u => widget.user;

  Future<void> _toggleStatus() async {
    final target = u.isActive ? UserStatus.inactive : UserStatus.active;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          u.isActive
              ? 'Deactivate ${u.displayCode}?'
              : 'Activate ${u.displayCode}?',
        ),
        content: Text(
          u.isActive
              ? '${u.fullName} will be marked inactive. History is kept and they can be activated again.'
              : '${u.fullName} will be marked active.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: u.isActive
                ? FilledButton.styleFrom(backgroundColor: AppColors.danger)
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(u.isActive ? 'Deactivate' : 'Activate'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(
      () => ref.read(usersRepositoryProvider).setStatus(u.personCode, target),
      u.isActive ? 'Marked inactive' : 'Marked active',
    );
  }

  Future<void> _uploadPhoto() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png'],
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (bytes.length > _maxPhotoBytes) {
      showSnack(context, 'Photo must be 2 MB or smaller', error: true);
      return;
    }
    await _run(
      () => ref
          .read(usersRepositoryProvider)
          .uploadPhoto(u.personCode, bytes, file.name),
      'Photo updated',
    );
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      invalidateUsers(ref, u.personCode);
      showSnack(context, success);
    } catch (e) {
      if (mounted) {
        showSnack(context, ApiException.from(e).message, error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 16 : 28),
      children: [
        PageHeader(
          leading: IconButton(
            onPressed: () => context.go('/users'),
            icon: const Icon(Icons.arrow_back),
          ),
          title: 'User details',
          actions: [
            OutlinedButton.icon(
              onPressed: _busy ? null : _toggleStatus,
              icon: Icon(
                u.isActive
                    ? Icons.pause_circle_outline
                    : Icons.play_circle_outline,
                size: 18,
              ),
              label: Text(u.isActive ? 'Deactivate' : 'Activate'),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              onPressed: _busy
                  ? null
                  : () => context.go('/users/${u.personCode}/edit'),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _header(),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) {
            final cards = <Widget>[
              if (u.role == Role.member)
                MembershipsCard(memberCode: u.personCode, canSell: u.isActive),
              SectionCard(
                title: 'Personal',
                icon: Icons.person_outline,
                child: _kv({
                  'Gender': u.gender.label,
                  'Date of birth':
                      '${_dateFmt.format(u.dateOfBirth)} (${u.age} yrs)',
                  'Blood group': u.bloodGroup,
                  'Joined': _dateFmt.format(u.joiningDate),
                }),
              ),
              SectionCard(
                title: 'Contact',
                icon: Icons.call_outlined,
                child: _kv({
                  'Mobile': u.mobile,
                  'Email': u.email,
                  'Emergency contact':
                      '${u.emergencyContactName} · ${u.emergencyContactMobile}',
                }),
              ),
              SectionCard(
                title: 'Address',
                icon: Icons.home_outlined,
                child: _kv({'Address': u.fullAddress}),
              ),
              if (u.role == Role.member)
                SectionCard(
                  title: 'Member details',
                  icon: Icons.favorite_border,
                  child: _kv({
                    'Occupation': u.occupation,
                    'Organization': u.organization,
                    'How they found us': u.sourceOfDiscovery,
                    'Referred by': [
                      u.referredByPersonCode,
                      u.referredByName,
                    ].whereType<String>().join(' · '),
                  }),
                ),
              if (u.role == Role.trainer)
                SectionCard(
                  title: 'Trainer details',
                  icon: Icons.fitness_center,
                  child: _kv({'Specialization': u.specialization}),
                ),
              SectionCard(
                title: 'Photo history',
                icon: Icons.photo_library_outlined,
                child: _PhotoHistory(code: u.personCode),
              ),
            ];
            final cols = c.maxWidth >= 900 ? 2 : 1;
            final w = (c.maxWidth - 16 * (cols - 1)) / cols;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final card in cards) SizedBox(width: w, child: card),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _header() {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Pastel.violet.bg,
              Pastel.rose.bg.withValues(alpha: 0.6),
              Colors.white,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 600 ? 16 : 24,
        ),
        child: Row(
          children: [
            Stack(
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.plum.withValues(alpha: 0.15),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: UserAvatar(
                    u,
                    size: MediaQuery.sizeOf(context).width < 600 ? 72 : 104,
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Material(
                    color: AppColors.plum,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Upload photo (JPEG/PNG, max 2 MB)',
                      onPressed: _busy ? null : _uploadPhoto,
                      icon: const Icon(
                        Icons.photo_camera_outlined,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(width: MediaQuery.sizeOf(context).width < 600 ? 14 : 24),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    u.fullName,
                    style: MediaQuery.sizeOf(context).width < 600
                        ? Theme.of(context).textTheme.titleLarge
                        : Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SelectableText(
                        u.displayCode,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.plum,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Copy member ID',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.copy_rounded,
                          size: 16,
                          color: AppColors.plum,
                        ),
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: u.displayCode),
                          );
                          if (mounted) {
                            showSnack(context, 'Copied ${u.displayCode}');
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      RoleBadge(u.role),
                      StatusBadge(u.status),
                      PastelBadge('${u.age} yrs', Pastel.grey),
                      PastelBadge(
                        u.bloodGroup,
                        Pastel.rose,
                        icon: Icons.water_drop,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_busy) const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }

  Widget _kv(Map<String, String?> m) {
    return Column(
      children: [
        for (final e in m.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: MediaQuery.sizeOf(context).width < 600 ? 110 : 150,
                  child: Text(
                    e.key,
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                ),
                Expanded(
                  child: Text(
                    (e.value == null || e.value!.isEmpty) ? '—' : e.value!,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PhotoHistory extends ConsumerWidget {
  const _PhotoHistory({required this.code});
  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(userPhotosProvider(code))
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text(ApiException.from(e).message),
          data: (photos) {
            if (photos.isEmpty) {
              return const Text(
                'No photos yet. Use the camera button to upload one.',
                style: TextStyle(color: AppColors.textMuted),
              );
            }
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final p in photos)
                  Column(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: p.current
                                ? AppColors.plum
                                : AppColors.border,
                            width: p.current ? 2 : 1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            UsersRepository.photoByIdUrl(code, p.photoId),
                            width: 72,
                            height: 72,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const SizedBox(
                              width: 72,
                              height: 72,
                              child: Icon(Icons.broken_image_outlined),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        p.current
                            ? 'Current'
                            : DateFormat('dd MMM yy').format(p.createdAt),
                        style: TextStyle(
                          fontSize: 11,
                          color: p.current
                              ? AppColors.plum
                              : AppColors.textMuted,
                          fontWeight: p.current ? FontWeight.w600 : null,
                        ),
                      ),
                    ],
                  ),
              ],
            );
          },
        );
  }
}
