import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/design/cards.dart';
import '../../../core/design/fields.dart';
import '../../../core/design/layout.dart';
import '../../../core/design/feedback.dart';
import '../application/booking_controller.dart';
import '../data/booking_repository.dart';
import '../domain/booking_draft.dart';

class PassengerForm extends ConsumerStatefulWidget {
  const PassengerForm({
    super.key,
    required this.draft,
    required this.errors,
    required this.active,
    required this.onActive,
    required this.personAnchors,
    required this.emailAnchor,
    required this.phoneAnchor,
  });
  final BookingDraft draft;
  final bool errors;
  final int active;
  final ValueChanged<int> onActive;
  final List<GlobalKey> personAnchors;
  final GlobalKey emailAnchor, phoneAnchor;
  @override
  ConsumerState<PassengerForm> createState() => _PassengerFormState();
}

class _PassengerFormState extends ConsumerState<PassengerForm> {
  int profileVersion = 0;
  @override
  Widget build(BuildContext context) {
    final d = widget.draft, c = ref.read(bookingProvider.notifier);
    final saved = ref.watch(savedTravellersProvider);
    return DesignColumn(
      children: [
        for (var i = 0; i < d.count; i++)
          SurfaceCard(
            key: widget.personAnchors[i],
            child: DesignColumn(
              gap: 12,
              children: [
                InkWell(
                  onTap: () => widget.onActive(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: context.ink.tint,
                          child: Text(
                            '${i + 1}',
                            style: context.type.labelLarge,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.active == i || d.people[i].name.isEmpty
                                ? 'Penumpang ${i + 1}'
                                : d.people[i].name,
                            style: context.type.titleMedium,
                          ),
                        ),
                        Icon(
                          d.people[i].valid
                              ? Icons.check_circle_outline
                              : widget.active == i
                              ? Icons.expand_less
                              : Icons.expand_more,
                        ),
                      ],
                    ),
                  ),
                ),
                if (widget.active == i) ...[
                  if (saved.hasError)
                    TextButton(
                      onPressed: () => ref.invalidate(savedTravellersProvider),
                      child: const Text('Muat ulang profil tersimpan'),
                    ),
                  if (saved.asData?.value.isNotEmpty == true)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.contacts_outlined),
                      label: const Text('Gunakan profil tersimpan'),
                      onPressed: () async {
                        final selected = await showAerviaSheet<Traveller>(
                          context,
                          title: 'Penumpang tersimpan',
                          builder: (sheet) => DesignColumn(
                            children: [
                              for (final p in saved.requireValue)
                                ListTile(
                                  title: Text(p.name),
                                  onTap: () => Navigator.pop(sheet, p),
                                ),
                            ],
                          ),
                        );
                        if (selected != null && mounted) {
                          c.person(i, selected);
                          setState(() => profileVersion++);
                        }
                      },
                    ),
                  TextFormField(
                    key: ValueKey('name-$i-$profileVersion'),
                    initialValue: d.people[i].name,
                    textCapitalization: TextCapitalization.words,
                    keyboardType: TextInputType.name,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'Nama lengkap sesuai identitas',
                      errorText: widget.errors && !d.people[i].nameValid
                          ? 'Masukkan nama lengkap.'
                          : null,
                    ),
                    onChanged: (v) => c.changeName(i, v),
                  ),
                  DateSelector(
                    label: 'Tanggal lahir',
                    includeYear: true,
                    value: d.people[i].birth,
                    firstDate: DateTime(1900),
                    lastDate: DateTime.now(),
                    error: widget.errors && d.people[i].birth == null
                        ? 'Pilih tanggal lahir.'
                        : null,
                    onChanged: (v) => c.changeBirth(i, v),
                  ),
                  if (d.people[i].birth != null)
                    Text(
                      d.people[i].typeAt(d.selection.criteria.departure),
                      style: context.type.labelLarge,
                    ),
                ],
              ],
            ),
          ),
        const SectionHeader('Kontak pemesanan'),
        TextFormField(
          key: widget.emailAnchor,
          initialValue: d.email,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: 'Email kontak',
            errorText: widget.errors && !d.emailValid
                ? 'Masukkan alamat email yang valid.'
                : null,
          ),
          onChanged: (v) => c.contact(email: v),
        ),
        TextFormField(
          key: widget.phoneAnchor,
          initialValue: d.phone,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: 'Nomor telepon',
            errorText: widget.errors && !d.phoneValid
                ? 'Gunakan 7–15 digit, misalnya +628123456789.'
                : null,
          ),
          onChanged: (v) => c.contact(phone: v),
        ),
      ],
    );
  }
}
