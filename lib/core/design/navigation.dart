import 'package:flutter/material.dart';

import '../../app/theme/design_tokens.dart';

class NavItem {
  const NavItem(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon, selectedIcon;
}

class AerviaNavigation extends StatelessWidget {
  const AerviaNavigation({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
  }) : assert(items.length >= 2 && selected >= 0 && selected < items.length);
  final List<NavItem> items;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.surface,
      border: Border(top: BorderSide(color: context.ink.line)),
    ),
    child: SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: GeometryTokens.content),
          child: Padding(
            padding: const EdgeInsets.all(Space.xs),
            child: LayoutBuilder(
              builder: (context, c) {
                final largeText =
                    c.maxWidth / items.length <
                    56 * MediaQuery.textScalerOf(context).scale(1);
                if (largeText &&
                    items.length >= 5 &&
                    c.maxWidth / items.length >= GeometryTokens.tap) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          for (final (index, item) in items.indexed)
                            Expanded(
                              child: Semantics(
                                selected: index == selected,
                                child: IconButton(
                                  tooltip: item.label,
                                  onPressed: () => onSelect(index),
                                  style: IconButton.styleFrom(
                                    minimumSize: const Size.square(
                                      GeometryTokens.tap,
                                    ),
                                    foregroundColor: index == selected
                                        ? context.colors.onPrimary
                                        : context.ink.muted,
                                    backgroundColor: index == selected
                                        ? context.colors.primary
                                        : Colors.transparent,
                                  ),
                                  icon: Icon(
                                    index == selected
                                        ? item.selectedIcon
                                        : item.icon,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      ExcludeSemantics(
                        child: Text(
                          items[selected].label,
                          style: context.type.labelMedium,
                        ),
                      ),
                    ],
                  );
                }
                final columns = largeText ? 2 : items.length;
                return Wrap(
                  children: [
                    for (final (index, item) in items.indexed)
                      SizedBox(
                        width: c.maxWidth / columns,
                        child: _NavTarget(
                          item: item,
                          active: selected == index,
                          horizontal: largeText,
                          onTap: () => onSelect(index),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

class _NavTarget extends StatelessWidget {
  const _NavTarget({
    required this.item,
    required this.active,
    required this.horizontal,
    required this.onTap,
  });
  final NavItem item;
  final bool active, horizontal;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final icon = AnimatedContainer(
      duration: Motion.of(context, Motion.selection),
      curve: Motion.settle,
      padding: const EdgeInsets.symmetric(
        horizontal: Space.md,
        vertical: Space.xs,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(GeometryTokens.pill),
        color: active ? context.ink.tint : Colors.transparent,
      ),
      child: AnimatedSwitcher(
        duration: Motion.of(context, Motion.selection),
        child: Icon(
          active ? item.selectedIcon : item.icon,
          key: ValueKey(active),
          size: 20,
          color: active ? context.ink.info : context.ink.muted,
        ),
      ),
    );
    final label = Text(
      item.label,
      textAlign: TextAlign.center,
      style: context.type.labelMedium!.copyWith(
        color: active ? context.colors.primary : context.ink.muted,
      ),
    );
    return Semantics(
      selected: active,
      button: true,
      label: item.label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(GeometryTokens.card),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: GeometryTokens.tap),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.xs),
              child: horizontal
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        icon,
                        Flexible(child: label),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        icon,
                        const SizedBox(height: Space.xs),
                        label,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
