import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// What a downloaded book really is. File names can't be trusted: a site may
/// send a Kindle file where an EPUB was expected.
enum BookKind { epub, mobi, fb2, fbz, cbz, pdf }

/// Why a file can't be opened, in words the user can act on.
class BookFileException implements Exception {
  final String message;
  const BookFileException(this.message);
  @override
  String toString() => message;
}

/// Reads the start (and, for zip files, the end) of [file] to tell what it is.
Future<BookKind> detectBookKind(File file) async {
  final raf = await file.open();
  try {
    final size = await raf.length();
    final head = await raf.read(size < 4096 ? size : 4096);
    String at(int from, int to) =>
        head.length >= to ? latin1.decode(head.sublist(from, to)) : '';

    if (at(0, 4) == 'PK\x03\x04') {
      // The list of files inside a zip is at its end.
      final tailSize = size < 1 << 20 ? size : 1 << 20;
      await raf.setPosition(size - tailSize);
      final names = latin1.decode(await raf.read(tailSize)).toLowerCase();
      if (names.contains('meta-inf/container.xml')) return BookKind.epub;
      if (names.contains('.fb2')) return BookKind.fbz;
      if (RegExp(r'\.(jpe?g|png|webp|gif)').hasMatch(names)) return BookKind.cbz;
      throw const BookFileException(
          'This copy is damaged or incomplete. Try another edition.');
    }

    final start = latin1.decode(head.sublist(0, head.length < 1024 ? head.length : 1024));
    if (start.contains('%PDF-')) return BookKind.pdf;

    if (at(60, 68) == 'BOOKMOBI') {
      final offset = ByteData.sublistView(head).getUint32(78);
      await raf.setPosition(offset);
      final record = await raf.read(14);
      if (record.length == 14 &&
          ByteData.sublistView(record).getUint16(12) != 0) {
        throw const BookFileException(
            'This Kindle book is copy-protected, so it can\'t be opened here. Try another edition.');
      }
      return BookKind.mobi;
    }

    final text = utf8.decode(head, allowMalformed: true).toLowerCase();
    if (text.contains('<fictionbook')) return BookKind.fb2;
    if (text.contains('<html') || text.contains('<!doctype html')) {
      throw const BookFileException(
          'The site sent a web page instead of the book. Try again later or pick another edition.');
    }
    throw const BookFileException(
        'The app can\'t read this type of file. Try another edition.');
  } finally {
    await raf.close();
  }
}
