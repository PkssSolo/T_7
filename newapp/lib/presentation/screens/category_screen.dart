import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:newapp/core/network/network_service.dart';
import 'package:newapp/core/sync/sync_service.dart';
import 'package:newapp/domain/models/category.dart';
import 'package:newapp/presentation/controllers/category_controller.dart';
import 'package:newapp/presentation/widgets/category_stats_bar.dart';
import 'package:newapp/presentation/widgets/dual_delete_dialog.dart';
import 'package:newapp/presentation/widgets/sync_status_chip.dart';

class CategoryScreen extends StatefulWidget {
  const CategoryScreen({Key? key}) : super(key: key);

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  late final CategoryController _controller;
  late final NetworkService _networkService;
  late final SyncService _syncService;
  late final TextEditingController _searchController;
  Worker? _feedbackWorker;

  @override
  void initState() {
    super.initState();
    _controller = Get.find<CategoryController>();
    _networkService = Get.find<NetworkService>();
    _syncService = Get.find<SyncService>();
    _searchController = TextEditingController();

    _feedbackWorker = ever<String?>(_controller.feedbackMessage, (msg) {
      if (!mounted || msg == null || msg.isEmpty) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _controller.clearFeedback();
    });
  }

  @override
  void dispose() {
    _feedbackWorker?.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM d, HH:mm:ss');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
        actions: [
          Obx(() {
            final isOnline = _networkService.isOnline.value;
            final isSimulated = _networkService.isOfflineSimulated.value;
            return Tooltip(
              message: isSimulated
                  ? 'Simulated Offline (tap to restore)'
                  : (isOnline
                      ? 'Online (tap to simulate offline)'
                      : 'Offline (tap to re-check)'),
              child: InkWell(
                onTap: () => _networkService.toggleSimulatedOffline(),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: isOnline
                        ? Colors.green.shade600
                        : Colors.red.shade600,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isOnline ? Icons.wifi : Icons.wifi_off,
                        size: 14,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isOnline
                            ? 'Online'
                            : (isSimulated ? 'Sim Off' : 'Offline'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          Obx(() {
            final rollbacks = _syncService.rollbackEvents;
            if (rollbacks.isEmpty) {
              return const SizedBox.shrink();
            }
            return IconButton(
              tooltip: 'Rollback History (${rollbacks.length})',
              icon: const Icon(Icons.history),
              onPressed: () => _showRollbackHistoryDialog(rollbacks),
            );
          }),
          Obx(() {
            final isSyncing = _syncService.isSyncing.value;
            return IconButton(
              tooltip: 'Sync Now',
              onPressed: isSyncing ? null : _handleManualSync,
              icon: isSyncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Icon(Icons.sync),
            );
          }),
        ],
      ),
      body: Column(
        children: [
          const CategoryStatsBar(),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Obx(() {
              final hasQuery = _controller.searchQuery.value.isNotEmpty;
              return TextField(
                controller: _searchController,
                onChanged: _controller.setSearchQuery,
                decoration: InputDecoration(
                  hintText: 'Search categories...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: hasQuery
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            _controller.setSearchQuery('');
                          },
                        )
                      : null,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              );
            }),
          ),
          Expanded(
            child: Obx(() {
              final items = _controller.visibleCategories;
              if (_controller.isLoading.value && items.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }

              if (items.isEmpty) {
                return _EmptyCategoriesView(
                  hasFilter:
                      _controller.activeFilter.value != CategoryFilter.all ||
                          _controller.searchQuery.value.isNotEmpty,
                  onResetFilters: () {
                    _searchController.clear();
                    _controller.setSearchQuery('');
                    _controller.setFilter(CategoryFilter.all);
                  },
                );
              }

              return RefreshIndicator(
                onRefresh: _handleManualSync,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 84),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final category = items[index];
                    return _CategoryTile(
                      category: category,
                      formattedDate:
                          dateFormat.format(category.updatedAt.toLocal()),
                      onEdit: () => _showCategoryFormDialog(existing: category),
                      onDelete: () => _handleDualDelete(category),
                      onRestore: () =>
                          _controller.restorePendingDelete(category),
                      onHardPurge: () =>
                          _controller.hardDeleteCategory(category),
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCategoryFormDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Category'),
      ),
    );
  }

  Future<void> _handleManualSync() async {
    final report = await _controller.syncNow(pullRemote: true);
    if (!mounted) return;

    final String message;
    final Color color;
    if (report.skippedOffline) {
      message = 'Currently offline. Pending changes remain queued locally.';
      color = Colors.orange.shade800;
    } else if (report.rolledBackCount > 0) {
      message = report.rollbackMessages.first;
      color = Colors.red.shade700;
    } else if (report.failedCount > 0) {
      message =
          'Synced ${report.syncedCount}; ${report.failedCount} deferred for retry.';
      color = Colors.orange.shade800;
    } else {
      message = report.syncedCount > 0
          ? 'Synced ${report.syncedCount} change(s) successfully.'
          : 'Everything is up to date.';
      color = Colors.green.shade700;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleDualDelete(Category category) async {
    final choice = await DualDeleteDialog.show(context, category);
    if (choice == null) return;

    if (choice == DeleteChoice.softDelete) {
      await _controller.softDeleteCategory(category);
    } else {
      await _controller.hardDeleteCategory(category);
    }
  }

  Future<void> _showCategoryFormDialog({Category? existing}) async {
    final formKey = GlobalKey<FormState>();
    final textController = TextEditingController(text: existing?.name ?? '');
    final isEdit = existing != null;

    final savedName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(isEdit ? 'Edit Category' : 'New Category'),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: textController,
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Category Name',
                hintText: 'e.g. Electronics, Books',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a category name';
                }
                return null;
              },
              onFieldSubmitted: (_) {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(dialogContext).pop(textController.text.trim());
                }
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(dialogContext).pop(textController.text.trim());
                }
              },
              child: Text(isEdit ? 'Update' : 'Create'),
            ),
          ],
        );
      },
    );

    textController.dispose();

    if (savedName == null || savedName.isEmpty) return;

    if (isEdit) {
      await _controller.updateCategory(existing, savedName);
    } else {
      await _controller.createCategory(savedName);
    }
  }

  void _showRollbackHistoryDialog(List<String> events) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('4xx Rollback Audit Log'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: events.length,
              separatorBuilder: (_, __) => const Divider(height: 12),
              itemBuilder: (_, index) => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.undo, size: 16, color: Colors.red.shade700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      events[index],
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final Category category;
  final String formattedDate;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onRestore;
  final VoidCallback onHardPurge;

  const _CategoryTile({
    Key? key,
    required this.category,
    required this.formattedDate,
    required this.onEdit,
    required this.onDelete,
    required this.onRestore,
    required this.onHardPurge,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final bool isPendingDelete =
        category.syncStatus == SyncStatus.pendingDelete;

    return Card(
      elevation: isPendingDelete ? 0 : 1.5,
      color: isPendingDelete ? Colors.red.shade50.withOpacity(0.55) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color:
              isPendingDelete ? Colors.red.shade200 : Colors.grey.shade200,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category.name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      decoration: isPendingDelete
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                      color: isPendingDelete
                          ? Colors.grey.shade600
                          : Colors.grey.shade900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SyncStatusChip(status: category.syncStatus),
                      Text(
                        'Updated $formattedDate',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (isPendingDelete) ...[
              IconButton(
                tooltip: 'Restore Category',
                icon: Icon(Icons.restore, color: Colors.green.shade700),
                onPressed: onRestore,
              ),
              IconButton(
                tooltip: 'Purge Locally Now',
                icon: Icon(Icons.delete_forever, color: Colors.red.shade700),
                onPressed: onHardPurge,
              ),
            ] else ...[
              IconButton(
                tooltip: 'Edit Category',
                icon: Icon(Icons.edit_outlined, color: Colors.indigo.shade700),
                onPressed: onEdit,
              ),
              IconButton(
                tooltip: 'Delete Options',
                icon: Icon(Icons.delete_outline, color: Colors.red.shade600),
                onPressed: onDelete,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyCategoriesView extends StatelessWidget {
  final bool hasFilter;
  final VoidCallback onResetFilters;

  const _EmptyCategoriesView({
    Key? key,
    required this.hasFilter,
    required this.onResetFilters,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasFilter ? Icons.filter_list_off : Icons.category_outlined,
              size: 48,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 12),
            Text(
              hasFilter
                  ? 'No categories match the current filter.'
                  : 'No categories yet.\nTap "Add Category" to create one offline or online.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
            if (hasFilter) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onResetFilters,
                child: const Text('Clear Filters'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
