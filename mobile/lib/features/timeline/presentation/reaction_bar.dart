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
    return Wrap(
      spacing: compact ? 4 : 8,
      runSpacing: compact ? 4 : 8,
      children: [
        for (final type in PhotoReactionType.values)
          _ReactionChip(
            key: Key('reaction_${photo.id}_${type.wire}'),
            type: type,
            selected: mine == type,
            count: photo.countOf(type),
            compact: compact,
            onTap: busy ? null : () => onSelect(mine == type ? null : type),
          ),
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
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: '${type.label}${count > 0 ? ' ($count)' : ''}',
    child: Material(
      color: selected ? AppColors.softRose : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(
          color: selected ? AppColors.rose : AppColors.border,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 12,
            vertical: compact ? 5 : 8,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(type.emoji, style: TextStyle(fontSize: compact ? 14 : 16)),
              if (count > 0) ...[
                SizedBox(width: compact ? 4 : 6),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: compact ? 12 : 14,
                    fontWeight: FontWeight.w600,
                    color: selected ? AppColors.rose : AppColors.ink,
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
