int offerSecondsRemaining(Object? expiresAt, DateTime now) {
  final expiry = DateTime.tryParse('$expiresAt');
  if (expiry == null) return 0;
  return expiry.difference(now).inSeconds.clamp(0, 86400);
}

String offerCountdown(int seconds) =>
    '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
