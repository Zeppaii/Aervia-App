import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/entry_state.dart';
import '../../../app/theme/design_tokens.dart';
import '../../../core/design/feedback.dart';
import '../../../core/design/fields.dart';
import '../../../core/design/layout.dart';

import '../../booking/domain/booking_draft.dart';
import '../../booking/data/booking_repository.dart';
import '../data/travel_library.dart';

import '../../payment/data/payment_repository.dart';
import '../../payment/domain/receipt.dart';

enum ProfilePage {
  overview('Profil'),
  personal('Informasi pribadi'),
  travellers('Penumpang tersimpan'),
  settings('Preferensi'),
  help('Tentang Aervia'),
  security('Keamanan akun'),
  support('Bantuan dan informasi');

  const ProfilePage(this.title);
  final String title;
}

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen(this.page, {super.key});
  final ProfilePage page;
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileState();
}

class _ProfileState extends ConsumerState<ProfileScreen> {
  bool busy = false;
  Future<void> act(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) showFeedback(context, 'Perubahan belum selesai. Coba lagi.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> editTraveller([SavedTraveller? saved]) async {
    final person = await showAerviaSheet<Traveller>(
      context,
      title: saved == null ? 'Tambah penumpang' : 'Edit penumpang',
      builder: (_) => _IdentityEditor(person: saved?.person, withBirth: true),
    );
    if (person == null || !mounted) return;
    await act(() async {
      await ref
          .read(libraryProvider)
          .putTraveller(saved?.id ?? newDraftId(), person);
      if (mounted) refreshTravellers();
    });
  }

  void refreshTravellers() {
    ref.invalidate(travellersListProvider);
    ref.invalidate(savedTravellersProvider);
    showFeedback(context, 'Daftar penumpang diperbarui.');
  }

  Future<void> remove(SavedTraveller t) async {
    if (!await confirmAction(
          context,
          title: 'Hapus penumpang?',
          message: 'Hapus ${t.person.name} dari daftar tersimpan?',
          confirmLabel: 'Hapus',
        ) ||
        !mounted) {
      return;
    }
    await act(() async {
      await ref.read(libraryProvider).deleteTraveller(t.id);
      if (mounted) refreshTravellers();
    });
  }

  Widget personal(PersonalProfile p, bool demo) {
    if (widget.page == ProfilePage.personal) {
      return DesignColumn(
        gap: 16,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Nama lengkap'),
            subtitle: Text(p.name),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              demo
                  ? 'Email contoh'
                  : p.contact.contains('@')
                  ? 'Email akun'
                  : 'Nomor HP akun',
            ),
            subtitle: SelectableText(p.contact),
          ),
          if (p.additionalPhone case final phone?)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Nomor HP akun'),
              subtitle: SelectableText(phone),
            ),
          OutlinedButton(
            onPressed: busy
                ? null
                : () async {
                    final result = await showAerviaSheet<Traveller>(
                      context,
                      title: 'Edit nama',
                      builder: (_) => _IdentityEditor(
                        person: Traveller(name: p.name),
                        withBirth: false,
                      ),
                    );
                    if (result != null && mounted) {
                      await act(() async {
                        await ref.read(libraryProvider).rename(result.name);
                        if (mounted) {
                          ref.invalidate(profileProvider);
                          showFeedback(context, 'Nama profil diperbarui.');
                        }
                      });
                    }
                  },
            child: const Text('Edit nama'),
          ),
        ],
      );
    }
    final initials = p.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s.characters.first)
        .join()
        .toUpperCase();
    final trips = ref.watch(tripsProvider);
    final saved = ref.watch(savedOptionsProvider);
    final now = DateTime.now().toUtc();
    String count(TripCategory category) => trips.when(
      data: (h) =>
          h.trips.where((r) => r.category(now) == category).length.toString(),
      loading: () => '…',
      error: (_, _) => '—',
    );
    Widget link(String title, IconData icon, VoidCallback open) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: context.ink.info),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right, size: 18),
      onTap: open,
    );
    return DesignColumn(
      gap: 8,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomPaint(
              painter: _PassportRing(context.ink.info),
              child: Padding(
                padding: const EdgeInsets.all(7),
                child: CircleAvatar(
                  radius: 28,
                  backgroundColor: context.ink.tint,
                  foregroundColor: context.ink.info,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      initials,
                      style: context.type.headlineSmall!.copyWith(
                        color: context.ink.info,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name,
                    style: context.type.headlineSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(p.contact, style: context.type.bodyMedium),
                  const SizedBox(height: 4),
                  Text(
                    demo ? 'Tamu · Demo perangkat' : 'Akun Aervia',
                    style: context.type.labelMedium!.copyWith(
                      color: context.ink.info,
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.push('/profile/personal'),
                    child: const Text('Edit profil'),
                  ),
                ],
              ),
            ),
          ],
        ),
        const Divider(),
        const SizedBox(height: 8),
        const SectionHeader('Ringkasan perjalanan'),
        Wrap(
          spacing: 24,
          runSpacing: 8,
          children: [
            for (final (label, value) in [
              ('Mendatang', count(TripCategory.upcoming)),
              ('Selesai', count(TripCategory.completed)),
              (
                'Tersimpan',
                saved.when(
                  data: (s) => s.length.toString(),
                  loading: () => '…',
                  error: (_, _) => '—',
                ),
              ),
            ])
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: context.type.headlineMedium),
                  Text(label, style: context.type.bodySmall),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        const Divider(),
        const SizedBox(height: 8),
        const SectionHeader('Kelola akun'),
        for (final (page, icon) in [
          (ProfilePage.personal, Icons.badge_outlined),
          (ProfilePage.travellers, Icons.group_outlined),
          (ProfilePage.security, Icons.shield_outlined),
          (ProfilePage.settings, Icons.tune),
        ])
          link(page.title, icon, () => context.push('/profile/${page.name}')),
        const Divider(),
        const SizedBox(height: 8),
        const SectionHeader('Perjalanan dan bantuan'),
        link(
          'Perjalanan saya',
          Icons.airplane_ticket_outlined,
          () => context.go('/trips'),
        ),
        link(
          'Penerbangan tersimpan',
          Icons.bookmark_outline,
          () => context.go('/saved'),
        ),
        link(
          'Bantuan dan informasi',
          Icons.help_outline,
          () => context.push('/profile/support'),
        ),
        link(
          'Tentang Aervia',
          Icons.info_outline,
          () => context.push('/profile/help'),
        ),
        const Divider(),
        TextButton.icon(
          onPressed: busy
              ? null
              : () => act(() => ref.read(entryProvider).leave()),
          icon: const Icon(Icons.logout),
          label: Text(demo ? 'Keluar dari demo' : 'Keluar'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final body = switch (page) {
      ProfilePage.overview || ProfilePage.personal =>
        ref
            .watch(profileProvider)
            .when(
              data: (p) => personal(p, ref.watch(entryProvider).demo),
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => TextButton(
                onPressed: () => ref.invalidate(profileProvider),
                child: const Text('Muat ulang profil'),
              ),
            ),
      ProfilePage.travellers => DesignColumn(
        gap: 16,
        children: [
          FilledButton.icon(
            onPressed: busy ? null : () => editTraveller(),
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Tambah penumpang'),
          ),
          ref
              .watch(travellersListProvider)
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => TextButton(
                  onPressed: () => ref.invalidate(travellersListProvider),
                  child: const Text('Muat ulang penumpang'),
                ),
                data: (rows) => DesignColumn(
                  children: [
                    if (rows.isEmpty)
                      const Text('Belum ada penumpang tersimpan.'),
                    for (final t in rows)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(t.person.name),
                        subtitle: Text(
                          MaterialLocalizations.of(context)
                              .formatFullDate(t.person.birth!),
                        ),
                        onTap: busy ? null : () => editTraveller(t),
                        trailing: IconButton(
                          tooltip: 'Hapus ${t.person.name}',
                          onPressed: busy ? null : () => remove(t),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ),
                  ],
                ),
              ),
        ],
      ),
      ProfilePage.settings => DesignColumn(
        gap: 16,
        children: [
          const SectionHeader('Tampilan'),
          for (final (mode, label) in [
            (ThemeMode.system, 'Ikuti sistem'),
            (ThemeMode.light, 'Terang'),
            (ThemeMode.dark, 'Gelap'),
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              selected: ref.watch(appearanceProvider) == mode,
              leading: Icon(
                ref.watch(appearanceProvider) == mode
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
              ),
              title: Text(label),
              onTap: busy
                  ? null
                  : () => act(
                      () => ref.read(appearanceProvider.notifier).choose(mode),
                    ),
            ),
          const Divider(),
          const SectionHeader('Bahasa dan mata uang'),
          const Text('Bahasa Indonesia · Rupiah (IDR)'),
        ],
      ),
      ProfilePage.security => DesignColumn(
        gap: 16,
        children: [
          const Icon(Icons.shield_outlined, size: 40),
          SectionHeader(
            ref.watch(entryProvider).demo ? 'Akses tamu' : 'Akses akun',
          ),
          Text(
            ref.watch(entryProvider).demo
                ? 'Perjalanan tamu disimpan di perangkat ini. Keluar dari demo setelah selesai menggunakan perangkat bersama.'
                : 'Gunakan email atau nomor HP yang terdaftar saat masuk. Untuk mengganti kata sandi, gunakan tautan pemulihan di halaman masuk.',
          ),
        ],
      ),
      ProfilePage.help => const DesignColumn(
        gap: 16,
        children: [
          SectionHeader('Aervia'),
          Text(
            'Cari penerbangan domestik, rencanakan perjalanan, dan simpan e-ticket di satu tempat.',
          ),
          Text(
            'Jadwal dan pembayaran di aplikasi ini merupakan simulasi. E-ticket demo tidak berlaku untuk boarding.',
          ),
        ],
      ),
      ProfilePage.support => const DesignColumn(
        gap: 16,
        children: [
          SectionHeader('Tentang aplikasi'),
          Text(
            'Aervia menggunakan jadwal penerbangan demo dan simulasi pembayaran. Itinerari demo tidak berlaku untuk boarding.',
          ),
          SectionHeader('Membuka tiket'),
          Text(
            'Buka Perjalanan, pilih booking, lalu ketuk Lihat e-ticket. Pilih penumpang dan segmen untuk melihat tiketnya.',
          ),
          SectionHeader('Privasi perangkat'),
          Text(
            'Profil demo digunakan bersama oleh pengguna demo di perangkat ini. Cache tiket akun hanya dibuka untuk akun yang sedang masuk.',
          ),
        ],
      ),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(page.title),
        leading: page != ProfilePage.overview && !Navigator.canPop(context)
            ? BackButton(onPressed: () => context.go('/profile'))
            : null,
      ),
      body: SafeArea(
        child: ContentWidth(
          child: ListView(
            key: PageStorageKey(page),
            padding: const EdgeInsets.all(20),
            children: [body],
          ),
        ),
      ),
    );
  }
}

class _PassportRing extends CustomPainter {
  const _PassportRing(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero), radius = size.shortestSide / 2;
    final paint = Paint()
      ..color = color.withValues(alpha: .55)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 32; i++) {
      final angle = i * math.pi / 16;
      final unit = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + unit * (radius - 1),
        center + unit * (radius - (i % 4 == 0 ? 6 : 3)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_PassportRing old) => color != old.color;
}

class _IdentityEditor extends StatefulWidget {
  const _IdentityEditor({required this.person, required this.withBirth});
  final Traveller? person;
  final bool withBirth;
  @override
  State<_IdentityEditor> createState() => _IdentityState();
}

class _IdentityState extends State<_IdentityEditor> {
  late String name = widget.person?.name ?? '';
  late DateTime? birth = widget.person?.birth;
  bool invalid = false;
  @override
  Widget build(BuildContext context) {
    final person = Traveller(name: name.trim(), birth: birth);
    return DesignColumn(
      gap: 16,
      children: [
        TextFormField(
          initialValue: name,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'Nama lengkap',
            errorText:
                invalid &&
                    (!person.nameValid ||
                        (!widget.withBirth && name.trim().length > 80))
                ? 'Periksa nama lengkap.'
                : null,
          ),
          onChanged: (v) => setState(() => name = v),
        ),
        if (widget.withBirth)
          DateSelector(
            label: 'Tanggal lahir',
            value: birth,
            firstDate: DateTime(1900),
            lastDate: DateTime.now(),
            includeYear: true,
            error: invalid && birth == null ? 'Pilih tanggal lahir.' : null,
            onChanged: (d) => setState(() => birth = d),
          ),
        FilledButton(
          onPressed: () {
            if (widget.withBirth
                ? !person.valid
                : !person.nameValid || name.trim().length > 80) {
              setState(() => invalid = true);
              return;
            }
            Navigator.pop(context, person);
          },
          child: const Text('Simpan perubahan'),
        ),
      ],
    );
  }
}
