import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'app_strings.dart';
import 'app_theme.dart';

class ProfilePhoto extends StatefulWidget {
  const ProfilePhoto({super.key});

  @override
  State<ProfilePhoto> createState() => _ProfilePhotoState();
}

class _ProfilePhotoState extends State<ProfilePhoto> {
  final _picker = ImagePicker();
  Uint8List? _photo;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<File> _photoFile() async {
    final directory = await getApplicationSupportDirectory();
    return File('${directory.path}${Platform.pathSeparator}profile-photo');
  }

  Future<void> _load() async {
    try {
      final file = await _photoFile();
      if (await file.exists()) _photo = await file.readAsBytes();
      if (Platform.isAndroid) {
        final recovered = await _picker.retrieveLostData();
        final files = recovered.files;
        if (files != null && files.isNotEmpty) {
          _photo = await _store(files.first);
        } else if (recovered.exception != null) {
          throw recovered.exception!;
        }
      }
    } on Exception {
      if (mounted) _showMessage('Could not load the profile photo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Uint8List> _store(XFile picked) async {
    if (await picked.length() > 1024 * 1024) {
      throw const FormatException('Profile photo exceeds 1 MiB.');
    }
    final bytes = await picked.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final frame = await codec.getNextFrame();
      frame.image.dispose();
    } finally {
      codec.dispose();
    }
    final file = await _photoFile();
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsBytes(bytes, flush: true);
    await temporary.rename(file.path);
    return bytes;
  }

  Future<void> _pick() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (picked != null) _photo = await _store(picked);
    } on Exception {
      if (mounted) _showMessage('Could not use this photo. Choose another.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await _photoFile();
      if (await file.exists()) await file.delete();
      _photo = null;
    } on Exception {
      if (mounted) {
        _showMessage('Could not remove the profile photo. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.tr(text))));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final photo = _photo;
    final placeholder = Icon(
      Icons.person_outline,
      size: 36,
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Row(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(AppLayout.radius),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: photo == null
              ? placeholder
              : Image.memory(
                  photo,
                  fit: BoxFit.cover,
                  semanticLabel: context.tr('Profile photo'),
                  errorBuilder: (_, _, _) => placeholder,
                ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Profile photo'),
                style: theme.textTheme.titleMedium,
              ),
              Wrap(
                children: [
                  TextButton.icon(
                    onPressed: _busy ? null : _pick,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(
                      context.tr(photo == null ? 'Add photo' : 'Change photo'),
                    ),
                  ),
                  if (photo != null)
                    IconButton(
                      tooltip: context.tr('Remove photo'),
                      onPressed: _busy ? null : _remove,
                      icon: const Icon(Icons.delete_outline),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
