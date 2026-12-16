import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/vault_item.dart';

class HideMediaResult {
  final int copiedCount;
  final int deletedFromGalleryCount;
  final List<String> failedNames;

  const HideMediaResult({
    required this.copiedCount,
    required this.deletedFromGalleryCount,
    this.failedNames = const [],
  });
}

/// Manages private vault storage (`vault_media`), metadata index,
/// importing from MediaStore, restoring to Gallery, and permanent deletion.
class VaultService {
  static const String _vaultDirName = 'vault_media';
  static const String _indexFileName = 'vault_index.json';

  Future<Directory> getVaultDirectory() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final vaultDir = Directory(p.join(docsDir.path, _vaultDirName));
    if (!await vaultDir.exists()) {
      await vaultDir.create(recursive: true);
    }
    // Ensure .nomedia exists so Android media scanners ignore this directory.
    final noMedia = File(p.join(vaultDir.path, '.nomedia'));
    if (!await noMedia.exists()) {
      await noMedia.create();
    }
    return vaultDir;
  }

  Future<File> _getIndexFile() async {
    final docsDir = await getApplicationDocumentsDirectory();
    return File(p.join(docsDir.path, _indexFileName));
  }

  Future<List<VaultItem>> loadVaultItems() async {
    final indexFile = await _getIndexFile();
    if (!await indexFile.exists()) return [];

    try {
      final raw = await indexFile.readAsString();
      if (raw.trim().isEmpty) return [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      final items = decoded
          .map((e) => VaultItem.fromJson(e as Map<String, dynamic>))
          .where((item) => item.file.existsSync())
          .toList();

      items.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
      return items;
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveIndex(List<VaultItem> items) async {
    final indexFile = await _getIndexFile();
    final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
    await indexFile.writeAsString(encoded, flush: true);
  }

  /// Copies selected [assets] into `getApplicationDocumentsDirectory()/vault_media`,
  /// records them in the vault index, and immediately triggers Android's native
  /// `MediaStore.createDeleteRequest` via `PhotoManager.editor.deleteWithIds`.
  Future<HideMediaResult> hideAssets(List<AssetEntity> assets) async {
    if (assets.isEmpty) {
      return const HideMediaResult(copiedCount: 0, deletedFromGalleryCount: 0);
    }

    final vaultDir = await getVaultDirectory();
    final existingItems = await loadVaultItems();
    final copiedIdsForDeletion = <String>[];
    final failedNames = <String>[];
    var copiedCount = 0;

    for (final asset in assets) {
      try {
        final originFile = await asset.originFile;
        if (originFile == null || !await originFile.exists()) {
          failedNames.add(asset.title ?? asset.id);
          continue;
        }

        final isVideo = asset.type == AssetType.video;
        final ext = p.extension(originFile.path).isNotEmpty
            ? p.extension(originFile.path)
            : (isVideo ? '.mp4' : '.jpg');

        final uniqueId =
            '${DateTime.now().microsecondsSinceEpoch}_${copiedCount}';
        final targetFileName = 'vault_$uniqueId$ext';
        final targetPath = p.join(vaultDir.path, targetFileName);

        await originFile.copy(targetPath);

        final newItem = VaultItem(
          id: uniqueId,
          fileName: targetFileName,
          originalName: asset.title ?? targetFileName,
          filePath: targetPath,
          mediaType: isVideo ? VaultMediaType.video : VaultMediaType.image,
          dateAdded: DateTime.now(),
          durationSeconds: isVideo ? asset.duration : 0,
        );

        existingItems.insert(0, newItem);
        copiedIdsForDeletion.add(asset.id);
        copiedCount++;
      } catch (_) {
        failedNames.add(asset.title ?? asset.id);
      }
    }

    if (copiedCount > 0) {
      await _saveIndex(existingItems);
    }

    var deletedCount = 0;
    if (copiedIdsForDeletion.isNotEmpty) {
      try {
        final deletedIds =
            await PhotoManager.editor.deleteWithIds(copiedIdsForDeletion);
        deletedCount = deletedIds.length;
      } catch (_) {
        // User may cancel the system MediaStore delete prompt; files remain safely in vault.
        deletedCount = 0;
      }
    }

    return HideMediaResult(
      copiedCount: copiedCount,
      deletedFromGalleryCount: deletedCount,
      failedNames: failedNames,
    );
  }

  /// Saves [item] back to the public Android Gallery and removes it from the vault.
  Future<bool> restoreToGallery(VaultItem item) async {
    if (!await item.file.exists()) return false;

    try {
      final AssetEntity? savedAsset;
      if (item.isVideo) {
        savedAsset = await PhotoManager.editor.saveVideo(
          item.file,
          title: item.originalName,
        );
      } else {
        savedAsset = await PhotoManager.editor.saveImageWithPath(
          item.file.path,
          title: item.originalName,
        );
      }

      if (savedAsset == null) {
        return false;
      }

      await deletePermanently(item);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Permanently deletes [item] from internal vault storage and the index.
  Future<void> deletePermanently(VaultItem item) async {
    if (await item.file.exists()) {
      await item.file.delete();
    }
    final items = await loadVaultItems();
    items.removeWhere((existing) => existing.id == item.id);
    await _saveIndex(items);
  }
}
