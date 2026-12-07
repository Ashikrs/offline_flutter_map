class StateMap {
  final String id;
  final String name;
  final String downloadPath;
  final String sha256;
  final int sizeBytes;
  final double latitude;
  final double longitude;
  final List<double> bounds;

  const StateMap({
    required this.id,
    required this.name,
    required this.downloadPath,
    required this.sha256,
    required this.sizeBytes,
    required this.latitude,
    required this.longitude,
    required this.bounds,
  });

  factory StateMap.fromJson(Map<String, dynamic> json) {
    final center = json['center'] as List? ?? [];
    final bounds = json['bounds'] as List? ?? [];

    if (center.length != 2 || bounds.length != 4) {
      throw const FormatException('Invalid map coordinates');
    }

    return StateMap(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      downloadPath: (json['downloadPath'] ?? json['downloadUrl'] ?? '')
          .toString(),
      sha256: json['sha256']?.toString() ?? '',
      sizeBytes: int.tryParse(json['sizeBytes']?.toString() ?? '0') ?? 0,
      longitude: _toDouble(center[0]),
      latitude: _toDouble(center[1]),
      bounds: bounds.map(_toDouble).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'downloadPath': downloadPath,
    'sha256': sha256,
    'sizeBytes': sizeBytes,
    'center': [longitude, latitude],
    'bounds': bounds,
  };

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();

    final result = double.tryParse(value.toString());

    if (result == null || !result.isFinite) {
      throw const FormatException('Invalid coordinate');
    }

    return result;
  }

  // File size in MB
  double get sizeMB => sizeBytes / (1024 * 1024);

  // Formatted file size
  String get formattedSize {
    if (sizeMB >= 1024) {
      return '${(sizeMB / 1024).toStringAsFixed(2)} GB';
    }
    return '${sizeMB.toStringAsFixed(2)} MB';
  }

  // Check whether the map uses a remote download URL
  bool get isRemote {
    final uri = Uri.tryParse(downloadPath);
    return uri != null &&
        uri.hasAuthority &&
        (uri.scheme == 'https' || uri.scheme == 'http');
  }

  bool get isValid =>
      id.isNotEmpty &&
      name.isNotEmpty &&
      downloadPath.isNotEmpty &&
      RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha256) &&
      sizeBytes > 0 &&
      bounds.length == 4 &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;
}
