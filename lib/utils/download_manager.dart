import 'package:background_downloader/background_downloader.dart';

class DownloadManager {
  DownloadManager._internal();

  static final DownloadManager instance = DownloadManager._internal();

  final FileDownloader _downloader = FileDownloader();

  final Map<String, Task> _activeTasks = {};

  bool get hasActiveDownloads => _activeTasks.isNotEmpty;

  // Download a file using the native background downloader.
  Future<TaskStatusUpdate> download({
    required String url,
    required String fileName,
    required String directory,
    BaseDirectory baseDirectory = BaseDirectory.applicationDocuments,
    Map<String, String>? headers,
    bool allowPause = true,
    bool requiresWiFi = false,
    int retries = 5,
    int priority = 0,
    required void Function(double progress) onProgress,
    void Function(TaskStatus status)? onStatus,
    void Function(String taskId)? onTaskCreated,
  }) async {
    final task = DownloadTask(
      url: url,
      filename: fileName,
      directory: directory,
      baseDirectory: baseDirectory,
      headers: headers ?? {'Accept-Encoding': 'identity'},
      updates: Updates.statusAndProgress,
      allowPause: allowPause,
      requiresWiFi: requiresWiFi,
      retries: retries,
      priority: priority,
    );

    _activeTasks[task.taskId] = task;
    onTaskCreated?.call(task.taskId);

    try {
      final result = await _downloader.download(
        task,
        onProgress: (progress) {
          if (progress >= 0 && progress <= 1) {
            onProgress(progress);
          }
        },
        onStatus: (status) {
          onStatus?.call(status);
        },
      );

      return result;
    } finally {
      _activeTasks.remove(task.taskId);
    }
  }

  // Cancel a particular download.
  Future<void> cancel(String taskId) async {
    await _downloader.cancelTaskWithId(taskId);
  }

  // Cancel all active downloads.
  Future<void> cancelAll() async {
    final taskIds = _activeTasks.keys.toList();

    for (final taskId in taskIds) {
      await cancel(taskId);
    }
  }

  // Pause a particular download.
  Future<void> pause(String taskId) async {
    await _downloader.pause(_activeTasks[taskId] as DownloadTask);
  }

  // Resume a particular download.
  Future<void> resume(String taskId) async {
    await _downloader.resume(_activeTasks[taskId] as DownloadTask);
  }

  // Get active downloads.
  List<Task> get activeTasks => _activeTasks.values.toList();

  // Get all persisted downloader tasks.
  Future<List<Task>> getAllTasks() async {
    return _downloader.allTasks();
  }
}
