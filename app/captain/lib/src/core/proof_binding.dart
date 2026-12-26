bool proofMatches({
  required String? capturedOrderId,
  required String? currentOrderId,
  required String? capturedAction,
  required String? requestedAction,
}) =>
    capturedOrderId != null &&
    currentOrderId != null &&
    capturedAction != null &&
    requestedAction != null &&
    capturedOrderId == currentOrderId &&
    capturedAction == requestedAction;
