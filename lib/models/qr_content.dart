/// A QR code's text as an http(s) link, or null when it isn't one.
///
/// Only http and https count: those are the only ones the app offers to open.
/// Anything else (mailto:, tel:, WIFI:, javascript:, file:, plain text...) is
/// treated as text to copy, never launched.
Uri? linkOf(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty || trimmed.contains(RegExp(r'\s'))) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return null;
  final scheme = uri.scheme.toLowerCase();
  return scheme == 'http' || scheme == 'https' ? uri : null;
}

/// What to do with the QR codes found in a region.
sealed class QrDecision {
  const QrDecision();

  /// Decides from the decoded [codes]: nothing found, a single plain text
  /// (copied without asking) or something that needs the user to choose
  /// (a link, or several codes).
  factory QrDecision.of(List<String> codes) {
    if (codes.isEmpty) return const QrNone();
    if (codes.length == 1 && linkOf(codes.first) == null) {
      return QrCopy(codes.first);
    }
    return QrAsk(codes);
  }
}

class QrNone extends QrDecision {
  const QrNone();
}

class QrCopy extends QrDecision {
  const QrCopy(this.text);
  final String text;
}

class QrAsk extends QrDecision {
  const QrAsk(this.codes);
  final List<String> codes;
}
