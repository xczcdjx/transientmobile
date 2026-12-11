import 'package:flutter/material.dart';

/// An action in a reusable bottom popover. The selected value is returned after
/// dismissal so callers can handle it outside the modal route.
class PopoverAction<T extends Object> {
  const PopoverAction({
    required this.value,
    required this.label,
    required this.icon,
  });

  final T value;
  final String label;
  final IconData icon;
}

/// Returns null when dismissed by tapping the barrier, swiping, or going back.
Future<T?> showActionPopover<T extends Object>({
  required BuildContext context,
  required List<PopoverAction<T>> actions,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
    barrierColor: Colors.black54,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (context) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final action in actions)
              ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                leading: Icon(action.icon, size: 28),
                horizontalTitleGap: 24,
                title: Text(action.label,
                    style: Theme.of(context).textTheme.titleMedium),
                onTap: () => Navigator.of(context).pop(action.value),
              ),
          ],
        ),
      ),
    ),
  );
}
