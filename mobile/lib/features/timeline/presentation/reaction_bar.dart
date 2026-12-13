import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../data/timeline_models.dart';

/// Thanh chọn reaction cho một ảnh. Mỗi người chỉ giữ một reaction cho mỗi
/// ảnh, nên bấm lại đúng reaction đang chọn sẽ gửi `null` để bỏ reaction.
class ReactionBar extends StatelessWidget {
  const ReactionBar({
    super.key,
    required this.photo,
    required this.currentUserId,
    required this.onSelect,
    this.busy = false,
    this.compact = false,
  });

  final PhotoItem photo;
  final String currentUserId;

  /// `null` nghĩa là bỏ reaction hiện tại.
  final ValueChanged<PhotoReactionType?> onSelect;
  final bool busy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final mine = photo.reactionBy(currentUserId);
    final chips = [
      for (final type in PhotoReactionType.values)
        _ReactionChip(
          key: Key('reaction_${photo.id}_${type.wire}'),
          type: type,
          selected: mine == type,
          count: photo.countOf(type),
          compact: compact,
          onTap: busy ? null : () => onSelect(mine == type ? null : type),
        ),
    ];
    if (!compact) {
      return Wrap(spacing: 8, runSpacing: 8, children: chips);
    }
    return Row(
      children: [
        for (var i = 0; i < chips.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(child: chips[i]),
        ],
      ],
    );
  }
}

class _ReactionChip extends StatelessWidget {
  const _ReactionChip({
    super.key,
    required this.type,
    required this.selected,
    required this.count,
    required this.onTap,
    this.compact = false,
  });

  final PhotoReactionType type;
  final bool selected;
  final int count;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final labelColor = compact
        ? (selected ? Colors.white : const Color(0xE6FFFFFF))
        : (selected ? AppColors.rose : AppColors.ink);
    return Semantics(
      button: true,
      selected: selected,
      label: '${type.label}${count > 0 ? ' ($count)' : ''}',
      child: Material(
        color: compact
            ? (selected ? const Color(0x55FFFFFF) : Colors.transparent)
            : (selected ? AppColors.softRose : Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(
            color: compact
                ? (selected ? Colors.white : const Color(0x66FFFFFF))
                : (selected ? AppColors.rose : AppColors.border),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 4 : 12,
              vertical: compact ? 6 : 8,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
              children: [
                Text(type.emoji, style: TextStyle(fontSize: compact ? 16 : 16)),
                if (count > 0) ...[
                  SizedBox(width: compact ? 3 : 6),
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: compact ? 12 : 14,
                      fontWeight: FontWeight.w700,
                      color: labelColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
