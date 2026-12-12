import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:newapp/core/sync/sync_service.dart';
import 'package:newapp/data/local/category_local_source.dart';
import 'package:newapp/data/local/hive_category_local_source.dart';
import 'package:newapp/presentation/controllers/category_controller.dart';

class CategoryStatsBar extends StatelessWidget {
  const CategoryStatsBar({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<CategoryController>();
    final syncService = Get.find<SyncService>();
    final localSource = Get.find<CategoryLocalSource>();
    final storageLabel =
        localSource is HiveCategoryLocalSource ? 'Hive (NoSQL)' : 'Drift (SQLite)';
    final timeFormat = DateFormat('HH:mm:ss');

    return Obx(() {
      final selectedFilter = controller.activeFilter.value;
      final lastSync = syncService.lastSyncedAt.value;
      final lastSyncText =
          lastSync == null ? 'Never' : timeFormat.format(lastSync.toLocal());

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          border: Border(
            bottom: BorderSide(color: Colors.grey.shade300),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _StatPill(
                  label: 'All',
                  count: controller.totalCount,
                  color: Colors.indigo,
                  selected: selectedFilter == CategoryFilter.all,
                  onTap: () => controller.setFilter(CategoryFilter.all),
                ),
                const SizedBox(width: 6),
                _StatPill(
                  label: 'Synced',
                  count: controller.syncedCount,
                  color: Colors.green.shade700,
                  selected: selectedFilter == CategoryFilter.synced,
                  onTap: () => controller.setFilter(CategoryFilter.synced),
                ),
                const SizedBox(width: 6),
                _StatPill(
                  label: 'Pending',
                  count: controller.totalPendingCount,
                  color: Colors.orange.shade800,
                  selected: selectedFilter == CategoryFilter.pending,
                  onTap: () => controller.setFilter(CategoryFilter.pending),
                ),
                const SizedBox(width: 6),
                _StatPill(
                  label: 'Deletes',
                  count: controller.pendingDeleteCount,
                  color: Colors.red.shade700,
                  selected: selectedFilter == CategoryFilter.pendingDelete,
                  onTap: () =>
                      controller.setFilter(CategoryFilter.pendingDelete),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  'Storage: $storageLabel',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
                Text(
                  'C: ${controller.pendingCreateCount} • U: ${controller.pendingUpdateCount} • D: ${controller.pendingDeleteCount}',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade700,
                  ),
                ),
                Text(
                  'Last Sync: $lastSyncText',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _StatPill({
    Key? key,
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? color.withOpacity(0.14) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? color : Colors.grey.shade300,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: Colors.grey.shade800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
