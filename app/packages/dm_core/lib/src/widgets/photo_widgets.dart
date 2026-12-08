import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../net/api_exception.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'widgets.dart';

/// What the person chose in [pickPhoto]: a new photo, or removing the current one.
final class PhotoChoice {
  const PhotoChoice.photo(List<int> this.bytes);

  const PhotoChoice.remove() : bytes = null;

  /// The new photo (JPEG), or null when the photo is to be removed.
  final List<int>? bytes;

  bool get isRemove => bytes == null;
}

/// Takes a photo or picks one from the gallery, resized on the phone (longest side 1,600 px, JPEG) before upload
/// (D-057). [canRemove] adds "Remove photo" (D-068). Returns null when the person cancels or the phone refuses access.
Future<PhotoChoice?> pickPhoto(BuildContext context, {bool canRemove = false}) async {
  final action = await showModalBottomSheet<_PhotoAction>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_rounded),
            title: const Text('Take a photo'),
            onTap: () => Navigator.of(context).pop(_PhotoAction.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_rounded),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.of(context).pop(_PhotoAction.gallery),
          ),
          if (canRemove)
            ListTile(
              leading: Icon(Icons.delete_outline_rounded, color: context.dm.dText),
              title: Text('Remove photo', style: TextStyle(color: context.dm.dText)),
              onTap: () => Navigator.of(context).pop(_PhotoAction.remove),
            ),
        ],
      ),
    ),
  );
  switch (action) {
    case null:
      return null;
    case _PhotoAction.remove:
      return const PhotoChoice.remove();
    case _PhotoAction.camera || _PhotoAction.gallery:
      final camera = action == _PhotoAction.camera;
      try {
        final file = await ImagePicker().pickImage(
          source: camera ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 85,
        );
        return file == null ? null : PhotoChoice.photo(await file.readAsBytes());
      } on PlatformException {
        // Access refused (camera_access_denied / photo_access_denied) or no camera app.
        if (context.mounted) {
          showMessage(
            context,
            camera
                ? 'Can’t open the camera. Allow camera access for this app in the phone’s Settings, or choose from the gallery.'
                : 'Can’t open the gallery. Allow photo access for this app in the phone’s Settings.',
          );
        }
        return null;
      }
  }
}

enum _PhotoAction { camera, gallery, remove }

/// Photo with a camera button: shows the current photo (or [placeholder]), uploads a new one through [upload] and,
/// when [remove] is given and there is a photo, offers to remove it (D-068). [circle] is the profile-page style: a round
/// photo with a small pencil badge on its edge (D-071); otherwise a rounded square with a camera button.
class PhotoEditor extends StatefulWidget {
  const PhotoEditor({
    super.key,
    required this.photoUrl,
    required this.upload,
    required this.placeholder,
    this.remove,
    this.size = 120,
    this.circle = false,
  });

  final String? photoUrl;
  final Future<void> Function(List<int> jpegBytes) upload;
  final Future<void> Function()? remove;
  final Widget placeholder;
  final double size;
  final bool circle;

  @override
  State<PhotoEditor> createState() => _PhotoEditorState();
}

class _PhotoEditorState extends State<PhotoEditor> {
  bool _busy = false;

  Future<void> _change() async {
    final choice = await pickPhoto(context, canRemove: widget.remove != null && widget.photoUrl != null);
    if (choice == null || !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      if (choice.isRemove) {
        await widget.remove!();
      } else {
        await widget.upload(choice.bytes!);
      }
      if (mounted) {
        showMessage(context, choice.isRemove ? 'Photo removed.' : 'Photo saved.');
      }
    } on ApiException catch (error) {
      if (mounted) {
        showError(context, error);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    final size = widget.size;
    final picture = SizedBox(
      width: size,
      height: size,
      child: widget.photoUrl == null
          ? ColoredBox(color: c.surface2, child: Center(child: widget.placeholder))
          : AuthImage(widget.photoUrl!, width: size, height: size),
    );
    final busy = SizedBox(
      width: 16,
      height: 16,
      child: CircularProgressIndicator(strokeWidth: 2, color: widget.circle ? c.primary : c.onPrimary),
    );
    // Round style: the badge sits on the circle's edge at 45° (bottom right), not on the bounding box corner.
    const badge = 32.0;
    final edge = size * (1 - 0.7071) / 2 - badge / 2;
    return Semantics(
      button: true,
      label: widget.photoUrl == null ? 'Add photo' : 'Change photo',
      child: GestureDetector(
        onTap: _busy ? null : _change,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (widget.circle)
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: c.surface, width: 3),
                  boxShadow: c.cardShadow,
                ),
                child: ClipOval(child: picture),
              )
            else
              ClipRRect(borderRadius: BorderRadius.circular(DmSize.rCard), child: picture),
            Positioned(
              right: widget.circle ? edge : 6,
              bottom: widget.circle ? edge : 6,
              child: Material(
                color: widget.circle ? c.surface : c.primary,
                shape: widget.circle ? CircleBorder(side: BorderSide(color: c.border)) : const CircleBorder(),
                elevation: widget.circle ? 2 : 0,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _busy ? null : _change,
                  child: widget.circle
                      ? SizedBox.square(
                          dimension: badge,
                          child: Center(
                            child: _busy ? busy : Icon(Icons.edit_rounded, size: 16, color: c.text),
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.all(8),
                          child: _busy ? busy : Icon(Icons.photo_camera_rounded, size: 18, color: c.onPrimary),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Top of the own-profile page in both apps (C-05, S-24; D-071): round photo with a pencil badge to change or remove
/// it, the name and a role line, centred.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.name,
    required this.subtitle,
    required this.photoUrl,
    required this.upload,
    required this.remove,
  });

  final String name;
  final String subtitle;
  final String? photoUrl;
  final Future<void> Function(List<int> jpegBytes) upload;
  final Future<void> Function() remove;

  static const double photoSize = 104;

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Column(
        children: [
          PhotoEditor(
            circle: true,
            size: photoSize,
            photoUrl: photoUrl,
            placeholder: Avatar(name: name, size: photoSize),
            upload: upload,
            remove: remove,
          ),
          const SizedBox(height: 14),
          Text(name, style: dmStyle(22, FontWeight.w800, color: c.text), textAlign: TextAlign.center),
          const SizedBox(height: 2),
          Text(subtitle, style: dmStyle(13, FontWeight.w600, color: c.text2), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
