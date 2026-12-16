import 'package:flutter_test/flutter_test.dart';
import 'package:private_vault/models/vault_item.dart';

void main() {
  test('VaultItem serializes and deserializes correctly', () {
    final now = DateTime(2026, 12, 17, 3, 0);
    final item = VaultItem(
      id: '123',
      fileName: 'vault_123.mp4',
      originalName: 'clip.mp4',
      filePath: '/data/user/0/com.privatevault.app/app_flutter/vault_media/vault_123.mp4',
      mediaType: VaultMediaType.video,
      dateAdded: now,
      durationSeconds: 75,
    );

    final json = item.toJson();
    final restored = VaultItem.fromJson(json);

    expect(restored.id, '123');
    expect(restored.isVideo, isTrue);
    expect(restored.formattedDuration, '1:15');
    expect(restored.dateAdded, now);
  });
}
