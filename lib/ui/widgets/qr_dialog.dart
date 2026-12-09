import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_icons.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../models/qr_content.dart';

/// Opens [uri] in the default browser. Only http(s) links ever get here
/// ([linkOf]); the app never launches anything else from a QR code.
Future<bool> openQrLink(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Object {
    return false;
  }
}

/// Asks what to do with QR [codes] that need a decision: a single link (open
/// it in the browser, or copy it) or several codes (each one can be copied,
/// and opened when it is a link). Copying closes the dialog and confirms with
/// a toast.
Future<void> showQrResults(BuildContext context, List<String> codes) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final strings = Strings.of(context);

  void toast(String text) => messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    toast(strings.qrCopied);
  }

  Future<void> open(Uri uri) async {
    if (!await openQrLink(uri)) toast(strings.qrOpenFailed);
  }

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => codes.length == 1
        ? _SingleLinkDialog(
            link: codes.first,
            onCopy: (text) {
              Navigator.pop(dialogContext);
              copy(text);
            },
            onOpen: (uri) {
              Navigator.pop(dialogContext);
              open(uri);
            },
          )
        : _ManyDialog(
            codes: codes,
            onCopy: (text) {
              Navigator.pop(dialogContext);
              copy(text);
            },
            onOpen: (uri) {
              Navigator.pop(dialogContext);
              open(uri);
            },
          ),
  );
}

/// Long contents are shortened on screen only; Copy and Open use the full text.
String _preview(String text, {int max = 300}) =>
    text.length <= max ? text : '${text.substring(0, max)}…';

class _SingleLinkDialog extends StatelessWidget {
  const _SingleLinkDialog({
    required this.link,
    required this.onCopy,
    required this.onOpen,
  });

  final String link;
  final void Function(String text) onCopy;
  final void Function(Uri uri) onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = Strings.of(context);
    final uri = linkOf(link)!;
    return AlertDialog(
      title: Text(strings.qrLinkTitle),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings.qrLinkBody),
            const SizedBox(height: 10),
            SelectableText(
              _preview(link.trim()),
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: context.palette.accentStart,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.cancel),
        ),
        TextButton(
          onPressed: () => onCopy(link.trim()),
          child: Text(strings.copy),
        ),
        FilledButton(onPressed: () => onOpen(uri), child: Text(strings.qrOpen)),
      ],
    );
  }
}

class _ManyDialog extends StatelessWidget {
  const _ManyDialog({
    required this.codes,
    required this.onCopy,
    required this.onOpen,
  });

  final List<String> codes;
  final void Function(String text) onCopy;
  final void Function(Uri uri) onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = Strings.of(context);
    final icons = AppIcons.of(context);
    return AlertDialog(
      title: Text(strings.qrManyTitle(codes.length)),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.qrManyHint,
              style: TextStyle(fontSize: 12, color: context.palette.textMuted),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: codes.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final code = codes[i];
                  final uri = linkOf(code);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            _preview(code.trim(), max: 160),
                            maxLines: 3,
                            style: TextStyle(
                              fontWeight: uri != null
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: uri != null
                                  ? context.palette.accentStart
                                  : null,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: strings.copy,
                          icon: Icon(icons.copy, size: AppIcons.buttonSize),
                          onPressed: () => onCopy(code),
                        ),
                        if (uri != null)
                          IconButton(
                            tooltip: strings.qrOpen,
                            icon: Icon(icons.arrow, size: AppIcons.buttonSize),
                            onPressed: () => onOpen(uri),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.cancel),
        ),
      ],
    );
  }
}
