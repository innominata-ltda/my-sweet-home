import 'dart:io';
import 'dart:isolate';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:my_sweet_home/core/result/result.dart';
import 'package:my_sweet_home/features/recipes/domain/repositories/recipe_photo_store.dart';

enum _PhotoWriteStatus { ok, missingSource, invalidImage }

class LocalRecipePhotoStore implements RecipePhotoStore {
  const LocalRecipePhotoStore({Future<String> Function()? getPhotosDir})
    : _getPhotosDir = getPhotosDir ?? _defaultGetPhotosDir;

  final Future<String> Function() _getPhotosDir;

  static Future<String> _defaultGetPhotosDir() async {
    final dir = await getApplicationDocumentsDirectory();
    return p.join(dir.path, 'recipes', 'photos');
  }

  static bool _isPathWithin(String rootDir, String candidatePath) {
    return p.isWithin(p.canonicalize(rootDir), p.canonicalize(candidatePath));
  }

  Future<String> _ensureDir() async {
    final path = await _getPhotosDir();
    final dir = Directory(path);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir.path;
  }

  @override
  Future<Result<String, Failure>> savePhoto({
    required String sourcePath,
    required String recipeId,
  }) async {
    try {
      final outDir = await _ensureDir();
      final outFileName = 'recipe_$recipeId.jpg';
      final outPath = p.join(outDir, outFileName);
      if (recipeId.contains('/') ||
          recipeId.contains('\\') ||
          recipeId.contains('..') ||
          !_isPathWithin(outDir, outPath)) {
        return const Err(
          ValidationFailure(fields: {'recipeId': 'Invalid recipe photo path'}),
        );
      }

      final status = await Isolate.run<_PhotoWriteStatus>(() {
        final file = File(sourcePath);
        if (!file.existsSync()) {
          return _PhotoWriteStatus.missingSource;
        }

        final bytes = file.readAsBytesSync();
        final image = img.decodeImage(bytes);
        if (image == null) {
          return _PhotoWriteStatus.invalidImage;
        }

        img.Image processed = image;
        if (image.width > 1280 || image.height > 1280) {
          if (image.width >= image.height) {
            processed = img.copyResize(image, width: 1280);
          } else {
            processed = img.copyResize(image, height: 1280);
          }
        }

        final outBytes = img.encodeJpg(processed, quality: 85);
        File(outPath).writeAsBytesSync(outBytes, flush: true);
        return _PhotoWriteStatus.ok;
      });

      return switch (status) {
        _PhotoWriteStatus.missingSource => Err(
          StorageFailure(detail: 'Source file does not exist: $sourcePath'),
        ),
        _PhotoWriteStatus.invalidImage => const Err(
          ValidationFailure(fields: {'photo': 'Invalid image format'}),
        ),
        _PhotoWriteStatus.ok => Ok(outPath),
      };
    } catch (e) {
      return Err(StorageFailure(detail: 'Error saving photo: $e', cause: e));
    }
  }

  @override
  Future<Result<void, Failure>> deletePhoto(String photoPath) async {
    try {
      final photosDir = await _getPhotosDir();
      if (!_isPathWithin(photosDir, photoPath)) {
        return const Err(
          StorageFailure(detail: 'Photo path is outside storage directory'),
        );
      }

      final file = File(photoPath);
      if (await file.exists()) {
        final resolvedRoot = await Directory(photosDir).resolveSymbolicLinks();
        final resolvedTarget = await file.resolveSymbolicLinks();
        if (!p.isWithin(resolvedRoot, resolvedTarget)) {
          return const Err(
            StorageFailure(detail: 'Photo path is outside storage directory'),
          );
        }
        await file.delete();
      }
      return const Ok(null);
    } catch (e) {
      return Err(StorageFailure(detail: 'Error deleting photo: $e', cause: e));
    }
  }
}
