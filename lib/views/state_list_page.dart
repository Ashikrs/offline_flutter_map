import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/offline_map_controller.dart';
import '../models/state_map.dart';

class StateListPage extends GetView<OfflineMapController> {
  const StateListPage({super.key});

  String _size(int bytes) => '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  Widget _stateTile(StateMap state) => Obx(() {
        final downloaded = controller.installedVersion(state.id) != null;
        final downloading = controller.downloadingId.value == state.id;
        final update = controller.hasUpdate(state);
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.map_outlined),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(state.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(_size(state.sizeBytes)),
                ])),
                if (downloaded) const Icon(Icons.offline_pin, color: Colors.green),
              ]),
              if (downloading) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(value: controller.progress.value == 0 ? null : controller.progress.value),
                Text('${(controller.progress.value * 100).toStringAsFixed(0)}%'),
              ],
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                if (downloaded)
                  FilledButton.tonalIcon(
                    onPressed: () => controller.open(state),
                    icon: const Icon(Icons.map),
                    label: const Text('Open offline'),
                  ),
                if (!downloaded || update)
                  FilledButton.icon(
                    onPressed: controller.downloadingId.value.isNotEmpty ? null : () => controller.download(state),
                    icon: const Icon(Icons.download),
                    label: Text(update ? 'Update map' : 'Download'),
                  ),
                if (downloading)
                  TextButton(onPressed: controller.cancelDownload, child: const Text('Cancel')),
                if (downloaded)
                  TextButton.icon(
                    onPressed: downloading ? null : () => controller.remove(state),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
              ]),
            ]),
          ),
        );
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Offline State Maps'), actions: [
          IconButton(onPressed: controller.initialize, tooltip: 'Refresh', icon: const Icon(Icons.refresh)),
        ]),
        body: Obx(() {
          if (controller.loading.value && controller.states.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (controller.states.isEmpty) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('No map available. Connect to the Node.js server to download a state.\n${controller.status.value}', textAlign: TextAlign.center),
            ));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: controller.states.length + 1,
            itemBuilder: (context, index) => index == 0
                ? const Padding(
                    padding: EdgeInsets.fromLTRB(4, 6, 4, 16),
                    child: Text('Download while online. Installed state maps open later without internet.'),
                  )
                : _stateTile(controller.states[index - 1]),
          );
        }),
      );
}
