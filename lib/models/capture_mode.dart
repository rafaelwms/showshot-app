/// How a capture is started. The declaration order is the order of the Home
/// cards, the tray menu and the shortcuts list, and follows the default keys
/// (Ctrl+Shift+1..6).
enum CaptureMode {
  /// Freeze the screen and let the user drag a rectangle (or click a window).
  area,

  /// Freeze the screen and highlight windows under the cursor.
  window,

  /// Capture the whole display under the cursor and open the editor directly.
  fullScreen,

  /// Captures every connected display at once and saves straight to disk
  /// (no overlay, no editor). Handled by `CaptureFlow`, never reaches the
  /// overlay.
  allScreens,

  /// Freeze the screen and let the user drag a rectangle to recognize text
  /// in, instead of an image.
  text,

  /// Like [text], but reads a QR code: a link asks whether to open it in the
  /// browser or copy it, anything else is copied.
  qr,
}
