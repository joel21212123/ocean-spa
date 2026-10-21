// Presenta las fotografías publicadas y permite ampliarlas.
import 'package:flutter/material.dart';

import '../../data/catalog_service.dart';

class ServiceGallery extends StatefulWidget {
  const ServiceGallery({required this.item, super.key});

  final CatalogItem item;

  @override
  State<ServiceGallery> createState() => _ServiceGalleryState();
}

class _ServiceGalleryState extends State<ServiceGallery> {
  final _pages = PageController();
  int _index = 0;

  @override
  void didUpdateWidget(covariant ServiceGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.item.photos.map((p) => p.url).join('|');
    final after = widget.item.photos.map((p) => p.url).join('|');
    if (before != after) {
      _index = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pages.hasClients) _pages.jumpToPage(0);
      });
    }
  }

  void _goTo(int index) {
    if (!_pages.hasClients) return;
    if (MediaQuery.of(context).disableAnimations) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(
        index,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _openPhoto(CatalogPhoto photo) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: const Text('Fotografía'),
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    child: SizedBox.expand(
                      child: _Photo(photo: photo, fit: BoxFit.contain),
                    ),
                  ),
                ),
                if (photo.description.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      photo.description,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.item.photos;

    if (photos.isEmpty) {
      return Container(
        height: 110,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFF2EAF0),
          borderRadius: BorderRadius.circular(24),
        ),
        child: const Text(
          'Fotografías próximamente',
          style: TextStyle(color: Color(0xFF776D78)),
        ),
      );
    }

    final index = _index < photos.length ? _index : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                PageView.builder(
                  controller: _pages,
                  itemCount: photos.length,
                  onPageChanged: (value) {
                    setState(() => _index = value);
                  },
                  itemBuilder: (context, position) {
                    final photo = photos[position];

                    return Semantics(
                      button: true,
                      label: 'Ampliar fotografía ${position + 1}',
                      child: GestureDetector(
                        onTap: () => _openPhoto(photo),
                        child: _Photo(photo: photo),
                      ),
                    );
                  },
                ),
                if (photos.length > 1) ...[
                  Positioned(
                    left: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: IconButton.filledTonal(
                        tooltip: 'Fotografía anterior',
                        onPressed: index > 0 ? () => _goTo(index - 1) : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: IconButton.filledTonal(
                        tooltip: 'Siguiente fotografía',
                        onPressed: index + 1 < photos.length
                            ? () => _goTo(index + 1)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ),
                  ),
                ],
                if (photos.length > 1)
                  Positioned(
                    right: 14,
                    bottom: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${index + 1} / ${photos.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          photos.length > 1
              ? 'Desliza para ver más · Toca para ampliar'
              : 'Toca la fotografía para ampliar',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: Color(0xFF776D78)),
        ),
        if (photos[index].description.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            photos[index].description,
            style: const TextStyle(
              color: Color(0xFF776D78),
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.photo, this.fit = BoxFit.cover});

  final CatalogPhoto photo;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return Image.network(
      photo.url,
      fit: fit,
      semanticLabel: photo.description,
      cacheWidth: 1600,
      frameBuilder: (context, child, frame, synchronous) {
        if (synchronous || frame != null) {
          return child;
        }

        return const ColoredBox(
          color: Color(0xFFF2EAF0),
          child: Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        );
      },
      errorBuilder: (_, _, _) => const ColoredBox(
        color: Color(0xFFF2EAF0),
        child: Center(
          child: Text(
            'No se pudo cargar la fotografía.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF776D78)),
          ),
        ),
      ),
    );
  }
}
