import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/design_tokens.dart';
import '../../../core/design/feedback.dart';
import '../../profile/data/travel_library.dart';

class SaveButton extends ConsumerStatefulWidget {
  const SaveButton(this.item, {super.key, this.inverse = false});
  final SavedOption item;
  final bool inverse;
  @override
  ConsumerState<SaveButton> createState() => _SaveState();
}

class _SaveState extends ConsumerState<SaveButton> {
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(savedOptionsProvider);
    final active =
        saved.asData?.value.any((f) => f.key == widget.item.key) ?? false;
    return IconButton(
      tooltip: saved.hasError
          ? 'Muat ulang favorit'
          : active
          ? 'Hapus dari tersimpan'
          : 'Simpan penerbangan',
      onPressed: busy || saved.isLoading
          ? null
          : () async {
              if (saved.hasError) {
                ref.invalidate(savedOptionsProvider);
                return;
              }
              setState(() => busy = true);
              try {
                await ref
                    .read(libraryProvider)
                    .saveOption(widget.item, !active);
                if (!mounted) return;
                ref.invalidate(savedOptionsProvider);
                await HapticFeedback.selectionClick();
              } catch (_) {
                if (context.mounted) {
                  showFeedback(context, 'Pilihan belum tersimpan. Coba lagi.');
                }
              } finally {
                if (mounted) setState(() => busy = false);
              }
            },
      icon: AnimatedSwitcher(
        duration: Motion.of(context, Motion.selection),
        transitionBuilder: (child, a) =>
            ScaleTransition(scale: a, child: child),
        child: Icon(
          saved.hasError
              ? Icons.refresh
              : active
              ? Icons.favorite
              : Icons.favorite_border,
          key: ValueKey((active, saved.hasError)),
          color: widget.inverse ? Colors.white : context.colors.primary,
        ),
      ),
    );
  }
}
