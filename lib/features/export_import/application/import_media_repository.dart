// Storage port for archive media, implemented by the local data adapter.

abstract interface class ImportMediaRepository {
  /// Stores [bytes] and returns the local path. [extension] is a short
  /// sanitized extension with a leading dot (or empty); the implementation
  /// keys the stored file by the content hash, so identical bytes are
  /// stored once.
  Future<String> save(String extension, List<int> bytes);

  /// Removes a previously stored file by its local path.
  Future<void> delete(String path);
}