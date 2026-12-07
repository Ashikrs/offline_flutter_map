import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'controllers/offline_map_controller.dart';
import 'services/offline_map_service.dart';
import 'views/state_list_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    debugPrint('Initializing background downloader...');
    // await DownloadManager.instance.in;
    // final downloader = FileDownloader();

    // await downloader.start();

    // downloader.configureNotification(
    //   running: const TaskNotification(
    //     'Downloading offline map',
    //     '{filename} - {progress}',
    //   ),
    //   complete: const TaskNotification('Map file downloaded', '{filename}'),
    //   error: const TaskNotification('Download failed', '{filename}'),
    //   progressBar: true,
    // );

    debugPrint('Background downloader initialized');
  } catch (e, stackTrace) {
    debugPrint('Downloader initialization failed: $e');
    debugPrintStack(stackTrace: stackTrace);
  }

  // Initialize GetX dependencies.
  Get.put(OfflineMapService(), permanent: true);

  Get.put(OfflineMapController(Get.find<OfflineMapService>()), permanent: true);

  runApp(const OfflineStateMapApp());
}

class OfflineStateMapApp extends StatelessWidget {
  const OfflineStateMapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Offline State Maps',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.teal),
      home: const StateListPage(),
    );
  }
}
