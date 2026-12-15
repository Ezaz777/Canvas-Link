import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/app_toast.dart';

/// Launches an external URL and shows a user-visible toast if no handler is available.
Future<void> launchExternalUrl(
  BuildContext context,
  Uri uri, {
  String failureMessage = 'Could not open link in browser.',
}) async {
  bool opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    opened = false;
  }

  if (!opened && context.mounted) {
    AppToast.show(
      context,
      message: failureMessage,
      type: AppToastType.info,
    );
  }
}
