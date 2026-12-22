import 'package:captain/src/core/field_validation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('text rejects whitespace, overlong input and control characters', () {
    expect(FieldValidation.text('   ', 'name'), isNotNull);
    expect(FieldValidation.text('a' * 121, 'name'), isNotNull);
    expect(FieldValidation.text('a\u0000b', 'name'), isNotNull);
    expect(FieldValidation.text('தமிழ் பெயர்', 'name'), isNull);
    expect(FieldValidation.text('line one\nline two', 'details'), isNull);
    expect(FieldValidation.text('', 'details', optional: true), isNull);
  });
  test('email permits optional blanks and rejects malformed addresses', () {
    expect(FieldValidation.email(''), isNotNull);
    expect(FieldValidation.email('', optional: true), isNull);
    expect(FieldValidation.email('a@@example.com'), isNotNull);
    expect(FieldValidation.email('a b@example.com'), isNotNull);
    expect(FieldValidation.email(' rider@example.com '), isNull);
    expect(FieldValidation.email('${'a' * 250}@example.com'), isNotNull);
  });
}
