import 'dart:io';

enum VaultMediaType { image, video }

/// Represents a hidden photo or video stored in PrivateVault's internal storage.
class VaultItem {
  final String id;
  final String fileName;
  final String originalName;
  final String filePath;
  final VaultMediaType mediaType;
  final DateTime dateAdded;
  final int durationSeconds;

  const VaultItem({
    required this.id,
    required this.fileName,
    required this.originalName,
    required this.filePath,
    required this.mediaType,
    required this.dateAdded,
    this.durationSeconds = 0,
  });

  File get file => File(filePath);

  bool get isVideo => mediaType == VaultMediaType.video;

  String get formattedDuration {
    if (durationSeconds <= 0) return '0:00';
    final minutes = durationSeconds ~/ 60;
    final seconds = durationSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'fileName': fileName,
        'originalName': originalName,
        'filePath': filePath,
        'mediaType': mediaType.name,
        'dateAdded': dateAdded.toIso8601String(),
        'durationSeconds': durationSeconds,
      };

  factory VaultItem.fromJson(Map<String, dynamic> json) {
    return VaultItem(
      id: json['id'] as String,
      fileName: json['fileName'] as String,
      originalName: json['originalName'] as String? ?? json['fileName'] as String,
      filePath: json['filePath'] as String,
      mediaType: (json['mediaType'] as String) == VaultMediaType.video.name
          ? VaultMediaType.video
          : VaultMediaType.image,
      dateAdded: DateTime.parse(json['dateAdded'] as String),
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
    );
  }
}
