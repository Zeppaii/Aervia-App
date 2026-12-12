import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design/navigation.dart';
import '../../../app/theme/design_tokens.dart';

class TravelShell extends StatefulWidget {
  const TravelShell(this.shell, {super.key});
  final StatefulNavigationShell shell;
  static const items = [
    NavItem('Beranda', Icons.home_outlined, Icons.home_rounded),
    NavItem('Jelajah', Icons.explore_outlined, Icons.explore),
    NavItem(
      'Perjalanan',
      Icons.confirmation_number_outlined,
      Icons.confirmation_number,
    ),
    NavItem('Simpan', Icons.bookmark_border, Icons.bookmark),
    NavItem('Profil', Icons.person_outline, Icons.person),
  ];
  @override
  State<TravelShell> createState() => _TravelShellState();
}

class _TravelShellState extends State<TravelShell>
    with SingleTickerProviderStateMixin {
  late final AnimationController transition = AnimationController(
    vsync: this,
    value: 1,
  );
  late int lastIndex = widget.shell.currentIndex;
  @override
  void didUpdateWidget(TravelShell old) {
    super.didUpdateWidget(old);
    if (lastIndex != widget.shell.currentIndex) {
      lastIndex = widget.shell.currentIndex;
      transition.duration = Motion.of(context, Motion.selection);
      transition.forward(from: 0);
    }
  }

  @override
  void dispose() {
    transition.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: FadeTransition(
      opacity: transition.drive(Tween(begin: .75, end: 1)),
      child: widget.shell,
    ),
    bottomNavigationBar: AerviaNavigation(
      items: TravelShell.items,
      selected: widget.shell.currentIndex,
      onSelect: (index) {
        FocusManager.instance.primaryFocus?.unfocus();
        widget.shell.goBranch(
          index,
          initialLocation: index == widget.shell.currentIndex,
        );
      },
    ),
  );
}

enum TravelSection { explore, trips, saved, profile }
