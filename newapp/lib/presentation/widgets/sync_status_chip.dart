import 'package:flutter/material.dart';
import 'package:newapp/domain/models/category.dart';

class SyncStatusChip extends StatelessWidget {
  final SyncStatus status;

  const SyncStatusChip({
    Key? key,
    required this.status,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final _ChipStyle style = _styleFor(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: style.backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: style.borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 14, color: style.foregroundColor),
          const SizedBox(width: 4),
          Text(
            style.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: style.foregroundColor,
            ),
          ),
        ],
      ),
    );
  }

  _ChipStyle _styleFor(SyncStatus status) {
    switch (status) {
      case SyncStatus.synced:
        return _ChipStyle(
          label: 'Synced',
          icon: Icons.cloud_done_outlined,
          foregroundColor: Colors.green.shade800,
          backgroundColor: Colors.green.shade50,
          borderColor: Colors.green.shade200,
        );
      case SyncStatus.pendingCreate:
        return _ChipStyle(
          label: 'Pending Create',
          icon: Icons.cloud_upload_outlined,
          foregroundColor: Colors.blue.shade800,
          backgroundColor: Colors.blue.shade50,
          borderColor: Colors.blue.shade200,
        );
      case SyncStatus.pendingUpdate:
        return _ChipStyle(
          label: 'Pending Update',
          icon: Icons.edit_notifications_outlined,
          foregroundColor: Colors.orange.shade900,
          backgroundColor: Colors.orange.shade50,
          borderColor: Colors.orange.shade200,
        );
      case SyncStatus.pendingDelete:
        return _ChipStyle(
          label: 'Pending Delete',
          icon: Icons.delete_sweep_outlined,
          foregroundColor: Colors.red.shade800,
          backgroundColor: Colors.red.shade50,
          borderColor: Colors.red.shade200,
        );
    }
  }
}

class _ChipStyle {
  final String label;
  final IconData icon;
  final Color foregroundColor;
  final Color backgroundColor;
  final Color borderColor;

  const _ChipStyle({
    required this.label,
    required this.icon,
    required this.foregroundColor,
    required this.backgroundColor,
    required this.borderColor,
  });
}
