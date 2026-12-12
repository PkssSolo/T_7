import 'package:flutter/material.dart';
import 'package:newapp/domain/models/category.dart';

enum DeleteChoice {
  softDelete,
  hardDelete,
}

class DualDeleteDialog extends StatelessWidget {
  final Category category;

  const DualDeleteDialog({
    Key? key,
    required this.category,
  }) : super(key: key);

  static Future<DeleteChoice?> show(
    BuildContext context,
    Category category,
  ) {
    return showDialog<DeleteChoice>(
      context: context,
      builder: (_) => DualDeleteDialog(category: category),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isLocalDraft = category.syncStatus == SyncStatus.pendingCreate;

    return AlertDialog(
      title: const Text('Delete Category'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Choose how to delete "${category.name}":',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          _DeleteOptionTile(
            icon: Icons.delete_sweep_outlined,
            color: Colors.orange.shade800,
            title: isLocalDraft
                ? 'Delete Draft (Local)'
                : 'Soft Delete (Queue Sync)',
            subtitle: isLocalDraft
                ? 'This draft has not been pushed to the server yet and will be removed.'
                : 'Marks as Pending Delete, syncs DELETE with server, and rolls back on 4xx.',
            onTap: () => Navigator.of(context).pop(DeleteChoice.softDelete),
          ),
          const SizedBox(height: 8),
          _DeleteOptionTile(
            icon: Icons.delete_forever_outlined,
            color: Colors.red.shade700,
            title: 'Force Delete (Immediate Local Purge)',
            subtitle:
                'Removes immediately from local storage without waiting in the sync queue.',
            onTap: () => Navigator.of(context).pop(DeleteChoice.hardDelete),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class _DeleteOptionTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _DeleteOptionTile({
    Key? key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.35)),
          color: color.withOpacity(0.06),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
