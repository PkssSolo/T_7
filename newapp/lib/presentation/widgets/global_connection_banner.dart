import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:newapp/core/network/network_service.dart';
import 'package:newapp/core/sync/sync_service.dart';

class GlobalConnectionBanner extends StatelessWidget {
  final Widget child;

  const GlobalConnectionBanner({
    Key? key,
    required this.child,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final NetworkService networkService = Get.find<NetworkService>();
    final SyncService syncService = Get.find<SyncService>();

    return Column(
      children: [
        Obx(() {
          final isOnline = networkService.isOnline.value;
          final isChecking = networkService.isChecking.value;
          final isSyncing = syncService.isSyncing.value;
          final pendingCount = syncService.pendingCount.value;

          if (isOnline && !isSyncing && pendingCount == 0) {
            return const SizedBox.shrink();
          }

          final Color bgColor;
          final IconData icon;
          final String message;

          if (isSyncing) {
            bgColor = Colors.indigo.shade700;
            icon = Icons.sync;
            message = 'Syncing $pendingCount pending change(s)...';
          } else if (!isOnline) {
            bgColor = Colors.red.shade700;
            icon = Icons.wifi_off;
            final pendingSuffix =
                pendingCount > 0 ? ' ($pendingCount queued)' : '';
            message =
                'Offline (${networkService.connectionLabel}) • Saved locally$pendingSuffix';
          } else {
            bgColor = Colors.amber.shade800;
            icon = Icons.cloud_upload_outlined;
            message = 'Online • $pendingCount pending change(s) ready to sync';
          }

          return Material(
            color: bgColor,
            child: SafeArea(
              bottom: false,
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: [
                    if (isSyncing || isChecking)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    else
                      Icon(icon, color: Colors.white, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        message,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!isSyncing && !isOnline)
                      TextButton(
                        onPressed: () => networkService.checkConnection(),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 28),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text(
                          'Retry',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                    else if (!isSyncing && isOnline && pendingCount > 0)
                      TextButton(
                        onPressed: () => syncService.syncPending(),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 28),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text(
                          'Sync Now',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        }),
        Expanded(child: child),
      ],
    );
  }
}
