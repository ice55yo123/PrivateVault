import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';

import '../services/vault_service.dart';

class GalleryPickerScreen extends StatefulWidget {
  final VaultService vaultService;

  const GalleryPickerScreen({
    super.key,
    required this.vaultService,
  });

  @override
  State<GalleryPickerScreen> createState() => _GalleryPickerScreenState();
}

class _GalleryPickerScreenState extends State<GalleryPickerScreen> {
  static const int _pageSize = 60;

  bool _isLoading = true;
  bool _isHiding = false;
  bool _permissionGranted = false;

  List<AssetPathEntity> _albums = [];
  AssetPathEntity? _selectedAlbum;
  final List<AssetEntity> _assets = [];
  final Set<String> _selectedIds = {};

  int _currentPage = 0;
  bool _hasMore = true;
  bool _isLoadingMore = false;

  @override
  void initState() {
    super.initState();
    _initGallery();
  }

  Future<void> _initGallery() async {
    setState(() => _isLoading = true);

    final permission = await PhotoManager.requestPermissionExtend();
    if (!mounted) return;

    if (!permission.hasAccess) {
      setState(() {
        _permissionGranted = false;
        _isLoading = false;
      });
      return;
    }

    final albums = await PhotoManager.getAssetPathList(
      type: RequestType.common,
      filterOption: FilterOptionGroup(
        orders: [
          const OrderOption(type: OrderOptionType.createDate, asc: false),
        ],
      ),
    );

    if (!mounted) return;

    setState(() {
      _permissionGranted = true;
      _albums = albums;
      _selectedAlbum = albums.isNotEmpty ? albums.first : null;
    });

    if (_selectedAlbum != null) {
      await _loadPage(reset: true);
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadPage({bool reset = false}) async {
    final album = _selectedAlbum;
    if (album == null) return;

    if (reset) {
      _currentPage = 0;
      _hasMore = true;
      _assets.clear();
    }

    if (!_hasMore || _isLoadingMore) return;
    _isLoadingMore = true;

    final pageAssets = await album.getAssetListPaged(
      page: _currentPage,
      size: _pageSize,
    );

    if (!mounted) return;
    setState(() {
      _assets.addAll(pageAssets);
      _currentPage++;
      _hasMore = pageAssets.length == _pageSize;
      _isLoadingMore = false;
    });
  }

  void _toggleSelection(AssetEntity asset) {
    setState(() {
      if (_selectedIds.contains(asset.id)) {
        _selectedIds.remove(asset.id);
      } else {
        _selectedIds.add(asset.id);
      }
    });
  }

  Future<void> _hideSelected() async {
    if (_selectedIds.isEmpty || _isHiding) return;

    setState(() => _isHiding = true);
    final selectedAssets =
        _assets.where((a) => _selectedIds.contains(a.id)).toList();

    final result = await widget.vaultService.hideAssets(selectedAssets);

    if (!mounted) return;
    setState(() => _isHiding = false);

    final message = result.deletedFromGalleryCount == result.copiedCount
        ? 'Moved ${result.copiedCount} item(s) to PrivateVault.'
        : 'Copied ${result.copiedCount} item(s) to PrivateVault '
            '(${result.deletedFromGalleryCount} removed from Gallery).';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );

    Navigator.of(context).pop(result.copiedCount > 0);
  }

  String _formatDuration(int seconds) {
    if (seconds <= 0) return '0:00';
    final min = seconds ~/ 60;
    final sec = seconds % 60;
    return '$min:${sec.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _albums.isEmpty
            ? const Text('Select Media')
            : DropdownButtonHideUnderline(
                child: DropdownButton<AssetPathEntity>(
                  value: _selectedAlbum,
                  dropdownColor: const Color(0xFF1E2333),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                  items: _albums
                      .map(
                        (album) => DropdownMenuItem(
                          value: album,
                          child: Text(
                            album.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (album) async {
                    if (album == null || album == _selectedAlbum) return;
                    setState(() => _selectedAlbum = album);
                    await _loadPage(reset: true);
                  },
                ),
              ),
        actions: [
          if (_selectedIds.isNotEmpty)
            TextButton(
              onPressed: _isHiding ? null : () => setState(() => _selectedIds.clear()),
              child: const Text('Clear'),
            ),
        ],
      ),
      body: Stack(
        children: [
          _buildBody(),
          if (_isHiding)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text(
                      'Securing media in vault...',
                      style: TextStyle(color: Colors.white, fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: _selectedIds.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: _isHiding ? null : _hideSelected,
                  icon: const Icon(Icons.lock_rounded),
                  label: Text('Hide (${_selectedIds.length}) in Vault'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!_permissionGranted) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.photo_library_outlined,
                size: 64,
                color: Colors.white54,
              ),
              const SizedBox(height: 16),
              const Text(
                'Gallery Permission Required',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Allow access to photos and videos so you can select media to hide in PrivateVault.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () async {
                  await PhotoManager.openSetting();
                },
                child: const Text('Open App Settings'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _initGallery,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_assets.isEmpty) {
      return const Center(
        child: Text(
          'No photos or videos found in this album.',
          style: TextStyle(color: Colors.white60),
        ),
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.pixels >=
            notification.metrics.maxScrollExtent - 400) {
          _loadPage();
        }
        return false;
      },
      child: GridView.builder(
        padding: const EdgeInsets.all(4),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 4,
          mainAxisSpacing: 4,
        ),
        itemCount: _assets.length,
        itemBuilder: (context, index) {
          final asset = _assets[index];
          final isSelected = _selectedIds.contains(asset.id);
          final isVideo = asset.type == AssetType.video;

          return GestureDetector(
            onTap: () => _toggleSelection(asset),
            child: Stack(
              fit: StackFit.expand,
              children: [
                AssetEntityImage(
                  asset,
                  isOriginal: false,
                  thumbnailSize: const ThumbnailSize.square(300),
                  fit: BoxFit.cover,
                ),
                if (isVideo)
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.play_arrow_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            _formatDuration(asset.duration),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (isSelected)
                  Container(
                    color: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: 0.32),
                  ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : Colors.black45,
                      border: Border.all(color: Colors.white, width: 1.8),
                    ),
                    child: isSelected
                        ? const Icon(
                            Icons.check,
                            size: 15,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
